import 'package:flutter/material.dart';

class PillSegment<T> {
  const PillSegment({required this.value, required this.label, this.icon});

  final T value;
  final String label;

  /// Shown on the selected side only.
  final IconData? icon;
}

/// Rounded two-or-more-way toggle (CLAUDE.md decision 10): the selected
/// side is a filled primary pill (plus its icon), the others plain text,
/// on a background-colored, outlined track.
class PillToggle<T> extends StatelessWidget {
  const PillToggle({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.selectedColor,
    this.selectedForeground,
    this.trackBorder,
    this.trackColor,
    this.unselectedForeground,
    this.trackBorderWidth = 1,
    this.shadows,
  });

  /// Optional shadow on the track (Home's All / My Projects toggle uses
  /// [AppShadows.soft]); none by default.
  final List<BoxShadow>? shadows;

  final List<PillSegment<T>> segments;
  final T value;
  final ValueChanged<T> onChanged;

  /// Optional overrides for the selected pill's fill and text, the track
  /// border and fill, and the unselected text (defaults: primary,
  /// onPrimary, outline, surfaceContainer, onSurfaceVariant).
  final Color? selectedColor;
  final Color? selectedForeground;
  final Color? trackBorder;
  final Color? trackColor;
  final Color? unselectedForeground;
  final double trackBorderWidth;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackColor ?? colors.surfaceContainer,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: trackBorder ?? colors.outline,
          width: trackBorderWidth,
        ),
        boxShadow: shadows,
      ),
      child: Row(
        children: [
          for (final segment in segments)
            Expanded(
              child: _Segment(
                segment: segment,
                selected: segment.value == value,
                selectedColor: selectedColor ?? colors.primary,
                selectedForeground: selectedForeground ?? colors.onPrimary,
                unselectedForeground:
                    unselectedForeground ?? colors.onSurfaceVariant,
                onTap: () => onChanged(segment.value),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment<T> extends StatelessWidget {
  const _Segment({
    required this.segment,
    required this.selected,
    required this.selectedColor,
    required this.selectedForeground,
    required this.unselectedForeground,
    required this.onTap,
  });

  final PillSegment<T> segment;
  final bool selected;
  final Color selectedColor;
  final Color selectedForeground;
  final Color unselectedForeground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = selected ? selectedForeground : unselectedForeground;
    final radius = BorderRadius.circular(999);
    final icon = segment.icon;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? selectedColor : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected && icon != null) ...[
                    Icon(icon, size: 18, color: foreground),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      segment.label,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: foreground,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
