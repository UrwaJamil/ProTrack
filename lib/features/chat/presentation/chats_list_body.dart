import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/data/app_user.dart';
import '../../projects/application/projects_providers.dart';
import '../application/chat_providers.dart';
import '../application/chat_time.dart';
import '../data/conversation.dart';
import 'chat_paths.dart';
import 'widgets/chat_filter_chip.dart';
import 'widgets/conversation_tile.dart';
import 'widgets/delete_chats.dart';
import 'widgets/group_avatar.dart';

/// A row's preview: "You: …" for my last message (not in my self chat),
/// "Sender: …" in groups, "Group created" in a group without messages.
String chatPreview(
  Conversation c, {
  required String me,
  required Map<String, AppUser> names,
}) {
  if (c.isGroup) {
    if (c.hasNoMessages) return 'Group created';
    if (c.lastSenderId == me) return 'You: ${c.lastMessage}';
    final sender = names[c.lastSenderId]?.name;
    return sender == null
        ? c.lastMessage
        : '${firstNameOf(sender)}: ${c.lastMessage}';
  }
  if (!c.isSelf && c.lastSenderId == me) return 'You: ${c.lastMessage}';
  return c.lastMessage;
}

/// The Chat tab's body (both dashboards), WhatsApp style: "Chat" with a
/// 3-dot menu (Admins only: "Create group") on the right, the All /
/// Unread / Groups chips below it, then flat rows separated by thin
/// dividers. The "+" button lives on `ChatScreen`.
///
/// Long-press a row to select it (WhatsApp style): the header becomes
/// "N selected" with a close (x) and a trash button, taps toggle rows, the
/// chips keep filtering, and back leaves the selection. The trash deletes
/// the selected chats for me only ([deleteChatsFlow]).
class ChatsListBody extends ConsumerWidget {
  const ChatsListBody({super.key, required this.adminView});

  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversations = ref.watch(myConversationsProvider);
    final filter = ref.watch(chatFilterProvider);
    final me = ref.watch(currentUidProvider) ?? '';
    final selection = ref.watch(chatSelectionProvider);
    // Chats that left the list (deleted, or deleted on another device)
    // leave the selection too.
    ref.listen(myConversationsProvider, (_, next) {
      if (next.value case final list?) {
        ref.read(chatSelectionProvider.notifier).retain({
          for (final c in list) c.id,
        });
      }
    });
    final all = conversations.value ?? const <Conversation>[];
    return PopScope(
      // Back first leaves the selection mode.
      canPop: selection.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(chatSelectionProvider.notifier).clear();
      },
      child: CenteredContent(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (selection.isEmpty)
              const _Header()
            else
              _SelectionBar(
                selected: [
                  for (final c in all)
                    if (selection.contains(c.id)) c,
                ],
              ),
            _Filters(
              // Counts from the same filter the list uses; unknown while
              // loading.
              counts: switch (conversations.value) {
                final list? => {
                  for (final f in ChatFilter.values)
                    f: filterConversations(list, f, me: me).length,
                },
                null => const {},
              },
            ),
            // Error first: an error with no data shows the error state even
            // while a reload is pending, so the list never spins forever
            // (e.g. rules or the index not deployed yet).
            Expanded(
              child: switch (conversations) {
                AsyncValue(:final value?) => _FilteredList(
                  conversations: filterConversations(value, filter, me: me),
                  filter: filter,
                  adminView: adminView,
                ),
                AsyncValue(hasError: true) => ErrorState(
                  message: "We couldn't load your chats.",
                  onRetry: () => ref.invalidate(myConversationsProvider),
                ),
                _ => const Center(child: CircularProgressIndicator()),
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// The header while selecting: close (x), "N selected", and a red trash
/// that asks, then deletes the selected chats for me only.
class _SelectionBar extends ConsumerWidget {
  const _SelectionBar({required this.selected});

  final List<Conversation> selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final selection = ref.read(chatSelectionProvider.notifier);
    return Padding(
      key: const ValueKey('chat-selection-bar'),
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Cancel selection',
            icon: const Icon(Icons.close),
            onPressed: selection.clear,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                '${selected.length} selected',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('chat-selection-delete'),
            tooltip: selected.length == 1 ? 'Delete chat' : 'Delete chats',
            icon: Icon(Icons.delete_outline, color: theme.colorScheme.error),
            onPressed: selected.isEmpty
                ? null
                : () => deleteChatsFlow(
                    context,
                    ref,
                    selected,
                    onDeleted: selection.clear,
                  ),
          ),
        ],
      ),
    );
  }
}

/// "Chat" on the left; the 3-dot menu on the right only when it has an
/// item, i.e. for Admins ("Create group").
class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canCreateGroups = ref.watch(canCreateGroupsProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Chat',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (canCreateGroups)
            PopupMenuButton<String>(
              tooltip: 'More options',
              icon: const Icon(Icons.more_vert),
              onSelected: (_) => context.push(newGroupPath),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'create-group',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.group_add_outlined),
                    title: Text('Create group'),
                  ),
                ),
              ],
            )
          else
            // Same height as the menu button, so the chips don't move.
            const SizedBox(height: 48),
        ],
      ),
    );
  }
}

/// All / Unread / Groups, single-select (All by default): colored chips
/// ([ChatFilterChip]) in a horizontally scrolling row, with room above and
/// below for the selected chip's shadow.
class _Filters extends ConsumerWidget {
  const _Filters({required this.counts});

  final Map<ChatFilter, int> counts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(chatFilterProvider);
    final controller = ref.read(chatFilterProvider.notifier);
    return SingleChildScrollView(
      key: const ValueKey('chat-filters'),
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(
        children: [
          for (final f in ChatFilter.values) ...[
            if (f != ChatFilter.values.first) const SizedBox(width: 8),
            ChatFilterChip(
              key: ValueKey('chat-filter-${f.name}'),
              filter: f,
              count: counts[f],
              selected: selected == f,
              onTap: () => controller.select(f),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilteredList extends ConsumerWidget {
  const _FilteredList({
    required this.conversations,
    required this.filter,
    required this.adminView,
  });

  final List<Conversation> conversations;
  final ChatFilter filter;
  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (conversations.isEmpty) {
      return switch (filter) {
        ChatFilter.all => const EmptyState(
          icon: Icons.chat_bubble_outline,
          title: 'No chats yet',
          message: 'Tap + to message anyone on the team.',
        ),
        ChatFilter.unread => const EmptyState(
          icon: Icons.mark_chat_read_outlined,
          title: 'No unread chats',
        ),
        ChatFilter.groups => EmptyState(
          icon: Icons.groups_outlined,
          title: 'No groups yet',
          message: ref.watch(canCreateGroupsProvider)
              ? 'Use ⋮ › Create group to start one.'
              : 'Groups an Admin adds you to show up here.',
        ),
      };
    }
    return _List(conversations: conversations, adminView: adminView);
  }
}

class _List extends ConsumerWidget {
  const _List({required this.conversations, required this.adminView});

  final List<Conversation> conversations;
  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUidProvider) ?? '';
    final now = ref.watch(chatClockProvider)();
    final selection = ref.watch(chatSelectionProvider);
    final selecting = selection.isNotEmpty;
    final selector = ref.read(chatSelectionProvider.notifier);
    // While selecting, a tap toggles; a long-press always toggles (and so
    // starts the selection).
    VoidCallback tapOr(String cid, VoidCallback open) =>
        selecting ? () => selector.toggle(cid) : open;
    // DM partners (me for the self chat) and groups' last senders.
    final people = {
      for (final c in conversations)
        if (c.isGroup) c.lastSenderId else c.otherMember(me),
    }..remove('');
    // Names never block the list: "…" while loading, "Unknown" on error.
    final profiles = ref.watch(userProfilesProvider(profilesKey(people)));
    final names = profiles.value ?? const <String, AppUser>{};
    return ListView.separated(
      // Room at the bottom so the "+" button never covers the last row.
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: conversations.length,
      separatorBuilder: (_, _) => const ChatDivider(),
      itemBuilder: (context, i) {
        final c = conversations[i];
        final time = c.lastMessageAt == null
            ? 'now'
            : relativeChatTime(c.lastMessageAt!, now: now);
        final preview = chatPreview(c, me: me, names: names);
        if (c.isGroup) {
          return ConversationTile(
            key: ValueKey(c.id),
            leading: const GroupAvatar(size: chatAvatarSize),
            name: c.name,
            preview: preview,
            time: time,
            unread: c.unreadFor(me),
            selected: selection.contains(c.id),
            selecting: selecting,
            onLongPress: () => selector.toggle(c.id),
            onTap: tapOr(
              c.id,
              () => context.push(groupPath(c.id, adminView: adminView)),
            ),
          );
        }
        final other = c.otherMember(me);
        final name =
            names[other]?.name ?? (profiles.hasError ? 'Unknown' : '…');
        // "Message yourself": named "You" (my initials on the avatar),
        // never an unread badge; it opens dm_<me>_<me>.
        final self = c.isSelf;
        return ConversationTile(
          key: ValueKey(c.id),
          leading: UserAvatar.maybeUser(
            names[other],
            uid: other,
            name: name,
            size: chatAvatarSize,
          ),
          name: self ? 'You' : name,
          preview: preview,
          time: time,
          unread: self ? 0 : c.unreadFor(me),
          selected: selection.contains(c.id),
          selecting: selecting,
          onLongPress: () => selector.toggle(c.id),
          onTap: tapOr(
            c.id,
            () => context.push(conversationPath(other, adminView: adminView)),
          ),
        );
      },
    );
  }
}
