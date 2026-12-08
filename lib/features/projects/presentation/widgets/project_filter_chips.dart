import 'package:flutter/material.dart';

import '../../../../core/widgets/home_filter_chip.dart';
import '../../application/project_filters.dart';

/// Horizontally scrolling "All (2)" / "Active (2)" / "Overdue (0)" /
/// "Archived (1)" chips with live counts (all from [ProjectSplit.counts]);
/// Overdue is drawn in red.
class ProjectFilterChips extends StatelessWidget {
  const ProjectFilterChips({
    super.key,
    required this.selected,
    required this.counts,
    required this.onSelected,
  });

  final ProjectFilter selected;
  final Map<ProjectFilter, int> counts;
  final ValueChanged<ProjectFilter> onSelected;

  static const _labels = {
    ProjectFilter.all: 'All',
    ProjectFilter.active: 'Active',
    ProjectFilter.overdue: 'Overdue',
    ProjectFilter.archived: 'Archived',
  };

  @override
  Widget build(BuildContext context) {
    // 12 px above / below so the chip shadows aren't cut; no clip at the
    // sides either (Home's list doesn't clip), so the first / last chip's
    // shadow shows over the page gutter.
    return SingleChildScrollView(
      key: const ValueKey('project-filter-chips'),
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          for (final filter in ProjectFilter.values) ...[
            HomeFilterChip(
              label: _labels[filter]!,
              count: counts[filter] ?? 0,
              selected: filter == selected,
              danger: filter == ProjectFilter.overdue,
              onTap: () => onSelected(filter),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}
