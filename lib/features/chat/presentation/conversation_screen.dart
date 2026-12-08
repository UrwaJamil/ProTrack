import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../projects/application/projects_providers.dart';
import '../application/chat_providers.dart';
import '../data/chat_repository.dart';
import '../data/conversation.dart';
import 'widgets/delete_chats.dart';
import 'widgets/message_composer.dart';
import 'widgets/messages_list.dart';

/// A 1:1 conversation with [otherUid], live. Before the first message the
/// conversation doesn't exist and nothing is written: the screen shows
/// "Say hello" and the first Send creates it with that message. While
/// open, it marks the conversation read for me. The 3-dot menu's "Delete
/// chat" deletes it for me only, then closes the screen; after that (or
/// when opened from New chat later) it shows only newer messages, or
/// "Say hello" when there are none.
class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({
    super.key,
    required this.otherUid,
    required this.adminView,
  });

  final String otherUid;
  final bool adminView;

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  bool _sending = false;
  bool _marking = false;

  String? get _me => ref.read(currentUidProvider);

  /// `dm_<a>_<b>`, or `dm_<me>_<me>` for "Message yourself".
  String? get _cid {
    final me = _me;
    if (me == null) return null;
    return dmConversationId(me, widget.otherUid);
  }

  bool get _self => _me == widget.otherUid;

  @override
  void initState() {
    super.initState();
    final cid = _cid;
    if (cid == null) return;
    ref.listenManual(
      conversationProvider(cid),
      (_, next) => _markReadIfNeeded(next.value),
      fireImmediately: true,
    );
  }

  /// Opening the chat (or a new message arriving while it's open) resets
  /// my unread count. One write at a time.
  Future<void> _markReadIfNeeded(Conversation? c) async {
    final me = _me;
    if (c == null || me == null || _marking || c.unreadFor(me) == 0) return;
    _marking = true;
    try {
      await ref.read(chatRepositoryProvider).markRead(c.id, me);
    } catch (_) {
      // Best effort: the badge stays until the next successful open.
    } finally {
      _marking = false;
    }
  }

  Future<bool> _send(String text) async {
    final me = _me;
    if (me == null) return false;
    setState(() => _sending = true);
    try {
      await ref
          .read(chatRepositoryProvider)
          .send(me: me, other: widget.otherUid, text: text);
      return true;
    } catch (e) {
      // The real cause for the terminal (e.g. "[cloud_firestore/
      // permission-denied] …"); never the message text. Users keep the
      // short SnackBar.
      debugPrint('chat send failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't send. Try again.")),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profiles = ref.watch(
      userProfilesProvider(profilesKey([widget.otherUid])),
    );
    final name =
        profiles.value?[widget.otherUid]?.name ??
        (profiles.hasError || profiles.hasValue ? 'Unknown' : '…');
    final cid = _cid;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            UserAvatar.maybeUser(
              profiles.value?[widget.otherUid],
              uid: widget.otherUid,
              name: name,
              size: 34,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _self ? 'You' : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [if (cid != null) ChatMenu(cid: cid)],
      ),
      body: cid == null
          ? const EmptyState(
              icon: Icons.chat_bubble_outline,
              title: 'Sign in to chat',
            )
          : Column(
              children: [
                Expanded(
                  child: _Body(cid: cid, name: name, self: _self),
                ),
                MessageComposer(onSend: _send, sending: _sending),
              ],
            ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.cid, required this.name, required this.self});

  final String cid;
  final String name;
  final bool self;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUidProvider);
    // Error first (see ChatsListBody): never an endless spinner.
    return switch (ref.watch(conversationProvider(cid))) {
      AsyncValue(hasValue: true, :final value) =>
        // Deleted by me with nothing newer: like a new chat.
        value != null && (me == null || !value.isHiddenFor(me))
            ? MessagesList(cid: cid)
            : self
            ? const EmptyState(
                icon: Icons.sticky_note_2_outlined,
                title: 'Message yourself: notes, links, reminders',
              )
            : EmptyState(
                icon: Icons.waving_hand_outlined,
                title: 'Say hello to $name',
                message: 'Your first message starts the chat.',
              ),
      AsyncValue(hasError: true) => ErrorState(
        message: "We couldn't load this chat.",
        onRetry: () => ref.invalidate(conversationProvider(cid)),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}
