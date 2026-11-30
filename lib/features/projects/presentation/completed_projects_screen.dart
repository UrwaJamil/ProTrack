import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/state_views.dart';
import '../application/completed_projects.dart';
import '../application/projects_providers.dart';
import '../data/project.dart';
import 'widgets/project_list.dart';

/// Completed projects (Home's "View record"), read-only, on both
/// dashboards: "Finished" (not archived, every task done) and "Archived",
/// as the same project cards with only "View details" (→ project detail).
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
        data: (all) => _Record(projects: all, adminView: adminView),
      ),
    );
  }
}

class _Record extends ConsumerWidget {
  const _Record({required this.projects, required this.adminView});

  final List<Project> projects;
  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = completedProjects(
      projects,
      progressOf: (p) => ref.watch(projectProgressProvider(p.id)),
    );
    if (record.finished.isEmpty && record.archived.isEmpty) {
      return const EmptyState(
        icon: Icons.emoji_events_outlined,
        title: 'No completed projects yet',
        message:
            'Projects whose tasks are all done, and archived projects, '
            'show up here.',
      );
    }
    final uid = ref.watch(currentUidProvider) ?? '';
    final today = ref.watch(todayProvider);
    final shown = [...record.finished, ...record.archived];
    final profiles =
        ref
            .watch(
              userProfilesProvider(
                profilesKey(shown.expand((p) => p.memberIds)),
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
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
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
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            if (record.finished.isNotEmpty)
              section('Finished', 'completed-finished', record.finished),
            if (record.archived.isNotEmpty) ...[
              if (record.finished.isNotEmpty) const SizedBox(height: 8),
              section('Archived', 'completed-archived', record.archived),
            ],
          ],
        ),
      ),
    );
  }
}
