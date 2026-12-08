import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../projects/application/projects_providers.dart';
import '../../application/chat_providers.dart';
import '../../data/chat_repository.dart';
import '../../data/conversation.dart';

/// "Delete N chat(s)?": the dialog title.
String deleteChatsTitle(int count) =>
    count == 1 ? 'Delete 1 chat?' : 'Delete $count chats?';

/// The dialog text: the deletion is for me only. Groups say "members";
/// my self chat alone needs no note about anyone else.
String deleteChatsMessage(Iterable<Conversation> chats) {
  const mine = 'Messages are removed from your list only.';
  if (chats.isNotEmpty && chats.every((c) => c.isSelf)) return mine;
  if (chats.isNotEmpty && chats.every((c) => c.isGroup)) {
    return '$mine The other members keep their copy.';
  }
  return '$mine The other person keeps their copy.';
}

/// The confirm dialog (the app's AlertDialog style, a red "Delete").
/// True when confirmed.
Future<bool> confirmDeleteChats(
  BuildContext context,
  List<Conversation> chats,
) async {
  final colors = Theme.of(context).colorScheme;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('delete-chats-dialog'),
      title: Text(deleteChatsTitle(chats.length)),
      content: Text(deleteChatsMessage(chats)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('delete-chats-confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Asks, then deletes [chats] for me only ([ChatRepository.clearChats]),
/// and shows "Chat deleted" with Undo (removes my `clearedAt` again; the
/// rules allow exactly that). [onDeleted] runs once the write succeeded
/// (e.g. leave the selection mode, or close the conversation). Returns
/// whether the chats were deleted.
Future<bool> deleteChatsFlow(
  BuildContext context,
  WidgetRef ref,
  List<Conversation> chats, {
  VoidCallback? onDeleted,
}) async {
  final me = ref.read(currentUidProvider);
  if (me == null || chats.isEmpty) return false;
  if (!await confirmDeleteChats(context, chats)) return false;
  if (!context.mounted) return false;
  // Captured now: the snack must survive the screen closing.
  final messenger = ScaffoldMessenger.of(context);
  final repo = ref.read(chatRepositoryProvider);
  final cids = [for (final c in chats) c.id];
  try {
    await repo.clearChats(cids, me);
  } catch (e) {
    debugPrint('chat delete failed: ${e.runtimeType}');
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't delete. Try again.")),
    );
    return false;
  }
  onDeleted?.call();
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          cids.length == 1 ? 'Chat deleted' : '${cids.length} chats deleted',
        ),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            try {
              await repo.restoreChats(cids, me);
            } catch (e) {
              debugPrint('chat undo failed: ${e.runtimeType}');
              messenger.showSnackBar(
                const SnackBar(content: Text("Couldn't undo. Try again.")),
              );
            }
          },
        ),
      ),
    );
  return true;
}

/// The conversation's 3-dot menu: "Delete chat" (for me only; same
/// confirm as the Chats list), then back to the list. Shown only while
/// there is something to delete (the chat exists and is visible to me).
class ChatMenu extends ConsumerWidget {
  const ChatMenu({super.key, required this.cid});

  final String cid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUidProvider);
    final c = ref.watch(conversationProvider(cid)).value;
    if (me == null || c == null || c.isHiddenFor(me)) {
      return const SizedBox.shrink();
    }
    final error = Theme.of(context).colorScheme.error;
    return PopupMenuButton<String>(
      key: const ValueKey('chat-menu'),
      tooltip: 'More options',
      icon: const Icon(Icons.more_vert),
      onSelected: (_) => deleteChatsFlow(
        context,
        ref,
        [c],
        onDeleted: () {
          if (context.mounted) Navigator.of(context).maybePop();
        },
      ),
      itemBuilder: (_) => [
        PopupMenuItem(
          key: const ValueKey('chat-menu-delete'),
          value: 'delete',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.delete_outline, color: error),
            title: Text('Delete chat', style: TextStyle(color: error)),
          ),
        ),
      ],
    );
  }
}
