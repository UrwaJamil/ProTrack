import '../../features/auth/data/app_user.dart';
import '../../features/chat/data/chat_message.dart';
import '../../features/chat/data/chat_repository.dart';
import '../../features/chat/data/conversation.dart';
import '../../features/chat/data/user_directory_repository.dart';
import 'live_store.dart';
import 'preview_meeting_repository.dart' show PreviewPermissionDenied;

/// In-memory [ChatRepository] for the dev preview and widget tests. It
/// refuses what `firestore.rules` refuses: reading or writing a
/// conversation you're not in (a missing DM only by its two people; my
/// self chat `dm_<me>_<me>` only by me), sending as someone else, a chat
/// with a user who doesn't exist, empty or over-long text, and marking
/// read for anyone but yourself. A send applies the same counter rules:
/// the other member's unread count + 1, mine 0, my readAt = now; a self
/// chat keeps `{me: 0}` and touches no other key. Groups: only Admins
/// ([isAdmin]) create them (2–30 distinct members incl. me, a trimmed name
/// of 1–50); only members read, send (messageCount + 1, my readCount =
/// it) and mark read (my readCount = the count). "Delete chat" (for me
/// only) sets only my own `clearedAt` (= now) and resets only my unread
/// (DM: my count 0; group: my readCount = messageCount), members only;
/// Undo removes only my own key. Messages are never deleted.
class PreviewChatRepository implements ChatRepository {
  PreviewChatRepository({
    required this.currentUid,
    required this.userExists,
    bool Function(String uid)? isAdmin,
    Iterable<Conversation> conversations = const [],
    Map<String, List<ChatMessage>> messages = const {},
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       _isAdmin = isAdmin ?? ((_) => false) {
    for (final c in conversations) {
      _conversations[c.id] = c;
    }
    for (final e in messages.entries) {
      _messages[e.key] = [...e.value];
    }
  }

  /// The signed-in uid, as the rules' `request.auth.uid` sees it.
  final String? Function() currentUid;
  final bool Function(String uid) userExists;
  final DateTime Function() _now;

  /// `users/{uid}.defaultRole == "leader"`, as the rules' `get()` sees it.
  final bool Function(String uid) _isAdmin;

  final _conversations = <String, Conversation>{};
  final _messages = <String, List<ChatMessage>>{};
  final _store = LiveStore();
  var _nextId = 0;

  /// Every write that went through, for tests ("send:dm_a_b", "read:…").
  final calls = <String>[];

  /// Makes the next send fail (e.g. offline).
  Object? sendError;

  /// Makes the next clear / restore fail.
  Object? clearError;

  /// The stored conversation, read directly (tests; no rules check).
  Conversation? conversation(String cid) => _conversations[cid];

  String _me() {
    final me = currentUid();
    if (me == null) throw const PreviewPermissionDenied('signed out');
    return me;
  }

  Conversation? _readable(String cid) {
    final me = _me();
    final c = _conversations[cid];
    if (c == null) {
      final parts = cid.split('_');
      final mine =
          parts.length == 3 &&
          parts[0] == 'dm' &&
          (parts[1] == me || parts[2] == me);
      if (!mine) throw const PreviewPermissionDenied('not your chat');
      return null;
    }
    if (!c.memberIds.contains(me)) {
      throw const PreviewPermissionDenied('not a member');
    }
    return c;
  }

  @override
  Stream<List<Conversation>> watchMyConversations(String uid) {
    if (uid != _me()) {
      return Stream.error(const PreviewPermissionDenied('not your list'));
    }
    return _store.watch(() {
      final mine = [
        for (final c in _conversations.values)
          if (c.memberIds.contains(uid)) c,
      ]..sort((a, b) => b.lastMessageAt!.compareTo(a.lastMessageAt!));
      return mine.take(conversationListLimit).toList();
    });
  }

  @override
  Stream<Conversation?> watchConversation(String cid) {
    try {
      _readable(cid);
    } on PreviewPermissionDenied catch (e) {
      return Stream.error(e);
    }
    return _store.watch(() => _conversations[cid]);
  }

  @override
  Stream<List<ChatMessage>> watchMessages(
    String cid, {
    required int limit,
    DateTime? after,
  }) {
    try {
      if (_readable(cid) == null) {
        throw const PreviewPermissionDenied('no conversation yet');
      }
    } on PreviewPermissionDenied catch (e) {
      return Stream.error(e);
    }
    return _store.watch(() {
      final all = [
        for (final m in [...?_messages[cid]])
          if (after == null || m.createdAt!.isAfter(after)) m,
      ]..sort((a, b) => b.createdAt!.compareTo(a.createdAt!));
      return all.take(limit).toList();
    });
  }

  @override
  Future<void> send({
    required String me,
    required String other,
    required String text,
  }) async {
    if (sendError case final error?) {
      sendError = null;
      throw error;
    }
    if (me != _me()) throw const PreviewPermissionDenied('sender is not me');
    final self = me == other;
    // Like the rules: the other user must exist (not checked for a self
    // chat, which only I can create).
    if (!self && !userExists(other)) {
      throw const PreviewPermissionDenied('no such user');
    }
    if (text.isEmpty || text.length > maxMessageLength) {
      throw const PreviewPermissionDenied('text must be 1–2000 characters');
    }
    final cid = dmConversationId(me, other);
    final now = _now();
    final id = 'pm${_nextId++}';
    final current = _conversations[cid];
    if (current != null && !current.memberIds.contains(me)) {
      throw const PreviewPermissionDenied('not a member');
    }
    _messages
        .putIfAbsent(cid, () => [])
        .add(ChatMessage(id: id, senderId: me, text: text, createdAt: now));
    _conversations[cid] = current == null
        ? Conversation(
            id: cid,
            memberIds: dmMemberIds(me, other),
            createdAt: now,
            lastMessage: messagePreview(text),
            lastMessageAt: now,
            lastSenderId: me,
            lastMessageId: id,
            readAt: {me: now},
            // A self chat's only count is mine, always 0.
            unreadCounts: self ? {me: 0} : {me: 0, other: 1},
          )
        : current.copyWith(
            lastMessage: messagePreview(text),
            lastMessageAt: now,
            lastSenderId: me,
            lastMessageId: id,
            readAt: {...current.readAt, me: now},
            unreadCounts: self
                ? {me: 0}
                : {
                    ...current.unreadCounts,
                    me: 0,
                    other: current.unreadFor(other) + 1,
                  },
          );
    calls.add('send:$cid');
    _store.notify();
  }

  @override
  Future<void> markRead(String cid, String me) async {
    if (me != _me()) {
      throw const PreviewPermissionDenied("only your own readAt");
    }
    final c = _readable(cid);
    if (c == null) throw const PreviewPermissionDenied('no conversation');
    _conversations[cid] = c.copyWith(
      readAt: {...c.readAt, me: _now()},
      unreadCounts: {...c.unreadCounts, me: 0},
    );
    calls.add('read:$cid');
    _store.notify();
  }

  @override
  Future<String> createGroup({
    required String me,
    required String name,
    required List<String> others,
  }) async {
    if (me != _me()) throw const PreviewPermissionDenied('creator is not me');
    if (!_isAdmin(me)) {
      throw const PreviewPermissionDenied('only Admins create groups');
    }
    if (name.trim() != name || validateGroupName(name) != null) {
      throw const PreviewPermissionDenied('name must be trimmed, 1–50');
    }
    final memberIds = [me, ...others];
    if (memberIds.toSet().length != memberIds.length) {
      throw const PreviewPermissionDenied('duplicate members');
    }
    if (memberIds.length < minGroupMembers ||
        memberIds.length > maxGroupMembers) {
      throw const PreviewPermissionDenied('2–30 members');
    }
    final id = 'grp${_nextId++}';
    final now = _now();
    _conversations[id] = Conversation(
      id: id,
      type: 'group',
      name: name,
      memberIds: memberIds,
      createdBy: me,
      createdAt: now,
      lastMessage: '',
      lastMessageAt: now,
      lastSenderId: me,
      lastMessageId: '',
      readCount: {for (final u in memberIds) u: 0},
    );
    calls.add('createGroup:$id');
    _store.notify();
    return id;
  }

  Conversation _group(String cid) {
    final c = _readable(cid);
    if (c == null || !c.isGroup) {
      throw const PreviewPermissionDenied('no such group');
    }
    return c;
  }

  @override
  Future<void> sendToGroup({
    required String cid,
    required String me,
    required String text,
  }) async {
    if (sendError case final error?) {
      sendError = null;
      throw error;
    }
    if (me != _me()) throw const PreviewPermissionDenied('sender is not me');
    final g = _group(cid);
    if (text.isEmpty || text.length > maxMessageLength) {
      throw const PreviewPermissionDenied('text must be 1–2000 characters');
    }
    final now = _now();
    final id = 'pm${_nextId++}';
    final count = g.messageCount + 1;
    _messages
        .putIfAbsent(cid, () => [])
        .add(ChatMessage(id: id, senderId: me, text: text, createdAt: now));
    _conversations[cid] = g.copyWith(
      lastMessage: messagePreview(text),
      lastMessageAt: now,
      lastSenderId: me,
      lastMessageId: id,
      messageCount: count,
      readCount: {...g.readCount, me: count},
    );
    calls.add('sendGroup:$cid');
    _store.notify();
  }

  @override
  Future<void> clearChats(List<String> cids, String me) async {
    if (clearError case final error?) {
      clearError = null;
      throw error;
    }
    if (me != _me()) {
      throw const PreviewPermissionDenied('only your own clearedAt');
    }
    // Like one transaction: check everything first, then write all.
    final updates = <String, Conversation>{};
    for (final cid in cids.toSet()) {
      final c = _readable(cid);
      if (c == null) continue; // missing: skipped, like the repository
      final now = _now();
      updates[cid] = c.copyWith(
        clearedAt: {...c.clearedAt, me: now},
        readCount: c.isGroup ? {...c.readCount, me: c.messageCount} : null,
        unreadCounts: c.isGroup ? null : {...c.unreadCounts, me: 0},
      );
    }
    _conversations.addAll(updates);
    calls.addAll([for (final cid in updates.keys) 'clear:$cid']);
    _store.notify();
  }

  @override
  Future<void> restoreChats(List<String> cids, String me) async {
    if (clearError case final error?) {
      clearError = null;
      throw error;
    }
    if (me != _me()) {
      throw const PreviewPermissionDenied('only your own clearedAt');
    }
    final updates = <String, Conversation>{};
    for (final cid in cids.toSet()) {
      final c = _readable(cid);
      if (c == null) throw const PreviewPermissionDenied('no conversation');
      updates[cid] = c.copyWith(clearedAt: {...c.clearedAt}..remove(me));
    }
    _conversations.addAll(updates);
    calls.addAll([for (final cid in updates.keys) 'restore:$cid']);
    _store.notify();
  }

  @override
  Future<void> markGroupRead(String cid, String me) async {
    if (me != _me()) {
      throw const PreviewPermissionDenied('only your own readCount');
    }
    final g = _group(cid);
    _conversations[cid] = g.copyWith(
      readCount: {...g.readCount, me: g.messageCount},
    );
    calls.add('readGroup:$cid');
    _store.notify();
  }
}

/// In-memory [UserDirectoryRepository]: the same paging (by name, pages
/// of [directoryPageSize]) and name / email prefix search as Firestore.
class PreviewUserDirectory implements UserDirectoryRepository {
  PreviewUserDirectory(Iterable<AppUser> users) : _users = mergePeople(users);

  final List<AppUser> _users;

  /// Every call, for tests ("page:0", "page:30", "search:mo").
  final calls = <String>[];

  /// Makes the next call fail.
  Object? error;

  void _maybeFail() {
    if (error case final e?) {
      error = null;
      throw e;
    }
  }

  @override
  Future<UserPage> page({Object? cursor}) async {
    final start = cursor as int? ?? 0;
    calls.add('page:$start');
    _maybeFail();
    final end = (start + directoryPageSize).clamp(0, _users.length);
    return UserPage(
      users: _users.sublist(start, end),
      hasMore: end - start == directoryPageSize,
      cursor: end,
    );
  }

  @override
  Future<List<AppUser>> search(String query) async {
    calls.add('search:$query');
    _maybeFail();
    final name = titleCaseQuery(query);
    final email = emailLowerFor(query);
    if (name.isEmpty && email.isEmpty) return const [];
    return mergePeople([
      ..._users
          .where((u) => name.isNotEmpty && u.name.startsWith(name))
          .take(directoryPageSize),
      ..._users
          .where(
            (u) => email.isNotEmpty && emailLowerFor(u.email).startsWith(email),
          )
          .take(directoryPageSize),
    ]);
  }
}
