import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/responsive.dart';
import '../../../core/widgets/state_views.dart';

import '../application/projects_providers.dart';
import '../data/project.dart';
import 'widgets/project_list.dart';

/// Completed projects (Home's Completed box "View"), read-only, on both
/// dashboards: only projects marked completed by an Admin and not archived
/// ([ProjectSplit.completed], the same list Home's Completed box counts).
/// Archived projects are only under Home's Archived chip; active projects
/// whose tasks are all done stay on Home. The same project cards with only
/// "View details" (→ project detail), plus "Reopen project" for their
/// Admins.
class CompletedProjectsScreen extends ConsumerWidget {
  const CompletedProjectsScreen({super.key, required this.adminView});

  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(myProjectsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Completed projects')),
      body: projects.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ErrorState(
          message: "We couldn't load your projects.",
          onRetry: () => ref.invalidate(myProjectsProvider),
        ),
        data: (_) => _Record(
          projects: ref.watch(projectSplitProvider).completed,
          adminView: adminView,
        ),
      ),
    );
  }
}

class _Record extends ConsumerWidget {
  const _Record({required this.projects, required this.adminView});

  /// Completed, not archived; most recently completed first.
  final List<Project> projects;
  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (projects.isEmpty) {
      return const EmptyState(
        icon: Icons.emoji_events_outlined,
        title: 'No completed projects yet',
        message: 'Projects marked as completed show up here.',
      );
    }
    final uid = ref.watch(currentUidProvider) ?? '';
    final today = ref.watch(todayProvider);
    final profiles =
        ref
            .watch(
              userProfilesProvider(
                profilesKey(projects.expand((p) => p.memberIds)),
              ),
            )
            .value ??
        const {};
    Widget section(String title, String key, List<Project> list) => Column(
      key: ValueKey(key),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            '$title (${list.length})',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        for (final p in list) ...[
          ProjectListItem(
            project: p,
            adminView: adminView,
            uid: uid,
            today: today,
            profiles: profiles,
            readOnly: true,
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
    final gutter = layoutSizeOf(context).gutter;
    return CenteredContent(
      child: ListView(
        padding: EdgeInsets.fromLTRB(gutter, gutter, gutter, 32),
        children: [section('Completed', 'completed-marked', projects)],
      ),
    );
  }
}
