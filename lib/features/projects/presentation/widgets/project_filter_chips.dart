import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final filter in ProjectFilter.values) ...[
            _Chip(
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

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.count,
    required this.selected,
    required this.danger,

    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final bool danger;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final home = theme.homeColors;
    // Dark mode: the design's chip tokens (light: primary / surface +
    // outline, Overdue in the error red).
    final selBg = home.chipSelected ?? colors.primary;
    final dangerColor = home.chipDanger ?? colors.error;
    final (bg, fg, border) = selected
        ? (selBg, home.onChipSelected ?? colors.onPrimary, selBg)
        : danger
        ? (
            home.chipBackground ?? colors.surface,
            dangerColor,
            home.chipDanger ?? colors.error.withValues(alpha: 0.45),
          )
        : (
            home.chipBackground ?? colors.surface,
            home.chipForeground ?? colors.onSurface,
            home.chipBorder ?? colors.outline,
          );
    final radius = BorderRadius.circular(999);

    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $count',
      excludeSemantics: true,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: border, width: home.borderWidth),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            // "All (2)" / "Archived (0)": the count in the label.
            child: Text(
              '$label ($count)',
              style: theme.textTheme.labelLarge?.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
