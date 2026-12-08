import 'chat_message.dart';
import 'conversation.dart';

/// The writes behind one sent message, as plain maps. [now] stands for the
/// server timestamp (`FieldValue.serverTimestamp()` in Firestore, a
/// `DateTime` in the preview) and [increment] for `FieldValue.increment(1)`
/// on the other member's unread count. Pure, so the shapes the rules check
/// are unit-tested without Firestore.
typedef SendWrites = ({
  Map<String, Object?> message,

  /// The full conversation on the first message, else a field update.
  Map<String, Object?> conversation,
  bool createsConversation,
});

SendWrites sendWrites({
  required String me,
  required String other,
  required String messageId,
  required String text,
  required bool conversationExists,
  required Object now,
  required Object increment,
}) {
  final message = <String, Object?>{
    'senderId': me,
    'text': text,
    'createdAt': now,
  };
  final last = <String, Object?>{
    'lastMessage': messagePreview(text),
    'lastMessageAt': now,
    'lastSenderId': me,
    'lastMessageId': messageId,
  };
  // "Message yourself": my count is the only one and stays 0; nobody
  // else's counter is touched.
  if (me == other) {
    return (
      message: message,
      conversation: conversationExists
          ? {...last, 'readAt.$me': now, 'unreadCounts.$me': 0}
          : {
              'type': 'dm',
              'memberIds': [me],
              'createdAt': now,
              ...last,
              'readAt': {me: now},
              'unreadCounts': {me: 0},
            },
      createsConversation: !conversationExists,
    );
  }
  if (!conversationExists) {
    return (
      message: message,
      conversation: {
        'type': 'dm',
        'memberIds': dmMemberIds(me, other),
        'createdAt': now,
        ...last,
        'readAt': {me: now},
        'unreadCounts': {me: 0, other: 1},
      },
      createsConversation: true,
    );
  }
  return (
    message: message,
    conversation: {
      ...last,
      'readAt.$me': now,
      'unreadCounts.$me': 0,
      'unreadCounts.$other': increment,
    },
    createsConversation: false,
  );
}

/// Opening a chat: only my own `readAt` and unread count.
Map<String, Object?> markReadUpdate({
  required String me,
  required Object now,
}) => {'readAt.$me': now, 'unreadCounts.$me': 0};

/// A new, empty group (Admin only): me + [others] (distinct, without
/// me), [name] trimmed; no message yet, sorted by its creation time;
/// messageCount 0 and everyone's readCount 0.
Map<String, Object?> newGroup({
  required String me,
  required List<String> others,
  required String name,
  required Object now,
}) {
  final memberIds = [me, ...others.where((u) => u != me).toSet()];
  return {
    'type': 'group',
    'name': name.trim(),
    'memberIds': memberIds,
    'createdBy': me,
    'createdAt': now,
    'lastMessage': '',
    'lastMessageAt': now,
    'lastSenderId': me,
    'lastMessageId': '',
    'messageCount': 0,
    'readCount': {for (final u in memberIds) u: 0},
  };
}

/// A group message: the message, and the group update (last*, the new
/// [messageCount] = current + 1, my own readCount = it). [currentCount]
/// is read in the same transaction.
({Map<String, Object?> message, Map<String, Object?> group}) groupSendWrites({
  required String me,
  required String messageId,
  required String text,
  required int currentCount,
  required Object now,
}) {
  final count = currentCount + 1;
  return (
    message: {'senderId': me, 'text': text, 'createdAt': now},
    group: {
      'lastMessage': messagePreview(text),
      'lastMessageAt': now,
      'lastSenderId': me,
      'lastMessageId': messageId,
      'messageCount': count,
      'readCount.$me': count,
    },
  );
}

/// Opening a group: only my own readCount, set to the current count.
Map<String, Object?> groupMarkReadUpdate({
  required String me,
  required int messageCount,
}) => {'readCount.$me': messageCount};

/// "Delete chat" (for me only) on a DM or my self chat: my own
/// `clearedAt` (= [now], the server time) and my own unread count (0),
/// nothing else. The other person's copy is untouched.
Map<String, Object?> clearChatUpdate({
  required String me,
  required Object now,
}) => {'clearedAt.$me': now, 'unreadCounts.$me': 0};

/// "Delete chat" on a group: my own `clearedAt` (= [now]) and my own
/// readCount = the current [messageCount] (read in the same transaction),
/// so my unread becomes 0.
Map<String, Object?> groupClearChatUpdate({
  required String me,
  required Object now,
  required int messageCount,
}) => {'clearedAt.$me': now, 'readCount.$me': messageCount};

/// Undo of "Delete chat": removes only my own `clearedAt` key ([delete]
/// stands for `FieldValue.delete()`). My unread count stays 0.
Map<String, Object?> restoreChatUpdate({
  required String me,
  required Object delete,
}) => {'clearedAt.$me': delete};

/// The update "Delete chat" writes on [data] (a stored conversation) for
/// [me]: the group or the DM / self shape.
Map<String, Object?> clearUpdateFor(
  Map<String, Object?> data, {
  required String me,
  required Object now,
}) => data['type'] == 'group'
    ? groupClearChatUpdate(
        me: me,
        now: now,
        messageCount: (data['messageCount'] as num?)?.toInt() ?? 0,
      )
    : clearChatUpdate(me: me, now: now);

/// How many conversations one "Delete chat" transaction clears: Firestore
/// allows 20 rules access calls per transaction / batch (the clear rules
/// make none), and a small chunk keeps contention retries cheap.
const clearChunkSize = 20;
