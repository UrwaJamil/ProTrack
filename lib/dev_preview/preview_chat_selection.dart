import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/chat/application/chat_providers.dart';
import '../features/chat/presentation/widgets/delete_chats.dart';
import '../features/leader/screens/chat_screen.dart';
import 'mock/mock_chats.dart';

/// The preview route of [PreviewChatSelection].
const previewChatSelectPath = '/preview/chat-select';

/// Preview only: the Chat tab in selection mode (long-press), with Hamza's
/// chat and the Design Team group ticked; with [confirm], the "Delete 2
/// chats?" dialog opens too (Delete really deletes them for Tariq in the
/// preview fake; Undo brings them back).
class PreviewChatSelection extends ConsumerStatefulWidget {
  const PreviewChatSelection({super.key, this.confirm = false});

  final bool confirm;

  @override
  ConsumerState<PreviewChatSelection> createState() =>
      _PreviewChatSelectionState();
}

class _PreviewChatSelectionState extends ConsumerState<PreviewChatSelection> {
  late final ChatSelectionController _selection;

  @override
  void initState() {
    super.initState();
    _selection = ref.read(chatSelectionProvider.notifier);
    final picked = {MockChats.tariqHamza, MockChats.designTeam};
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      for (final cid in picked) {
        if (!ref.read(chatSelectionProvider).contains(cid)) {
          _selection.toggle(cid);
        }
      }
      if (!widget.confirm) return;
      final all = await ref.read(myConversationsProvider.future);
      if (!mounted) return;
      await deleteChatsFlow(context, ref, [
        for (final c in all)
          if (picked.contains(c.id)) c,
      ], onDeleted: _selection.clear);
    });
  }

  @override
  void dispose() {
    // Leaving the preview screen leaves the selection mode.
    WidgetsBinding.instance.addPostFrameCallback((_) => _selection.clear());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const ChatScreen();
}
