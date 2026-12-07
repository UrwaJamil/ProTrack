import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../data/project.dart';

enum ProjectBadgeKind {
  active,
  overdue,
  completed,
  archived;

  /// The badge for [project]: its status, or Overdue for a late active one.
  static ProjectBadgeKind of(Project project, {required bool overdue}) =>
      switch (project.status) {
        ProjectStatus.archived => archived,
        ProjectStatus.completed => completed,
        ProjectStatus.active => overdue ? ProjectBadgeKind.overdue : active,
      };
}

/// "● Active", "⚠ Overdue" ([OverdueBadge]), "Completed" or "Archived".
class ProjectStatusBadge extends StatelessWidget {
  const ProjectStatusBadge({super.key, required this.kind});

  final ProjectBadgeKind kind;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final appColors = theme.appColors;
    final home = theme.homeColors;
    final style = theme.textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );
    // Dark mode: the design's mint-on-green pill (null in light).
    final activeFg = home.activePillForeground;

    return switch (kind) {
      ProjectBadgeKind.active => StatusPill(
        background:
            home.activePillBackground ??
            appColors.success.withValues(alpha: 0.12),
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: activeFg ?? appColors.success,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'Active',
            style: style?.copyWith(color: activeFg ?? colors.onSurface),
          ),
        ],
      ),
      ProjectBadgeKind.overdue => const OverdueBadge(),
      ProjectBadgeKind.completed => StatusPill(
        background: appColors.statusCompletedBackground,
        children: [
          Icon(Icons.task_alt, size: 14, color: appColors.statusCompletedText),
          const SizedBox(width: 5),
          Text(
            'Completed',
            style: style?.copyWith(color: appColors.statusCompletedText),
          ),
        ],
      ),
      ProjectBadgeKind.archived => StatusPill(
        background: appColors.statusToDoBackground,
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: 14,
            color: appColors.statusToDoText,
          ),
          const SizedBox(width: 5),
          Text(
            'Archived',
            style: style?.copyWith(color: appColors.statusToDoText),
          ),
        ],
      ),
    };
  }
}
