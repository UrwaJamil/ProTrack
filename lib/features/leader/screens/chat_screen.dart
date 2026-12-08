import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../chat/application/chat_providers.dart';
import '../../chat/presentation/chat_paths.dart';
import '../../chat/presentation/chats_list_body.dart';

/// The Chat tab on both dashboards (`/leader/chat`, `/member/chat`): the
/// chats list, with a "+" button for a new chat. Its own Scaffold puts the
/// button above the shell's bottom nav, with no second app bar. The "+"
/// hides while chats are selected (long-press, "Delete chat").
class ChatScreen extends ConsumerWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selecting = ref.watch(
      chatSelectionProvider.select((s) => s.isNotEmpty),
    );
    final adminView = !GoRouterState.of(context).matchedLocation
        .startsWith('/member');
    return Scaffold(
      body: ChatsListBody(adminView: adminView),
      floatingActionButton: selecting
          ? null
          : FloatingActionButton(
              tooltip: 'New chat',
              shape: const CircleBorder(),
              onPressed: () => context.push(newChatPath(adminView: adminView)),
              child: const Icon(Icons.add),
            ),
    );
  }
}
