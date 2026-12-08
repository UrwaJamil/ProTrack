import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_controller.dart';
import '../../auth/data/app_user.dart';
import '../../projects/application/projects_providers.dart';
import '../data/chat_message.dart';
import '../data/chat_repository.dart';
import '../data/conversation.dart';

/// Messages per page in a conversation ("Load older" adds this many).
const messagePageSize = 30;

/// How long a chat stream may stay silent before its first event before
/// the screen shows its error state (a stalled listen never spins forever).
const chatLoadTimeout = Duration(seconds: 20);

/// No automatic retry for chat streams: Riverpod 3 retries failed
/// providers ~10 times (≈ 40 s) and reports them as loading meanwhile, so
/// a permission-denied or missing-index error would look like an endless
/// spinner. The screens' Retry buttons retry instead.
Duration? _noRetry(int retryCount, Object error) => null;

/// [source], but erroring with a [TimeoutException] when its *first* event
/// (data or error) doesn't arrive within [limit]. Later gaps are fine.
Stream<T> firstEventWithin<T>(Stream<T> source, Duration limit) {
  late final StreamController<T> controller;
  StreamSubscription<T>? subscription;
  Timer? timer;
  void firstEvent() {
    timer?.cancel();
    timer = null;
  }

  controller = StreamController<T>(
    onListen: () {
      timer = Timer(limit, () {
        timer = null;
        controller.addError(
          TimeoutException('No response from the server', limit),
        );
      });
      subscription = source.listen(
        (value) {
          firstEvent();
          controller.add(value);
        },
        onError: (Object error, StackTrace stack) {
          firstEvent();
          controller.addError(error, stack);
        },
        onDone: () {
          firstEvent();
          controller.close();
        },
      );
    },
    onCancel: () {
      firstEvent();
      return subscription?.cancel();
    },
  );
  return controller.stream;
}

/// "Now" for chat times and day separators: starts at `todayProvider` (a
/// fixed time in the dev preview and tests) and moves on with real time.
final chatClockProvider = Provider<DateTime Function()>((ref) {
  final base = ref.watch(todayProvider);
  final started = DateTime.now();
  return () => base.add(DateTime.now().difference(started));
});

/// My newest conversations, newest first, without the ones I deleted
/// that have nothing newer ([visibleConversations]); so the list, its
/// chip counts, the Chat tab dot and Search never show a deleted chat.
/// Errors (permission-denied, a missing index, a timeout) surface at
/// once; see [_noRetry].
final myConversationsProvider = StreamProvider<List<Conversation>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return firstEventWithin(
    ref
        .watch(chatRepositoryProvider)
        .watchMyConversations(uid)
        .map((all) => visibleConversations(all, me: uid)),
    chatLoadTimeout,
  );
}, retry: _noRetry);

/// Chats ticked in the Chats list's selection mode (long-press a row);
/// empty = not selecting. The "+" button hides while selecting.
final chatSelectionProvider =
    NotifierProvider<ChatSelectionController, Set<String>>(
      ChatSelectionController.new,
    );

class ChatSelectionController extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void toggle(String cid) =>
      state = state.contains(cid) ? ({...state}..remove(cid)) : {...state, cid};

  /// Drops chats that left the list (deleted elsewhere, filtered out of
  /// existence), so the count never lies.
  void retain(Set<String> cids) {
    final kept = state.intersection(cids);
    if (kept.length != state.length) state = kept;
  }

  void clear() => state = const {};
}

/// The Chats list filter chips.
enum ChatFilter {
  all('All'),
  unread('Unread'),
  groups('Groups');

  const ChatFilter(this.label);

  final String label;
}

/// [all] narrowed by [filter]: Unread = an unread count > 0 for [me];
/// Groups = group chats only. Order is kept (newest first).
List<Conversation> filterConversations(
  List<Conversation> all,
  ChatFilter filter, {
  required String me,
}) => switch (filter) {
  ChatFilter.all => all,
  ChatFilter.unread => [
    for (final c in all)
      if (c.unreadFor(me) > 0) c,
  ],
  ChatFilter.groups => [
    for (final c in all)
      if (c.isGroup) c,
  ],
};

final chatFilterProvider = NotifierProvider<ChatFilterController, ChatFilter>(
  ChatFilterController.new,
);

class ChatFilterController extends Notifier<ChatFilter> {
  @override
  ChatFilter build() => ChatFilter.all;

  void select(ChatFilter filter) => state = filter;
}

/// Whether the 3-dot "Create group" menu shows: only for Admins
/// (`users/{uid}.defaultRole == "leader"`, the same field the rules
/// check). False when auth isn't available (never throws, so the header
/// always builds). Overridable in tests.
final canCreateGroupsProvider = Provider<bool>((ref) {
  try {
    return ref.watch(
          authControllerProvider.select((s) => s.profile?.defaultRole),
        ) ==
        UserRole.leader;
  } catch (_) {
    return false;
  }
});

/// Whether the Chat tab shows its dot: true only once my conversations
/// have loaded and one has unread messages for me. Signed out, loading or
/// on error it is false (and never throws).
final hasUnreadChatsProvider = Provider<bool>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return false;
  return switch (ref.watch(myConversationsProvider)) {
    AsyncData(:final value) => value.any((c) => c.unreadFor(uid) > 0),
    _ => false,
  };
});

/// One conversation, live; `null` until its first message.
final conversationProvider = StreamProvider.autoDispose
    .family<Conversation?, String>(
      (ref, cid) => firstEventWithin(
        ref.watch(chatRepositoryProvider).watchConversation(cid),
        chatLoadTimeout,
      ),
      retry: _noRetry,
    );

/// How many of a conversation's newest messages are loaded.
final messageLimitProvider = NotifierProvider.autoDispose
    .family<MessageLimit, int, String>(MessageLimit.new);

class MessageLimit extends Notifier<int> {
  MessageLimit(this.cid);

  final String cid;

  @override
  int build() => messagePageSize;

  void loadOlder() => state += messagePageSize;
}

/// The newest [messageLimitProvider] messages, newest first; if I deleted
/// the chat, only those sent after that ("Delete chat" cuts my history;
/// a view rule, not a security boundary). Only watch it once the
/// conversation exists (the rules refuse reading messages of a
/// conversation that doesn't).
final chatMessagesProvider = StreamProvider.autoDispose
    .family<List<ChatMessage>, String>((ref, cid) {
      final limit = ref.watch(messageLimitProvider(cid));
      final me = ref.watch(currentUidProvider);
      final cut = ref.watch(
        conversationProvider(cid).select(
          (a) => me == null
              ? (pending: false, after: null)
              : (
                  pending: a.value?.isClearPendingFor(me) ?? false,
                  after: a.value?.clearedAt[me],
                ),
        ),
      );
      // Just deleted, server time not back yet: show nothing older.
      if (cut.pending) return Stream.value(const []);
      return firstEventWithin(
        ref
            .watch(chatRepositoryProvider)
            .watchMessages(cid, limit: limit, after: cut.after),
        chatLoadTimeout,
      );
    }, retry: _noRetry);
