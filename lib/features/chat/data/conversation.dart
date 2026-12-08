import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

/// `conversations/{cid}` id for a 1:1 chat: "dm_" + the two uids sorted
/// and joined with "_" (Auth uids never contain "_"), so both people
/// always land on the same document. "Message yourself" is
/// `dm_<me>_<me>`. Groups have an auto id (never "dm_…").
String dmConversationId(String a, String b) {
  final (first, second) = a.compareTo(b) <= 0 ? (a, b) : (b, a);
  return 'dm_${first}_$second';
}

/// `memberIds`: the two uids sorted, or just `[me]` for a self chat.
List<String> dmMemberIds(String a, String b) {
  if (a == b) return [a];
  return a.compareTo(b) < 0 ? [a, b] : [b, a];
}

/// Group size, me included (rules: 2–30).
const minGroupMembers = 2;
const maxGroupMembers = 30;

/// Longest group name (rules: trimmed, 1–50).
const maxGroupNameLength = 50;

/// `null` when [name] (already trimmed) is a valid group name.
String? validateGroupName(String name) {
  if (name.isEmpty) return 'Enter a group name';
  if (name.length > maxGroupNameLength) {
    return 'At most $maxGroupNameLength characters';
  }
  return null;
}

/// A conversation: a 1:1 DM (`type` "dm"; the first message creates it,
/// in the same write) or a group (`type` "group"; created empty by an
/// Admin).
class Conversation {
  const Conversation({
    required this.id,
    required this.memberIds,
    required this.lastMessage,
    required this.lastSenderId,
    required this.lastMessageId,
    this.type = 'dm',
    this.createdAt,
    this.lastMessageAt,
    this.readAt = const {},
    this.unreadCounts = const {},
    this.name = '',
    this.createdBy = '',
    this.messageCount = 0,
    this.readCount = const {},
    this.clearedAt = const {},
  });

  final String id;
  final String type;
  final List<String> memberIds;

  /// Null while the server timestamp is pending (just sent offline-first).
  final DateTime? createdAt;

  /// Preview of the last message (at most 200 characters); '' in a group
  /// that has no messages yet.
  final String lastMessage;

  /// The last message's time (a group's creation time until its first).
  final DateTime? lastMessageAt;
  final String lastSenderId;
  final String lastMessageId;

  /// DMs: when each member last opened the chat; each writes only their
  /// own.
  final Map<String, DateTime> readAt;

  /// DMs: messages each member hasn't read yet: the sender adds 1 for the
  /// other member per message; each member resets only their own to 0.
  final Map<String, int> unreadCounts;

  /// Groups: the name (1–50) and who created it.
  final String name;
  final String createdBy;

  /// Groups: messages ever sent (+1 per message) and, per member, how many
  /// of them they have read ("read up to"). Unread = the difference.
  final int messageCount;
  final Map<String, int> readCount;

  /// "Delete chat" (for me only): when each member last deleted the chat
  /// from their own list. A `null` value is a deletion whose server
  /// timestamp is still pending (just written, latency-compensated).
  /// Missing = never deleted. Each member writes only their own key.
  final Map<String, DateTime?> clearedAt;

  bool get isGroup => type == 'group';

  /// "Message yourself": a single-member DM (its count is always 0).
  bool get isSelf => !isGroup && memberIds.length == 1;

  /// A group nobody has written in yet (its preview is "Group created").
  bool get hasNoMessages => lastMessageId.isEmpty;

  int unreadFor(String uid) => isGroup
      ? math.max(0, messageCount - (readCount[uid] ?? 0))
      : unreadCounts[uid] ?? 0;

  /// Whether [uid] has deleted this chat at least once (it may have
  /// reappeared since, with newer messages).
  bool isClearedBy(String uid) => clearedAt.containsKey(uid);

  /// Whether [uid]'s deletion is still waiting for its server timestamp.
  bool isClearPendingFor(String uid) =>
      clearedAt.containsKey(uid) && clearedAt[uid] == null;

  /// Hidden from [uid]'s list: they deleted it and nothing newer arrived
  /// since (`lastMessageAt <= clearedAt[uid]`). A pending deletion hides it
  /// at once, unless my own just-sent message (pending time) is newer.
  bool isHiddenFor(String uid) {
    if (!clearedAt.containsKey(uid)) return false;
    final last = lastMessageAt;
    if (last == null) return false;
    final cut = clearedAt[uid];
    return cut == null || !last.isAfter(cut);
  }

  /// The other person in a DM (me, in a self chat).
  String otherMember(String me) =>
      memberIds.firstWhere((id) => id != me, orElse: () => me);

  factory Conversation.fromMap(String id, Map<String, dynamic> map) {
    return Conversation(
      id: id,
      type: map['type'] as String? ?? 'dm',
      memberIds: List<String>.from(map['memberIds'] as List? ?? const []),
      createdAt: _date(map['createdAt']),
      lastMessage: map['lastMessage'] as String? ?? '',
      lastMessageAt: _date(map['lastMessageAt']),
      lastSenderId: map['lastSenderId'] as String? ?? '',
      lastMessageId: map['lastMessageId'] as String? ?? '',
      readAt: {
        for (final e in (map['readAt'] as Map? ?? const {}).entries)
          e.key as String: ?_date(e.value),
      },
      unreadCounts: _counts(map['unreadCounts']),
      name: map['name'] as String? ?? '',
      createdBy: map['createdBy'] as String? ?? '',
      messageCount: (map['messageCount'] as num?)?.toInt() ?? 0,
      readCount: _counts(map['readCount']),
      clearedAt: {
        for (final e in (map['clearedAt'] as Map? ?? const {}).entries)
          e.key as String: _date(e.value),
      },
    );
  }

  /// The stored shape (resolved timestamps), for tests and the preview.
  Map<String, dynamic> toMap() => {
    'type': type,
    if (isGroup) 'name': name,
    'memberIds': memberIds,
    if (isGroup) 'createdBy': createdBy,
    if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
    'lastMessage': lastMessage,
    if (lastMessageAt != null)
      'lastMessageAt': Timestamp.fromDate(lastMessageAt!),
    'lastSenderId': lastSenderId,
    'lastMessageId': lastMessageId,
    if (isGroup) ...{
      'messageCount': messageCount,
      'readCount': readCount,
    } else ...{
      'readAt': {
        for (final e in readAt.entries) e.key: Timestamp.fromDate(e.value),
      },
      'unreadCounts': unreadCounts,
    },
    if (clearedAt.isNotEmpty)
      'clearedAt': {
        for (final e in clearedAt.entries)
          if (e.value != null) e.key: Timestamp.fromDate(e.value!),
      },
  };

  Conversation copyWith({
    String? lastMessage,
    DateTime? lastMessageAt,
    String? lastSenderId,
    String? lastMessageId,
    Map<String, DateTime>? readAt,
    Map<String, int>? unreadCounts,
    int? messageCount,
    Map<String, int>? readCount,
    Map<String, DateTime?>? clearedAt,
  }) => Conversation(
    id: id,
    type: type,
    memberIds: memberIds,
    createdAt: createdAt,
    lastMessage: lastMessage ?? this.lastMessage,
    lastMessageAt: lastMessageAt ?? this.lastMessageAt,
    lastSenderId: lastSenderId ?? this.lastSenderId,
    lastMessageId: lastMessageId ?? this.lastMessageId,
    readAt: readAt ?? this.readAt,
    unreadCounts: unreadCounts ?? this.unreadCounts,
    name: name,
    createdBy: createdBy,
    messageCount: messageCount ?? this.messageCount,
    readCount: readCount ?? this.readCount,
    clearedAt: clearedAt ?? this.clearedAt,
  );
}

/// [all] without the chats [me] deleted that have no newer message
/// ([Conversation.isHiddenFor]); order kept. The Chats list, its filter
/// counts, the Chat tab dot and Search all read this.
List<Conversation> visibleConversations(
  Iterable<Conversation> all, {
  required String me,
}) => [
  for (final c in all)
    if (!c.isHiddenFor(me)) c,
];

Map<String, int> _counts(Object? raw) => {
  for (final e in (raw as Map? ?? const {}).entries)
    if (e.value is num) e.key as String: (e.value as num).toInt(),
};

DateTime? _date(Object? v) => switch (v) {
  Timestamp t => t.toDate(),
  DateTime d => d,
  _ => null,
};
