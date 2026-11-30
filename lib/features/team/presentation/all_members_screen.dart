import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/on_leave_badge.dart';
import '../../../core/widgets/role_pill.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/data/app_user.dart';
import '../../chat/application/new_chat_controller.dart';
import '../../leave/application/leave_providers.dart';
import 'team_paths.dart';

/// Every registered user but me, paged by name (the same directory as New
/// chat), with search by name / email. Its own instance, so its search
/// doesn't leak into New chat or Create group.
final allMembersControllerProvider =
    NotifierProvider.autoDispose<NewChatController, NewChatState>(
      () => NewChatController(includeSelf: false),
    );

/// Admin › Settings › Team members: everyone on ProTrack except me, by
/// name; each row shows the stored role (Admin / Member) and "On leave"
/// when they're on approved leave today. Tapping opens Member Profile.
class AllMembersScreen extends ConsumerWidget {
  const AllMembersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(allMembersControllerProvider);
    final controller = ref.read(allMembersControllerProvider.notifier);
    final onLeave = ref.watch(onLeaveTodayProvider);
    final people = state.rows;
    return Scaffold(
      appBar: AppBar(title: const Text('Team members')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  onChanged: controller.setQuery,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: 'Search by name or email',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              Expanded(
                child: people.isEmpty
                    ? state.loading
                          ? const Center(child: CircularProgressIndicator())
                          : state.error
                          ? ErrorState(
                              message: "We couldn't load people.",
                              onRetry: controller.retry,
                            )
                          : const EmptyState(
                              icon: Icons.person_search_outlined,
                              title: 'No people found',
                            )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: people.length + (state.hasMore ? 1 : 0),
                        itemBuilder: (context, i) {
                          if (i == people.length) {
                            // Built near the end: load the next page.
                            if (!state.loading && !state.error) {
                              WidgetsBinding.instance.addPostFrameCallback(
                                (_) => controller.loadMore(),
                              );
                            }
                            return const Padding(
                              padding: EdgeInsets.all(12),
                              child: Center(
                                child: SizedBox.square(
                                  dimension: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            );
                          }
                          final u = people[i];
                          return _MemberRow(
                            key: ValueKey('member-${u.uid}'),
                            user: u,
                            onLeave: onLeave.contains(u.uid),
                            onTap: () => context.push(memberProfilePath(u.uid)),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    super.key,
    required this.user,
    required this.onLeave,
    required this.onTap,
  });

  final AppUser user;
  final bool onLeave;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            UserAvatar.user(user, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      // The account's stored role (users/{uid}.defaultRole).
                      RolePill(role: user.defaultRole),
                      if (onLeave) const OnLeaveBadge(),
                    ],
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
