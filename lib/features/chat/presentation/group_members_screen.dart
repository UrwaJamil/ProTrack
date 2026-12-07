import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/role_pill.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/data/app_user.dart';
import '../../projects/application/projects_providers.dart';
import '../application/chat_providers.dart';
import '../data/user_directory_repository.dart';

/// A group's members, read-only (no add / remove in v1): me first as
/// "(You)", then by name, each with an Admin / Member pill.
class GroupMembersScreen extends ConsumerWidget {
  const GroupMembersScreen({super.key, required this.cid});

  final String cid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(conversationProvider(cid));
    return Scaffold(
      appBar: AppBar(title: Text(async.value?.name ?? 'Group members')),
      body: switch (async) {
        AsyncValue(hasValue: true, :final value) =>
          value == null
              ? const EmptyState(
                  icon: Icons.groups_outlined,
                  title: "This group isn't available",
                )
              : _Members(memberIds: value.memberIds),
        AsyncValue(hasError: true) => ErrorState(
          message: "We couldn't load this group.",
          onRetry: () => ref.invalidate(conversationProvider(cid)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Members extends ConsumerWidget {
  const _Members({required this.memberIds});

  final List<String> memberIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUidProvider);
    final key = profilesKey(memberIds);
    final profiles = ref.watch(userProfilesProvider(key));
    return switch (profiles) {
      AsyncValue(:final value?) => _list(context, me, value),
      AsyncValue(hasError: true) => ErrorState(
        message: "We couldn't load the members.",
        onRetry: () => ref.invalidate(userProfilesProvider(key)),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }

  Widget _list(BuildContext context, String? me, Map<String, AppUser> byId) {
    final people = mergePeople(byId.values);
    final ordered = [
      ...people.where((u) => u.uid == me),
      ...people.where((u) => u.uid != me),
    ];
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                '${memberIds.length} members',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            for (final u in ordered)
              ListTile(
                key: ValueKey('member-${u.uid}'),
                leading: UserAvatar.user(u, size: 40),
                title: Text(
                  u.uid == me ? '${u.name} (You)' : u.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  u.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: RolePill(role: u.defaultRole),
              ),
          ],
        ),
      ),
    );
  }
}
