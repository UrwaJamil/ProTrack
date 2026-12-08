import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/user_repository.dart';
import 'chat_message.dart';
import 'chat_payloads.dart';
import 'conversation.dart';

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository(ref.watch(firestoreProvider)),
);

/// How many of my newest conversations the Chats list (and the tab's
/// unread dot) watches.
const conversationListLimit = 100;

/// Chat v1: 1:1 conversations (`conversations/{cid}`) and their
/// `messages`. Permissions are enforced by Firestore rules (members only;
/// the sender is me; text 1–2000; a message and its conversation update
/// are one write). No notification is written per message.
class ChatRepository {
  ChatRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _conversations =>
      _firestore.collection('conversations');

  /// My newest conversations, newest first. Needs the composite index
  /// `conversations (memberIds CONTAINS, lastMessageAt DESC)`.
  Stream<List<Conversation>> watchMyConversations(String uid) => _conversations
      .where('memberIds', arrayContains: uid)
      .orderBy('lastMessageAt', descending: true)
      .limit(conversationListLimit)
      .snapshots()
      .map(
        (snap) => [
          for (final doc in snap.docs) Conversation.fromMap(doc.id, doc.data()),
        ],
      );

  /// `null` until the first message creates it.
  Stream<Conversation?> watchConversation(String cid) =>
      _conversations.doc(cid).snapshots().map((doc) {
        final data = doc.data();
        return data == null ? null : Conversation.fromMap(doc.id, data);
      });

  /// The newest [limit] messages, newest first; with [after], only those
  /// sent after it (my "Delete chat" cut-off). The filter is on the field
  /// the query is ordered by, so no composite index is needed.
  Stream<List<ChatMessage>> watchMessages(
    String cid, {
    required int limit,
    DateTime? after,
  }) {
    Query<Map<String, dynamic>> query = _conversations
        .doc(cid)
        .collection('messages');
    if (after != null) {
      query = query.where(
        'createdAt',
        isGreaterThan: Timestamp.fromDate(after),
      );
    }
    return query
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => [
            for (final doc in snap.docs)
              ChatMessage.fromMap(doc.id, doc.data()),
          ],
        );
  }

  /// Sends [text] (already normalized and valid) from [me] to [other]. One
  /// transaction: the first message creates the conversation with it;
  /// later ones update its last* fields, my readAt / unread count and
  /// the other member's unread count (+1).
  Future<void> send({
    required String me,
    required String other,
    required String text,
  }) {
    final convRef = _conversations.doc(dmConversationId(me, other));
    return _firestore.runTransaction((tx) async {
      final current = await tx.get(convRef);
      final messageRef = convRef.collection('messages').doc();
      final writes = sendWrites(
        me: me,
        other: other,
        messageId: messageRef.id,
        text: text,
        conversationExists: current.exists,
        now: FieldValue.serverTimestamp(),
        increment: FieldValue.increment(1),
      );
      tx.set(messageRef, writes.message);
      if (writes.createsConversation) {
        tx.set(convRef, writes.conversation);
      } else {
        tx.update(convRef, writes.conversation);
      }
    });
  }

  /// Marks the conversation read for [me] (my readAt = now, my count 0).
  Future<void> markRead(String cid, String me) => _conversations
      .doc(cid)
      .update(markReadUpdate(me: me, now: FieldValue.serverTimestamp()));

  /// Creates an empty group (rules: Admins only) and returns its id.
  Future<String> createGroup({
    required String me,
    required String name,
    required List<String> others,
  }) async {
    final ref = _conversations.doc();
    await ref.set(
      newGroup(
        me: me,
        others: others,
        name: name,
        now: FieldValue.serverTimestamp(),
      ),
    );
    return ref.id;
  }

  /// Sends [text] (normalized, valid) to group [cid]: one transaction that
  /// reads messageCount, writes the message, last*, messageCount + 1 and
  /// my own readCount (concurrent senders retry).
  Future<void> sendToGroup({
    required String cid,
    required String me,
    required String text,
  }) {
    final groupRef = _conversations.doc(cid);
    return _firestore.runTransaction((tx) async {
      final current = await tx.get(groupRef);
      final data = current.data();
      if (data == null) throw StateError('This group no longer exists.');
      final messageRef = groupRef.collection('messages').doc();
      final writes = groupSendWrites(
        me: me,
        messageId: messageRef.id,
        text: text,
        currentCount: (data['messageCount'] as num?)?.toInt() ?? 0,
        now: FieldValue.serverTimestamp(),
      );
      tx.set(messageRef, writes.message);
      tx.update(groupRef, writes.group);
    });
  }

  /// "Delete chat" for [me] only, on every conversation in [cids] (DMs,
  /// my self chat, groups): my own `clearedAt` = server time and my
  /// unread reset (DM: my count 0; group: my readCount = messageCount,
  /// read in the same transaction). Chunks of [clearChunkSize] per
  /// transaction; a missing conversation is skipped. No message is
  /// deleted and nobody else's copy changes.
  Future<void> clearChats(List<String> cids, String me) async {
    final unique = cids.toSet().toList();
    for (var i = 0; i < unique.length; i += clearChunkSize) {
      final chunk = unique.skip(i).take(clearChunkSize).toList();
      await _firestore.runTransaction((tx) async {
        final refs = [for (final cid in chunk) _conversations.doc(cid)];
        final snaps = [for (final ref in refs) await tx.get(ref)];
        for (final snap in snaps) {
          final data = snap.data();
          if (data == null) continue;
          tx.update(
            snap.reference,
            clearUpdateFor(data, me: me, now: FieldValue.serverTimestamp()),
          );
        }
      });
    }
  }

  /// Undo of [clearChats]: removes only my own `clearedAt` key on each
  /// (one batch per chunk). My unread stays 0.
  Future<void> restoreChats(List<String> cids, String me) async {
    final unique = cids.toSet().toList();
    for (var i = 0; i < unique.length; i += clearChunkSize) {
      final batch = _firestore.batch();
      for (final cid in unique.skip(i).take(clearChunkSize)) {
        batch.update(
          _conversations.doc(cid),
          restoreChatUpdate(me: me, delete: FieldValue.delete()),
        );
      }
      await batch.commit();
    }
  }

  /// Marks group [cid] read for [me]: my readCount = the current count,
  /// read in the same transaction.
  Future<void> markGroupRead(String cid, String me) {
    final groupRef = _conversations.doc(cid);
    return _firestore.runTransaction((tx) async {
      final data = (await tx.get(groupRef)).data();
      if (data == null) return;
      tx.update(
        groupRef,
        groupMarkReadUpdate(
          me: me,
          messageCount: (data['messageCount'] as num?)?.toInt() ?? 0,
        ),
      );
    });
  }
}
