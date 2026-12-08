import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/responsive.dart';
import '../../../core/widgets/state_views.dart';
import '../../home/presentation/widgets/home_boxes.dart';
import '../../meetings/presentation/widgets/live_meeting_card.dart';
import '../application/projects_providers.dart';
import 'widgets/project_card_skeleton.dart';
import 'widgets/project_list.dart';
import 'widgets/projects_header.dart';

/// Home, the first tab on both dashboards (`/leader/projects`,
/// `/member/projects`), top to bottom: the Live meeting card (only while
/// a meeting of mine is live or starts within 10 minutes), the Leave
/// banner, (Admin) the Create box, the Projects section (heading +
/// "N active", the All / My Projects toggle, the filter chips, the cards,
/// FR-2.4) and the Completed projects box. One scroll view; the Create box
/// replaces the old New Project button. Members get no Create box.
class ProjectsOverviewScreen extends ConsumerWidget {
  const ProjectsOverviewScreen({super.key, required this.adminView});

  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(myProjectsProvider);
    // Phones: 16 px gutters; wide: 24 px, centered at 720 px; expanded
    // (≥ 1000 px): a 2-column project grid up to 1120 px.
    final size = layoutSizeOf(context);
    final gutter = size.gutter;
    return CenteredContent(
      maxWidth: size.isExpanded ? ContentWidth.grid : ContentWidth.single,
      child: ListView(
        key: const ValueKey('home-scroll'),
        // No clip: the Home boxes' soft shadows (up to ~28 px) are wider
        // than the 16 px phone gutter and would be cut at the list edges.
        // The app bar and bottom nav paint above anything scrolled past.
        clipBehavior: Clip.none,
        padding: EdgeInsets.fromLTRB(gutter, gutter, gutter, 32),
        children: [
          LiveMeetingCard(adminView: adminView),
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
