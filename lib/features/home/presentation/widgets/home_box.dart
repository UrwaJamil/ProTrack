import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/responsive.dart';
import '../../../../core/widgets/sticker_image.dart';

/// A Home box (20 px radius, 16 px padding): a sticker on the left, a bold
/// title with a small line under it, an optional [trailing] action, and an
/// optional [bottom] row (the Leave banner's buttons).
///
/// The [trailing] action sits on the right while the title still fits in
/// at most two lines next to it ([trailingWidth] is its natural width,
/// from [homeButtonWidth]); otherwise it moves under the text, full width,
/// so the title is never squeezed to nothing (narrow phones, large text).
///
/// All colors come from [colors] (one of `HomeColors.leave` / `.create` /
/// `.completed`): pastel with navy text and buttons in light mode; a dark
/// tint with an accent border, near-white title, accent-tinted subtitle
/// and accent buttons in dark mode. The content sits in a [Theme] /
/// [DefaultTextStyle] / [IconTheme] scope with the box colors, so nothing
/// inside inherits a page color that would vanish on the box.
class HomeBox extends StatelessWidget {
  const HomeBox({
    super.key,
    required this.colors,
    required this.sticker,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.trailingWidth = 0,
    this.keepTrailingInline = false,
    this.bottom,
  });

  final HomeBoxColors colors;
  final StickerImage sticker;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final double trailingWidth;

  /// Keep [trailing] beside the text at every width (a short button); the
  /// title wraps to two lines, scaling down slightly only if a single word
  /// still can't fit.
  final bool keepTrailingInline;
  final Widget? bottom;

  /// The title needs at least this much room beside the button.
  static const _minTextWidth = 96.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final border = colors.border;
    final titleStyle = theme.textTheme.titleMedium?.copyWith(
      color: colors.title,
      fontWeight: FontWeight.w800,
    );
    final stickerBox = _StickerBox(sticker: sticker);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(20),
        // Inside stroke and shadow on the outermost box (nothing above it
        // clips), following the same 20 px radius: never clipped or
        // covered.
        border: border == null
            ? null
            : Border.all(color: border, width: colors.borderWidth),
        boxShadow: colors.shadows,
      ),
      child: _BoxColors(
        colors: colors,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final action = trailing;
            final inline =
                action == null ||
                keepTrailingInline ||
                _fitsBeside(
                  context,
                  titleStyle,
                  constraints.maxWidth -
                      stickerBox.size(context) -
                      12 -
                      8 -
                      trailingWidth,
                );
            final text = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (keepTrailingInline)
                  _WrappingTitle(title: title, style: titleStyle)
                else
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: titleStyle,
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
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    stickerBox,
                    const SizedBox(width: 12),
                    Expanded(child: text),
                    if (action != null && inline) ...[
                      const SizedBox(width: 8),
                      action,
                    ],
                  ],
                ),
                if (action != null && !inline) ...[
                  const SizedBox(height: 12),
                  KeyedSubtree(
                    key: const ValueKey('home-box-action-below'),
                    child: action,
                  ),
                ],
                if (bottom != null) ...[const SizedBox(height: 14), bottom!],
              ],
            );
          },
        ),
      ),
    );
  }

  /// Whether [title] fits in at most two lines in [width] (and its longest
  /// word on one line).
  bool _fitsBeside(BuildContext context, TextStyle? style, double width) {
    if (width < _minTextWidth) return false;
    final scaler = MediaQuery.textScalerOf(context);
    double measure(String s) => (TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: 1,
    )..layout()).width;
    final longestWord = title
        .split(' ')
        .map(measure)
        .fold<double>(0, (a, b) => a > b ? a : b);
    return longestWord <= width && measure(title) <= width * 1.8;
  }
}

/// A title that wraps to at most two lines; if its longest word alone is
/// wider than the room (tiny screens, large text), the whole title scales
/// down just enough instead of breaking or cutting that word.
class _WrappingTitle extends StatelessWidget {
  const _WrappingTitle({required this.title, required this.style});

  final String title;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final longest = title
            .split(' ')
            .map(
              (w) => (TextPainter(
                text: TextSpan(text: w, style: style),
                textDirection: Directionality.of(context),
                textScaler: scaler,
                maxLines: 1,
              )..layout()).width,
            )
            .fold<double>(0, (a, b) => a > b ? a : b);
        final factor = longest <= constraints.maxWidth || longest == 0
            ? 1.0
            : constraints.maxWidth / longest;
        return Text(
          title,
          key: const ValueKey('home-box-title'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: style,
          textScaler: factor == 1.0 ? scaler : _ScaledBy(scaler, factor * 0.98),
        );
      },
    );
  }
}

/// [base] followed by a fixed shrink factor.
class _ScaledBy extends TextScaler {
  const _ScaledBy(this.base, this.factor);

  final TextScaler base;
  final double factor;

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => base.textScaleFactor * factor;

  @override
  bool operator ==(Object other) =>
      other is _ScaledBy && other.base == base && other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);
}

/// The sticker: straight on the box in light mode; in dark mode on a white
/// rounded square (64 px, 56 px on compact phones).
class _StickerBox extends StatelessWidget {
  const _StickerBox({required this.sticker});

  final StickerImage sticker;

  double size(BuildContext context) {
    if (Theme.of(context).homeColors.stickerChip == null) return sticker.size;
    return layoutSizeOf(context).isCompact ? 56 : 64;
  }

  @override
  Widget build(BuildContext context) {
    final chip = Theme.of(context).homeColors.stickerChip;
    if (chip == null) return sticker;
    final s = size(context);
    return Container(
      key: const ValueKey('home-sticker-chip'),
      width: s,
      height: s,
      padding: EdgeInsets.all(s * 0.1),
      decoration: BoxDecoration(
        color: chip,
        borderRadius: BorderRadius.circular(16),
      ),
      child: FittedBox(child: sticker),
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

/// Default horizontal padding of a box button.
const homeButtonPadding = EdgeInsets.symmetric(horizontal: 12, vertical: 8);

/// A compact box action (min height 44, 12 px radius) whose label may wrap
/// to two lines on narrow screens or large text.
ButtonStyle homeButtonStyle({EdgeInsets? padding}) => ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
  padding: WidgetStatePropertyAll(padding ?? homeButtonPadding),
  shape: const WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
  ),
);

/// The natural one-line width of a box button with [label] (and its
/// icons) at the current text scale, for the "does it fit?" decisions.
double homeButtonWidth(
  BuildContext context, {
  required String label,
  bool icon = false,
  bool trailingIcon = false,
  EdgeInsets padding = homeButtonPadding,
}) {
  final theme = Theme.of(context);
  final style =
      theme.filledButtonTheme.style?.textStyle?.resolve(const {}) ??
      theme.textTheme.labelLarge;
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  return (painter.width +
          padding.horizontal +
          (icon ? 18 + 6 : 0) +
          (trailingIcon ? 2 + 18 : 0))
      .ceilToDouble();
}

/// A box's filled action (Apply leave, + Create, View) in that
/// box's `button` / `onButton` colors, ripple and focus included.
ButtonStyle homeFilledStyle(HomeBoxColors box, {EdgeInsets? padding}) =>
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

/// Icon + label that wraps to two lines (centered) instead of overflowing,
/// or, with [singleLine], stays on one line and scales down slightly to
/// fit (the Leave box's side-by-side buttons).
class HomeButtonLabel extends StatelessWidget {
  const HomeButtonLabel({
    super.key,
    required this.label,
    this.icon,
    this.trailingIcon,
    this.singleLine = false,
  });

  final String label;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool singleLine;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 6)],
        Flexible(
          child: singleLine
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, maxLines: 1, softWrap: false),
                )
              : Text(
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
