import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/data/app_user.dart';
import '../../projects/application/projects_providers.dart';
import '../application/chat_providers.dart';
import '../application/chat_time.dart';
import '../data/conversation.dart';
import 'chat_paths.dart';
import 'widgets/conversation_tile.dart';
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
class ChatsListBody extends ConsumerWidget {
  const ChatsListBody({super.key, required this.adminView});

  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversations = ref.watch(myConversationsProvider);
    final filter = ref.watch(chatFilterProvider);
    final me = ref.watch(currentUidProvider) ?? '';
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Header(),
            const _Filters(),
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
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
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

/// All / Unread / Groups, single-select (All by default).
class _Filters extends ConsumerWidget {
  const _Filters();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(chatFilterProvider);
    final controller = ref.read(chatFilterProvider.notifier);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: 8,
        children: [
          for (final f in ChatFilter.values)
            ChoiceChip(
              key: ValueKey('chat-filter-${f.name}'),
              label: Text(f.label),
              selected: selected == f,
              showCheckmark: false,
              onSelected: (_) => controller.select(f),
            ),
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
            onTap: () => context.push(groupPath(c.id, adminView: adminView)),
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
          onTap: () =>
              context.push(conversationPath(other, adminView: adminView)),
        );
      },
    );
  }
}
