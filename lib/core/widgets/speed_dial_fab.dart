import 'package:flutter/material.dart';

/// One option of a [SpeedDialFab].
class SpeedDialAction {
  const SpeedDialAction({
    required this.label,
    required this.icon,
    required this.onSelected,
    this.key,
  });

  final String label;
  final IconData icon;

  /// Runs after the menu has closed.
  final VoidCallback onSelected;

  /// For tests (the option's button).
  final Key? key;
}

/// An extended floating action button ("+ New") that opens a small
/// speed-dial: the "+" turns into an "x" and the [actions] appear stacked
/// above it (first on top) as rounded pills in the FAB's colors, over a
/// light scrim. Tapping the scrim, the "x" or the system back button
/// closes it; picking an option closes it, then runs that option.
///
/// The open menu is a modal popup route, so screen readers and the
/// keyboard stay inside it, and back closes it.
class SpeedDialFab extends StatefulWidget {
  const SpeedDialFab({
    super.key,
    required this.label,
    required this.actions,
    this.icon = Icons.add,
    this.tooltip,
    this.closeTooltip = 'Close',
    this.heroTag,
  });

  final String label;
  final List<SpeedDialAction> actions;
  final IconData icon;

  /// The closed button's tooltip / screen-reader label.
  final String? tooltip;
  final String closeTooltip;
  final Object? heroTag;

  /// How long opening and closing take.
  static const duration = Duration(milliseconds: 180);

  @override
  State<SpeedDialFab> createState() => _SpeedDialFabState();
}

class _SpeedDialFabState extends State<SpeedDialFab> {
  final _anchorKey = GlobalKey();

  Future<void> _open() async {
    final box = _anchorKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    final overlay = navigator.overlay?.context.findRenderObject() as RenderBox?;
    final anchor = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    final scrim = Theme.of(context).colorScheme.scrim.withValues(alpha: 0.32);
    final chosen = await showGeneralDialog<int>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: widget.closeTooltip,
      barrierColor: scrim,
      transitionDuration: SpeedDialFab.duration,
      // The menu animates its own parts; the "x" stays put over the FAB.
      transitionBuilder: (context, animation, secondary, child) => child,
      pageBuilder: (context, animation, _) => _SpeedDialMenu(
        anchor: anchor,
        animation: animation,
        label: widget.label,
        icon: widget.icon,
        closeTooltip: widget.closeTooltip,
        actions: widget.actions,
      ),
    );
    if (chosen != null && mounted) widget.actions[chosen].onSelected();
  }

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      key: _anchorKey,
      heroTag: widget.heroTag,
      tooltip: widget.tooltip ?? widget.label,
      onPressed: _open,
      icon: Icon(widget.icon),
      label: Text(widget.label),
    );
  }
}

class _SpeedDialMenu extends StatelessWidget {
  const _SpeedDialMenu({
    required this.anchor,
    required this.animation,
    required this.label,
    required this.icon,
    required this.closeTooltip,
    required this.actions,
  });

  /// Where the closed FAB is, in screen coordinates.
  final Rect anchor;
  final Animation<double> animation;
  final String label;
  final IconData icon;
  final String closeTooltip;
  final List<SpeedDialAction> actions;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return Stack(
      children: [
        Positioned(
          left: 16,
          right: size.width - anchor.right,
          bottom: size.height - anchor.bottom,
          child: Align(
            alignment: Alignment.bottomRight,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, a) in actions.indexed)
                  FadeTransition(
                    opacity: curved,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, 0.4),
                        end: Offset.zero,
                      ).animate(curved),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _OptionPill(
                          key: a.key,
                          label: a.label,
                          icon: a.icon,
                          onPressed: () => Navigator.of(context).pop(i),
                        ),
                      ),
                    ),
                  ),
                FloatingActionButton.extended(
                  key: const ValueKey('speed-dial-close'),
                  heroTag: null,
                  tooltip: closeTooltip,
                  onPressed: () => Navigator.of(context).pop(),
                  // "+" turned by 45° is the "x".
                  icon: RotationTransition(
                    turns: Tween(begin: 0.0, end: 0.125).animate(curved),
                    child: Icon(icon),
                  ),
                  label: Text(label),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A rounded option in the FAB's colors whose label ellipsizes instead of
/// overflowing (narrow phones, large text).
class _OptionPill extends StatelessWidget {
  const _OptionPill({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fab = theme.floatingActionButtonTheme;
    final bg = fab.backgroundColor ?? theme.colorScheme.primaryContainer;
    final fg = fab.foregroundColor ?? theme.colorScheme.onPrimaryContainer;
    final style = (fab.extendedTextStyle ?? theme.textTheme.labelLarge)
        ?.copyWith(color: fg);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Material(
          color: bg,
          elevation: 4,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: fg, size: 22),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
