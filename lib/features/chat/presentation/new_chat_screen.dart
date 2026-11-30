import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/role_pill.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/data/app_user.dart';
import '../../projects/application/projects_providers.dart';
import '../application/new_chat_controller.dart';
import 'chat_paths.dart';

/// New chat: me first ("Name (You)", the self chat), then everyone else
/// (paged by name, more on scroll), or search by name / email (me first
/// when I match). Tapping a person opens the conversation with them
/// (nothing is written until the first message).
class NewChatScreen extends ConsumerWidget {
  const NewChatScreen({super.key, required this.adminView});

  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(newChatControllerProvider);
    final controller = ref.read(newChatControllerProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('New chat')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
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
                child: _People(
                  state: state,
                  me: ref.watch(currentUidProvider),
                  onLoadMore: controller.loadMore,
                  onRetry: controller.retry,
                  onOpen: (u) => context.pushReplacement(
                    conversationPath(u.uid, adminView: adminView),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _People extends StatelessWidget {
  const _People({
    required this.state,
    required this.me,
    required this.onLoadMore,
    required this.onRetry,
    required this.onOpen,
  });

  final NewChatState state;
  final String? me;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;
  final ValueChanged<AppUser> onOpen;

  @override
  Widget build(BuildContext context) {
    final people = state.rows;
    if (people.isEmpty) {
      if (state.loading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (state.error) {
        return ErrorState(
          message: "We couldn't load people.",
          onRetry: onRetry,
        );
      }
      return EmptyState(
        icon: Icons.person_search_outlined,
        title: 'No people found',
        message: state.searching ? 'Try another name or email.' : null,
      );
    }
    final footer = state.loading || state.error || state.hasMore;
    // The list builds its footer only once it scrolls near the end (or
    // the first page doesn't fill the screen); that loads the next page.
    return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        itemCount: people.length + (footer ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          if (i == people.length) {
            return _Footer(
              state: state,
              onRetry: onRetry,
              onLoadMore: onLoadMore,
            );
          }
          final u = people[i];
          return Card(
            key: ValueKey('person-${u.uid}'),
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              onTap: () => onOpen(u),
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
          );
        },
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.state,
    required this.onRetry,
    required this.onLoadMore,
  });

  final NewChatState state;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    if (state.hasMore && !state.loading && !state.error) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onLoadMore());
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: state.error
            ? TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text("Couldn't load more. Retry"),
              )
            : const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
      ),
    );
  }
}
