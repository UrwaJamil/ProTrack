import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/state_views.dart';
import '../../projects/application/projects_providers.dart';
import '../application/chat_providers.dart';
import '../data/chat_repository.dart';
import '../data/conversation.dart';
import 'chat_paths.dart';
import 'widgets/delete_chats.dart';
import 'widgets/group_avatar.dart';
import 'widgets/message_composer.dart';
import 'widgets/messages_list.dart';

/// A group conversation, live: AppBar with the group avatar, name and
/// "N members" (tap → the members list); other people's bubbles show
/// their first name (colored) above the text. Any member reads and sends;
/// while open it marks the group read for me (my readCount = the count).
class GroupConversationScreen extends ConsumerStatefulWidget {
  const GroupConversationScreen({
    super.key,
    required this.cid,
    required this.adminView,
  });

  final String cid;
  final bool adminView;

  @override
  ConsumerState<GroupConversationScreen> createState() =>
      _GroupConversationScreenState();
}

class _GroupConversationScreenState
    extends ConsumerState<GroupConversationScreen> {
  bool _sending = false;
  bool _marking = false;

  String? get _me => ref.read(currentUidProvider);

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      conversationProvider(widget.cid),
      (_, next) => _markReadIfNeeded(next.value),
      fireImmediately: true,
    );
  }

  Future<void> _markReadIfNeeded(Conversation? c) async {
    final me = _me;
    if (c == null || me == null || _marking || c.unreadFor(me) == 0) return;
    _marking = true;
    try {
      await ref.read(chatRepositoryProvider).markGroupRead(c.id, me);
    } catch (e) {
      debugPrint('chat mark group read failed: $e');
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
          .sendToGroup(cid: widget.cid, me: me, text: text);
      return true;
    } catch (e) {
      // The real cause for the terminal; never the message text.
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
    final async = ref.watch(conversationProvider(widget.cid));
    final group = async.value;
    final membersPath = groupMembersPath(
      widget.cid,
      adminView: widget.adminView,
    );
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: group == null ? null : () => context.push(membersPath),
          child: Row(
            children: [
              const GroupAvatar(size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      group?.name ?? '…',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (group != null)
                      Text(
                        '${group.memberIds.length} members',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [ChatMenu(cid: widget.cid)],
      ),
      // Error first (see ChatsListBody): never an endless spinner.
      body: switch (async) {
        AsyncValue(hasValue: true, :final value) =>
          value == null
              ? const EmptyState(
                  icon: Icons.groups_outlined,
                  title: "This group isn't available",
                )
              : Column(
                  children: [
                    Expanded(child: _Messages(group: value)),
                    MessageComposer(onSend: _send, sending: _sending),
                  ],
                ),
        AsyncValue(hasError: true) => ErrorState(
          message: "We couldn't load this group.",
          onRetry: () => ref.invalidate(conversationProvider(widget.cid)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Messages extends ConsumerWidget {
  const _Messages({required this.group});

  final Conversation group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUidProvider);
    // No messages yet, or I deleted the chat and nothing newer came.
    if (group.hasNoMessages || (me != null && group.isHiddenFor(me))) {
      return const EmptyState(
        icon: Icons.waving_hand_outlined,
        title: 'No messages yet',
        message: 'Say hi to the group.',
      );
    }
    final profiles = ref.watch(
      userProfilesProvider(profilesKey(group.memberIds)),
    );
    final names = {
      for (final e in (profiles.value ?? const {}).entries)
        e.key: firstNameOf(e.value.name),
    };
    return MessagesList(cid: group.id, senderNames: names);
  }
}
