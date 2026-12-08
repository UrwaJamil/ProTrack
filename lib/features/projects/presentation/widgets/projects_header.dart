import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/widgets/status_pill.dart';

/// Home's "Projects" heading row (both roles): "Projects" with a small
/// "N active" chip once the projects are loaded on the left, and the
/// "Admin View" label for Admins aligned to the far right.
class ProjectsHeader extends StatelessWidget {
  const ProjectsHeader({super.key, required this.adminView, this.active});

  final bool adminView;

  /// Non-archived, not-overdue projects; null while loading.
  final int? active;

  @override
  Widget build(BuildContext context) {
    final home = Theme.of(context).homeColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Projects',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              // IntrinsicWidth: LabelPill centers its label with a
              // Container, which would otherwise stretch to the Wrap's
              // full width.
              if (active != null)
                IntrinsicWidth(
                  child: LabelPill(
                    key: const ValueKey('projects-active-count'),
                    label: '$active active',
                    background: home.activeChipBackground,
                    foreground: home.activeChipText,
                    dot: home.activeChipDot,
                    border: home.activeChipBorder,
                  ),
                ),
            ],
          ),
        ),
        if (adminView) ...[
          const SizedBox(width: 10),
          const IntrinsicWidth(
            child: LabelPill(
              key: ValueKey('projects-admin-view'),
              label: 'Admin View',
            ),
          ),
        ],
      ],
    );
  }
}
