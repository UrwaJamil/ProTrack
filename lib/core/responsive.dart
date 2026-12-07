import 'package:flutter/material.dart';

/// The app's width breakpoints, defined once (logical px of the window).
///
/// - **compact** (≤ 360): narrow phones; smaller stickers, buttons stack
///   sooner.
/// - **medium** (361–699): regular phones; bottom navigation, 16 px
///   gutters.
/// - **wide** (700–999): tablets / Chrome; side rail, 24 px gutters, page
///   content centered at [ContentWidth.single].
/// - **expanded** (≥ 1000): a 2-column project grid, content up to
///   [ContentWidth.grid].
class Breakpoints {
  Breakpoints._();

  /// At or below this width the layout is [LayoutSize.compact].
  static const double compact = 360;

  /// At or above this width the app shows sidebar navigation; below it,
  /// a bottom navigation bar.
  static const double wide = 700;

  /// At or above this width Home shows the project cards in 2 columns.
  static const double expanded = 1000;
}

enum LayoutSize {
  compact,
  medium,
  wide,
  expanded;

  static LayoutSize of(double width) => width <= Breakpoints.compact
      ? compact
      : width < Breakpoints.wide
      ? medium
      : width < Breakpoints.expanded
      ? wide
      : expanded;

  bool get isCompact => this == compact;

  /// Wide or expanded: side rail, 24 px gutters.
  bool get isWide => index >= wide.index;

  bool get isExpanded => this == expanded;

  /// Page side padding: 16 px on phones, 24 px on wide screens.
  double get gutter => isWide ? 24 : 16;
}

/// Max widths for centered page content.
class ContentWidth {
  ContentWidth._();

  /// A single column of cards / settings (Home below [Breakpoints.expanded],
  /// Completed projects, Chat, Profile).
  static const double single = 720;

  /// Home's 2-column project grid.
  static const double grid = 1120;
}

/// The [LayoutSize] of the current window.
LayoutSize layoutSizeOf(BuildContext context) =>
    LayoutSize.of(MediaQuery.sizeOf(context).width);

bool isWideScreen(BuildContext context) => layoutSizeOf(context).isWide;

/// Centers [child] at most [maxWidth] wide (top-aligned).
class CenteredContent extends StatelessWidget {
  const CenteredContent({
    super.key,
    required this.child,
    this.maxWidth = ContentWidth.single,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}
