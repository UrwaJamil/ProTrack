import 'package:cloud_firestore/cloud_firestore.dart';

/// Longest message text (Firestore rules: 1–2000).
const maxMessageLength = 2000;

/// Longest `lastMessage` preview on the conversation (rules: ≤ 200).
const maxPreviewLength = 200;

/// The text as it is sent: trimmed. Empty means "nothing to send".
String normalizeMessageText(String raw) => raw.trim();

/// `null` when [text] (already normalized) can be sent, else the reason.
String? validateMessageText(String text) {
  if (text.isEmpty) return 'Type a message';
  if (text.length > maxMessageLength) {
    return 'Messages can be at most $maxMessageLength characters';
  }
  return null;
}

/// The conversation's `lastMessage`: the text itself when it is short,
/// else its first [maxPreviewLength] characters (by code point, so an
/// emoji is never cut in half).
String messagePreview(String text) {
  final runes = text.runes;
  if (runes.length <= maxPreviewLength) return text;
  return String.fromCharCodes(runes.take(maxPreviewLength));
}

/// `conversations/{cid}/messages/{mid}`. Never edited or deleted (v1).
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    this.createdAt,
  });

  final String id;
  final String senderId;
  final String text;

  /// Null while the server timestamp is pending; shown as "now".
  final DateTime? createdAt;

  factory ChatMessage.fromMap(String id, Map<String, dynamic> map) {
    final at = map['createdAt'];
    return ChatMessage(
      id: id,
      senderId: map['senderId'] as String? ?? '',
      text: map['text'] as String? ?? '',
      createdAt: switch (at) {
        Timestamp t => t.toDate(),
        DateTime d => d,
        _ => null,
      },
    );
  }

  Map<String, dynamic> toMap() => {
    'senderId': senderId,
    'text': text,
    if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
  };
}
