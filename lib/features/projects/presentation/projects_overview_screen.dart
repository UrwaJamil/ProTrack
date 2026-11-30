import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/state_views.dart';
import '../../home/presentation/widgets/home_boxes.dart';
import '../application/projects_providers.dart';
import 'widgets/project_card_skeleton.dart';
import 'widgets/project_list.dart';
import 'widgets/projects_header.dart';

/// Home, the first tab on both dashboards (`/leader/projects`,
/// `/member/projects`), top to bottom: the Leave banner, (Admin) the
/// Create box, the Projects section (heading + "N active", the Admin's
/// All / My Projects toggle, the filter chips, the cards — FR-2.4) and the
/// Completed projects box. One scroll view; the Create box replaces the
/// old New Project button.
class ProjectsOverviewScreen extends ConsumerWidget {
  const ProjectsOverviewScreen({super.key, required this.adminView});

  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(myProjectsProvider);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          key: const ValueKey('home-scroll'),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            LeaveBanner(adminView: adminView),
            const SizedBox(height: 14),
            if (adminView) ...[
              const CreateProjectBox(),
              const SizedBox(height: 22),
            ] else
              const SizedBox(height: 8),
            projects.when(
              loading: () => _Loading(adminView: adminView),
              error: (error, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ProjectsHeader(adminView: adminView),
                  ErrorState(
                    message: "We couldn't load your projects.",
                    onRetry: () => ref.invalidate(myProjectsProvider),
                  ),
                ],
              ),
              data: (projects) =>
                  ProjectList(projects: projects, adminView: adminView),
            ),
            const SizedBox(height: 10),
            CompletedProjectsBox(adminView: adminView),
          ],
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading({required this.adminView});

  final bool adminView;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProjectsHeader(adminView: adminView),
        const SizedBox(height: 16),
        for (var i = 0; i < 3; i++) ...[
          const ProjectCardSkeleton(),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
