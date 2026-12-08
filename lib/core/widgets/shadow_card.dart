import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// A [Card] look-alike that is visibly lifted (CLAUDE.md decision 10): the
/// theme's card shadow ([AppShadows.card]) painted on the OUTERMOST box,
/// following the card's shape, so no clip can hide it. Only the inner
/// content is clipped ([clipBehavior]); the border is painted on top of
/// the content. In light mode the default edge is the subtle 1 px
/// [AppShadows.cardOutline]; dark keeps the theme's hairline.
///
/// Use it for content cards (projects, meetings, tasks, summaries, team,
/// notifications) — never for the flat chat / Settings rows.
class ShadowCard extends StatelessWidget {
  const ShadowCard({
    super.key,
    required this.child,
    this.margin = EdgeInsets.zero,
    this.color,
    this.shape,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final EdgeInsetsGeometry margin;

  /// Defaults to the card theme's color (the surface).
  final Color? color;

  /// A custom shape (e.g. a colored border) is used as given; otherwise
  /// the card theme's radius with the edge described above.
  final ShapeBorder? shape;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shadows = theme.appShadows;
    final cardTheme = theme.cardTheme;
    final base = cardTheme.shape is RoundedRectangleBorder
        ? cardTheme.shape! as RoundedRectangleBorder
        : const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          );
    final outline = shadows.cardOutline;
    final resolved =
        shape ??
        (outline == null
            ? base
            : base.copyWith(side: BorderSide(color: outline)));
    final fill = color ?? cardTheme.color ?? theme.colorScheme.surface;

    return Padding(
      padding: margin,
      child: Container(
        decoration: ShapeDecoration(
          color: fill,
          shape: _withoutSide(resolved),
          shadows: shadows.card,
        ),
        // The edge on top of the content, never covered by it.
        foregroundDecoration: ShapeDecoration(shape: resolved),
        child: Material(
          type: MaterialType.transparency,
          shape: _withoutSide(resolved),
          clipBehavior: clipBehavior,
          child: child,
        ),
      ),
    );
  }

  static ShapeBorder _withoutSide(ShapeBorder s) => switch (s) {
    final OutlinedBorder o => o.copyWith(side: BorderSide.none),
    _ => s,
  };
}
