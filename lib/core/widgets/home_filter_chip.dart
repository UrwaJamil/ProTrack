import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// The Home filter chip (decision 10): a 40 px pill, navy fill when
/// selected (dark: the design tokens), else surface with a 1 px edge and
/// the soft shadow; [danger] draws it in the error red (Overdue). With a
/// [count] the label reads "All (2)". Used by Home's project chips and
/// Search.
class HomeFilterChip extends StatelessWidget {
  const HomeFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.danger = false,
  });

  final String label;
  final int? count;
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
      label: count == null ? label : '$label, $count',
      excludeSemantics: true,
      // Unselected chips: the soft shadow on the outermost box, same pill
      // shape. The selected chip keeps its own fill (no shadow).
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: selected ? null : theme.appShadows.soft,
        ),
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
                count == null ? label : '$label ($count)',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
