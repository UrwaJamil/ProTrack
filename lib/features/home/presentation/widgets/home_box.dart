import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/widgets/sticker_image.dart';

/// A Home box (20 px radius, 16 px padding): a sticker on the left, a bold
/// title with a small line under it, an optional [trailing] action on the
/// right, and an optional [bottom] row (the Leave banner's buttons).
///
/// All colors come from [colors] (one of `HomeColors.leave` / `.create` /
/// `.completed`): pastel with navy text and buttons in light mode; a dark
/// tint with a 1 px accent border, near-white title, accent-tinted
/// subtitle and accent buttons in dark mode. The content sits in a
/// [Theme] / [DefaultTextStyle] / [IconTheme] scope with the box colors,
/// so nothing inside inherits a page color that would vanish on the box.
class HomeBox extends StatelessWidget {
  const HomeBox({
    super.key,
    required this.colors,
    required this.sticker,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.bottom,
  });

  final HomeBoxColors colors;
  final StickerImage sticker;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chip = theme.homeColors.stickerChip;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(20),
        border: colors.border == null ? null : Border.all(color: colors.border!),
      ),
      child: _BoxColors(
        colors: colors,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (chip == null)
                  sticker
                else
                  // Dark mode: the sticker on a white rounded square.
                  Container(
                    key: const ValueKey('home-sticker-chip'),
                    width: 64,
                    height: 64,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: chip,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: FittedBox(child: sticker),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.title,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.subtitle,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  // Capped, so a long label (or large text) wraps to two
                  // lines instead of squeezing the title out.
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 118),
                    child: trailing!,
                  ),
                ],
              ],
            ),
            if (bottom != null) ...[const SizedBox(height: 14), bottom!],
          ],
        ),
      ),
    );
  }
}

/// Re-themes a box's content with its own colors: text, icons, the
/// color-scheme slots a stray widget could read, and ripple / focus.
class _BoxColors extends StatelessWidget {
  const _BoxColors({required this.colors, required this.child});

  final HomeBoxColors colors;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primary: colors.button,
          onPrimary: colors.onButton,
          surface: colors.background,
          onSurface: colors.title,
          onSurfaceVariant: colors.subtitle,
        ),
        iconTheme: IconThemeData(color: colors.title),
        splashColor: colors.title.withValues(alpha: 0.12),
        highlightColor: colors.title.withValues(alpha: 0.08),
        focusColor: colors.title.withValues(alpha: 0.12),
        hoverColor: colors.title.withValues(alpha: 0.06),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: colors.title),
        child: IconTheme.merge(
          data: IconThemeData(color: colors.title),
          child: child,
        ),
      ),
    );
  }
}

/// A compact box action (min height 44, 12 px radius) whose label may wrap
/// to two lines on narrow screens or large text.
ButtonStyle homeButtonStyle({EdgeInsetsGeometry? padding}) => ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
  padding: WidgetStatePropertyAll(
    padding ?? const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  ),
  shape: const WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
  ),
);

/// A box's filled action (Apply leave, + Create, View record) in that
/// box's `button` / `onButton` colors, ripple and focus included.
ButtonStyle homeFilledStyle(HomeBoxColors box, {EdgeInsetsGeometry? padding}) =>
    homeButtonStyle(padding: padding).merge(
      FilledButton.styleFrom(
        backgroundColor: box.button,
        foregroundColor: box.onButton,
        iconColor: box.onButton,
        overlayColor: box.onButton,
      ),
    );

/// The Leave box's secondary action (Approve requests / My leaves): white
/// with a navy border in light mode, transparent with a 1.5 px yellow
/// border and cream text in dark mode (`HomeColors.secondary*`).
ButtonStyle homeSecondaryStyle(BuildContext context) {
  final home = Theme.of(context).homeColors;
  return homeButtonStyle().merge(
    OutlinedButton.styleFrom(
      backgroundColor: home.secondaryBackground,
      foregroundColor: home.secondaryForeground,
      iconColor: home.secondaryForeground,
      overlayColor: home.secondaryForeground,
      side: BorderSide(
        color: home.secondaryBorder,
        width: home.secondaryBorderWidth,
      ),
    ),
  );
}

/// Icon + label that wraps to two lines (centered) instead of overflowing.
class HomeButtonLabel extends StatelessWidget {
  const HomeButtonLabel({
    super.key,
    required this.label,
    this.icon,
    this.trailingIcon,
  });

  final String label;
  final IconData? icon;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 6)],
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ),
        if (trailingIcon != null) ...[
          const SizedBox(width: 2),
          Icon(trailingIcon, size: 18),
        ],
      ],
    );
  }
}
