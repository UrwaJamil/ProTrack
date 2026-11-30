import 'package:team_project_manager/dev_preview/fakes/preview_chat_repository.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/chat/data/chat_message.dart';
import 'package:team_project_manager/features/chat/data/conversation.dart';

/// The uids `people.dart`'s `testUsers()` knows.
const knownUids = {'admin', 'admin2', 'member1', 'member2'};

/// The preview chat fake (it refuses what the rules refuse), signed in as
/// [uid], with the clock at [now].
PreviewChatRepository fakeChat({
  String uid = 'admin',
  List<Conversation> conversations = const [],
  Map<String, List<ChatMessage>> messages = const {},
  DateTime Function()? now,
}) => PreviewChatRepository(
  currentUid: () => uid,
  userExists: knownUids.contains,
  // Like `users/{uid}.defaultRole`: the two Admins of the fixtures.
  isAdmin: {'admin', 'admin2'}.contains,
  conversations: conversations,
  messages: messages,
  now: now ?? () => DateTime(2026, 11, 9, 10, 5),
);

/// A stored group: its last message is the last of [messages] ("Group
/// created" when empty); [readCount] defaults to everyone having read
/// everything.
Conversation testGroup(
  String id,
  String name,
  List<String> memberIds,
  List<ChatMessage> messages, {
  Map<String, int>? readCount,
  DateTime? createdAt,
}) {
  final created = createdAt ?? messages.firstOrNull?.createdAt ?? DateTime(2026, 11, 1);
  final last = messages.lastOrNull;
  return Conversation(
    id: id,
    type: 'group',
    name: name,
    memberIds: memberIds,
    createdBy: memberIds.first,
    createdAt: created,
    lastMessage: last == null ? '' : messagePreview(last.text),
    lastMessageAt: last?.createdAt ?? created,
    lastSenderId: last?.senderId ?? memberIds.first,
    lastMessageId: last?.id ?? '',
    messageCount: messages.length,
    readCount:
        readCount ?? {for (final u in memberIds) u: messages.length},
  );
}

/// A stored conversation between [a] and [b] whose last message is the
/// last of [messages].
Conversation testConversation(
  String a,
  String b,
  List<ChatMessage> messages, {
  Map<String, int> unread = const {},
}) {
  final last = messages.last;
  return Conversation(
    id: dmConversationId(a, b),
    memberIds: dmMemberIds(a, b),
    createdAt: messages.first.createdAt,
    lastMessage: messagePreview(last.text),
    lastMessageAt: last.createdAt,
    lastSenderId: last.senderId,
    lastMessageId: last.id,
    readAt: const {},
    unreadCounts: {a: 0, b: 0, ...unread},
  );
}

ChatMessage testMessage(String id, String sender, String text, DateTime at) =>
    ChatMessage(id: id, senderId: sender, text: text, createdAt: at);

/// Directory people: [count] Members named "Person 00", "Person 01", … plus
/// the fixtures' Ada Admin (me) and an Admin, Abe Admin.
List<AppUser> directoryPeople({int count = 0}) => [
  _person('admin', 'Ada Admin', UserRole.leader),
  _person('admin2', 'Abe Admin', UserRole.leader),
  _person('member1', 'Mo Member', UserRole.member),
  _person('member2', 'Mia Member', UserRole.member),
  for (var i = 0; i < count; i++)
    _person('p$i', 'Person ${i.toString().padLeft(2, '0')}', UserRole.member),
];

AppUser _person(String uid, String name, UserRole role) => AppUser(
  uid: uid,
  name: name,
  email: '$uid@example.com',
  defaultRole: role,
  skillTags: const [],
  createdAt: DateTime(2026),
);
