import 'package:flutter/material.dart';

/// Raw brand color tokens (light + dark). Nothing outside this file should
/// reference these constants directly — go through [AppTheme.lightTheme] /
/// [AppTheme.darkTheme] ([ColorScheme], plus [AppColors] for the roles
/// [ColorScheme] has no slot for) so every color stays swappable from one
/// place.
class AppPalette {
  AppPalette._();

  static const primaryLight = Color(0xFF27374D);
  static const primaryDark = Color(0xFF5A7A9E);
  static const accentLight = Color(0xFF4A6B8A);
  static const accentDark = Color(0xFF8FB4D9);

  /// The light page: a soft warm off-white (#F6F3EE) so white cards stand
  /// out without the page looking grey (#EFEBE4 was too grey).
  static const backgroundLight = Color(0xFFF6F3EE);

  /// Behind the logo mark in both modes (`AppColors.logoTile`).
  static const backgroundDark = Color(0xFF121826);

  /// The dark page background (dark scaffold / `surfaceContainer`).
  static const pageDark = Color(0xFF0E1826);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceDark = Color(0xFF131F30);
  static const borderLight = Color(0xFFE1E7EF);
  static const borderDark = Color(0xFF2A3447);
  static const textPrimaryLight = Color(0xFF1A2433);
  static const textPrimaryDark = Color(0xFFF2F5F8);

  /// Muted text: 4.9:1 on the #F6F3EE page (#64748B was too light on a
  /// warm page).
  static const textSecondaryLight = Color(0xFF5B6B7D);
  static const textSecondaryDark = Color(0xFF9FB0C2);
  static const successLight = Color(0xFF16A34A);
  static const successDark = Color(0xFF4ADE80);

  /// 5.3:1 on the #F6F3EE page.
  static const errorLight = Color(0xFFC42020);
  static const errorDark = Color(0xFFF87171);

  // Not part of the brand palette: the one amber needed for "Fair"
  // passwords and Blocked task badges.
  static const warningLight = Color(0xFFB45309);
  static const warningDark = Color(0xFFFBBF24);

  // Home screen accents (approved Stitch design): coral for count badges,
  // yellow / mint / sky behind the Leave, Create and Completed boxes, with
  // their light-mode pastel tints.
  static const coral = Color(0xFFFF7A6B);
  static const yellow = Color(0xFFFFC93C);
  static const mint = Color(0xFF4CD6A8);
  static const sky = Color(0xFF5BB8F0);
  static const yellowTint = Color(0xFFFFF3C4);
  static const mintTint = Color(0xFFD8F5EA);
  static const skyTint = Color(0xFFDCEFFC);

  /// Light box borders: a deeper shade of each box color.
  static const leaveBorderLight = Color(0xFFD9A81E);
  static const createBorderLight = Color(0xFF2FA37F);
  static const completedBorderLight = Color(0xFF3B8FC4);

  /// Elevation shadows ([AppShadows]). Card: light navy (#27374D) at 20 %
  /// (blur 24, y 10) + 12 % (blur 6, y 2); dark black at 55 % (blur 24,
  /// y 10) + 35 % (blur 6, y 2). Soft (toggle, chips): light navy at 15 %
  /// (blur 12, y 4) + 8 % (blur 3, y 1); dark black at 45 % (blur 14,
  /// y 5). The three dark Home boxes add a faint glow of their accent at
  /// 12 %.
  static const cardShadowLight = Color(0x3327374D);
  static const cardShadowTightLight = Color(0x1F27374D);
  static const cardShadowDark = Color(0x8C000000);
  static const cardShadowTightDark = Color(0x59000000);
  static const softShadowLight = Color(0x2627374D);
  static const softShadowTightLight = Color(0x1427374D);
  static const softShadowDark = Color(0x73000000);

  /// Light only: the 1 px edge of white cards, the All / My toggle and
  /// the unselected filter chips (navy at 12 %).
  static const cardOutlineLight = Color(0x1F27374D);

  /// The green "N active" chip (Home's Projects heading). Light: mint
  /// fill, deep green bold text, a #2FA37F dot, #2FA37F border at 35 %.
  static const activeChipTextLight = Color(0xFF157A5A);
  static const activeChipBorderLight = Color(0x592FA37F);

  /// Dark: the #12362B fill with mint text / dot, mint border at 35 %.
  static const activeChipBorderDark = Color(0x594CD6A8);
  static const yellowGlow = Color(0x1FFFC93C);
  static const mintGlow = Color(0x1F4CD6A8);
  static const skyGlow = Color(0x1F5BB8F0);

  /// Light Home box subtitles (titles / buttons use primaryLight).
  static const homeBoxSubtitle = Color(0xFF5B6B7D);

  // Dark Home design (approved Stitch design; close estimates).
  /// The brand secondary: the selected filter chip in dark mode.
  static const secondaryUi = Color(0xFF93AFC6);
  static const navInactiveDark = Color(0xFF7F92A6);
  static const navIndicatorDark = Color(0xFF1F3047);
  static const coralDark = Color(0xFFFF6B5B);

  /// Dark borders (cards, the All / My toggle, chips, the due-date chip):
  /// #93AFC6 at 35 %, clearly visible on the #131F30 surface.
  static const hairlineDark = Color(0x5993AFC6);

  /// App bar bottom line / bottom nav top line: #93AFC6 at 28 %.
  static const chromeHairlineDark = Color(0x4793AFC6);

  /// The small raised due-date chip.
  static const raisedDark = Color(0xFF1B2A3D);
  static const chipTextDark = Color(0xFFC5D2DE);
  static const toggleSelectedDark = Color(0xFF1E3350);
  static const activePillDark = Color(0xFF12362B);
  static const progressTrackDark = Color(0xFF22314A);
  static const leaveBoxDark = Color(0xFF2B2112);

  /// Box borders: the accent at 70 %.
  static const leaveBorderDark = Color(0xB3FFC93C);
  static const leaveSubtitleDark = Color(0xFFD9C79A);
  static const leaveSecondaryTextDark = Color(0xFFFFE9A8);
  static const onYellowDark = Color(0xFF1A1405);
  static const createBoxDark = Color(0xFF11271F);
  static const createBorderDark = Color(0xB34CD6A8);
  static const createSubtitleDark = Color(0xFF9FD9C2);
  static const onMintDark = Color(0xFF06261B);
  static const completedBoxDark = Color(0xFF12243A);
  static const completedBorderDark = Color(0xB35BB8F0);
  static const completedSubtitleDark = Color(0xFF9CC3E6);
  static const onSkyDark = Color(0xFF06223A);

  /// Leave stat cards (My leaves): the Home box families. Light numbers /
  /// labels in a deep shade of each (all >= 4.5:1 on their tint); dark
  /// borders are the accent at 60 %.
  static const leaveUsedTextLight = Color(0xFF157A5A);
  static const leaveRemainingTextLight = Color(0xFF1F5F8F);
  static const leavePendingTextLight = Color(0xFF8A6A00);
  static const mintBorder60 = Color(0x994CD6A8);
  static const skyBorder60 = Color(0x995BB8F0);
  static const yellowBorder60 = Color(0x99FFC93C);

  /// Chat filter chips: dark borders (accent at 55 %) and the dark text on
  /// the light theme's selected yellow chip.
  static const mintBorder55 = Color(0x8C4CD6A8);
  static const skyBorder55 = Color(0x8C5BB8F0);
  static const yellowBorder55 = Color(0x8CFFC93C);
  static const onYellowLight = Color(0xFF3A2D00);
}

/// The colors of one Home box (Leave, Create or Completed): background,
/// optional 1 px border, title / subtitle and its filled button.
@immutable
class HomeBoxColors {
  const HomeBoxColors({
    required this.background,
    required this.title,
    required this.subtitle,
    required this.button,
    required this.onButton,
    required this.borderWidth,
    this.border,
    this.shadows = const [],
  });

  final Color background;

  /// The box border (light: a deeper shade of the box color; dark: the
  /// accent at 70 %), [borderWidth] wide; null = none.
  final Color? border;
  final double borderWidth;

  /// The box shadow layers (both themes; same 20 px radius as the box).
  final List<BoxShadow> shadows;
  final Color title;
  final Color subtitle;

  /// The box's filled button (Apply leave / + Create / View) and
  /// its text / icons.
  final Color button;
  final Color onButton;

  static HomeBoxColors lerp(HomeBoxColors a, HomeBoxColors b, double t) =>
      HomeBoxColors(
        background: Color.lerp(a.background, b.background, t)!,
        border: _lerpNullable(a.border, b.border, t),
        borderWidth: a.borderWidth + (b.borderWidth - a.borderWidth) * t,
        shadows: BoxShadow.lerpList(a.shadows, b.shadows, t) ?? const [],
        title: Color.lerp(a.title, b.title, t)!,
        subtitle: Color.lerp(a.subtitle, b.subtitle, t)!,
        button: Color.lerp(a.button, b.button, t)!,
        onButton: Color.lerp(a.onButton, b.onButton, t)!,
      );
}

/// Dark-only tokens switch halfway (null has no color to blend from).
Color? _lerpNullable(Color? a, Color? b, double t) =>
    a == null || b == null ? (t < 0.5 ? a : b) : Color.lerp(a, b, t);

/// The Home screen: its three boxes, the count badge, the Projects area
/// (count chip, All / My toggle, filter chips, project cards) and the
/// bottom nav's dark hairline / dot.
///
/// Light mode: the pastel boxes with navy text and buttons; the nullable
/// tokens below are null there, so the Projects area keeps its original
/// look. Dark mode (the approved Stitch design): dark tinted boxes with a
/// 1 px accent border, near-white titles, accent-tinted subtitles and
/// accent buttons with dark text; stickers on a white chip.
///
/// Access via `Theme.of(context).homeColors`.
@immutable
class HomeColors extends ThemeExtension<HomeColors> {
  const HomeColors({
    required this.leave,
    required this.create,
    required this.completed,
    required this.secondaryBackground,
    required this.secondaryForeground,
    required this.secondaryBorder,
    required this.secondaryBorderWidth,
    required this.leaveAccent,
    required this.createAccent,
    required this.completedAccent,
    required this.badge,
    required this.onBadge,
    required this.borderWidth,
    required this.activeChipBackground,
    required this.activeChipText,
    required this.activeChipDot,
    required this.activeChipBorder,
    this.stickerChip,
    this.cardBorder,
    this.toggleTrack,
    this.toggleBorder,
    this.toggleSelected,
    this.onToggleSelected,
    this.toggleUnselected,
    this.chipSelected,
    this.onChipSelected,
    this.chipBackground,
    this.chipBorder,
    this.chipForeground,
    this.chipDanger,
    this.activePillBackground,
    this.activePillForeground,
    this.progressTrack,
    this.progressFill,
    this.dueChipBackground,
    this.dueChipForeground,
    this.cardMenu,
    this.navTopBorder,
    this.navDot,
  });

  /// The three boxes.
  final HomeBoxColors leave;
  final HomeBoxColors create;
  final HomeBoxColors completed;

  /// The Leave box's secondary (outlined) button: Approve requests / My
  /// leaves.
  final Color secondaryBackground;
  final Color secondaryForeground;
  final Color secondaryBorder;
  final double secondaryBorderWidth;

  /// Each box's accent (the sticker fallback circle).
  final Color leaveAccent;
  final Color createAccent;
  final Color completedAccent;

  /// The coral count badge on "Approve requests" and its text.
  final Color badge;
  final Color onBadge;

  /// Width of the Home borders (dark: boxes, cards, the All / My toggle,
  /// chips, the due-date chip): 1 px in light, 1.2 px in dark so they
  /// stay visible on any device pixel ratio.
  final double borderWidth;

  /// The green "N active" chip next to the Projects heading: fill, bold
  /// text, the small dot before the text, and its 1 px border.
  final Color activeChipBackground;
  final Color activeChipText;
  final Color activeChipDot;
  final Color activeChipBorder;

  // ---- Mostly dark-only (null in light mode) ----

  /// A white rounded chip behind each box sticker.
  final Color? stickerChip;

  /// Project card 1 px border.
  final Color? cardBorder;

  /// All / My Projects toggle: track, its border, the selected segment and
  /// its text, unselected text. Light sets the track (white), its border
  /// (the card edge) and the unselected text; the rest is dark-only.
  final Color? toggleTrack;
  final Color? toggleBorder;
  final Color? toggleSelected;
  final Color? onToggleSelected;
  final Color? toggleUnselected;

  /// Filter chips: selected fill / text, unselected fill / border / text,
  /// and the Overdue chip's red. Light sets the unselected fill (white)
  /// and border (the card edge); the rest is dark-only.
  final Color? chipSelected;
  final Color? onChipSelected;
  final Color? chipBackground;
  final Color? chipBorder;
  final Color? chipForeground;
  final Color? chipDanger;

  /// The project card's "Active" pill (fill; text and dot).
  final Color? activePillBackground;
  final Color? activePillForeground;

  /// The project card's progress bar.
  final Color? progressTrack;
  final Color? progressFill;

  /// The project card's due-date chip.
  final Color? dueChipBackground;
  final Color? dueChipForeground;

  /// The project card's (vertical) three-dot menu icon.
  final Color? cardMenu;

  /// The bottom nav's top hairline and the Chat unread dot.
  final Color? navTopBorder;
  final Color? navDot;

  /// The Home boxes' border width, the same in both themes.
  static const _boxBorderWidth = 1.2;

  /// Light box shadow: the card shadow ([AppShadows.light]).
  static const _lightBoxShadows = AppShadows.lightCard;

  static const light = HomeColors(
    leave: HomeBoxColors(
      background: AppPalette.yellowTint,
      border: AppPalette.leaveBorderLight,
      borderWidth: _boxBorderWidth,
      shadows: _lightBoxShadows,
      title: AppPalette.primaryLight,
      subtitle: AppPalette.homeBoxSubtitle,
      button: AppPalette.primaryLight,
      onButton: AppPalette.surfaceLight,
    ),
    create: HomeBoxColors(
      background: AppPalette.mintTint,
      border: AppPalette.createBorderLight,
      borderWidth: _boxBorderWidth,
      shadows: _lightBoxShadows,
      title: AppPalette.primaryLight,
      subtitle: AppPalette.homeBoxSubtitle,
      button: AppPalette.primaryLight,
      onButton: AppPalette.surfaceLight,
    ),
    completed: HomeBoxColors(
      background: AppPalette.skyTint,
      border: AppPalette.completedBorderLight,
      borderWidth: _boxBorderWidth,
      shadows: _lightBoxShadows,
      title: AppPalette.primaryLight,
      subtitle: AppPalette.homeBoxSubtitle,
      button: AppPalette.primaryLight,
      onButton: AppPalette.surfaceLight,
    ),
    secondaryBackground: AppPalette.surfaceLight,
    secondaryForeground: AppPalette.primaryLight,
    secondaryBorder: AppPalette.primaryLight,
    secondaryBorderWidth: 1,
    leaveAccent: AppPalette.yellow,
    createAccent: AppPalette.mint,
    completedAccent: AppPalette.sky,
    badge: AppPalette.coral,
    onBadge: AppPalette.textPrimaryLight,
    borderWidth: 1,
    activeChipBackground: AppPalette.mintTint,
    activeChipText: AppPalette.activeChipTextLight,
    activeChipDot: AppPalette.createBorderLight,
    activeChipBorder: AppPalette.activeChipBorderLight,
    toggleTrack: AppPalette.surfaceLight,
    toggleBorder: AppPalette.cardOutlineLight,
    toggleUnselected: AppPalette.textSecondaryLight,
    chipBackground: AppPalette.surfaceLight,
    chipBorder: AppPalette.cardOutlineLight,
  );

  static const dark = HomeColors(
    leave: HomeBoxColors(
      background: AppPalette.leaveBoxDark,
      border: AppPalette.leaveBorderDark,
      borderWidth: _boxBorderWidth,
      shadows: [
        ...AppShadows.darkCard,
        BoxShadow(
          color: AppPalette.yellowGlow,
          blurRadius: 18,
          offset: Offset(0, 4),
        ),
      ],
      title: AppPalette.textPrimaryDark,
      subtitle: AppPalette.leaveSubtitleDark,
      button: AppPalette.yellow,
      onButton: AppPalette.onYellowDark,
    ),
    create: HomeBoxColors(
      background: AppPalette.createBoxDark,
      border: AppPalette.createBorderDark,
      borderWidth: _boxBorderWidth,
      shadows: [
        ...AppShadows.darkCard,
        BoxShadow(
          color: AppPalette.mintGlow,
          blurRadius: 18,
          offset: Offset(0, 4),
        ),
      ],
      title: AppPalette.textPrimaryDark,
      subtitle: AppPalette.createSubtitleDark,
      button: AppPalette.mint,
      onButton: AppPalette.onMintDark,
    ),
    completed: HomeBoxColors(
      background: AppPalette.completedBoxDark,
      border: AppPalette.completedBorderDark,
      borderWidth: _boxBorderWidth,
      shadows: [
        ...AppShadows.darkCard,
        BoxShadow(
          color: AppPalette.skyGlow,
          blurRadius: 18,
          offset: Offset(0, 4),
        ),
      ],
      title: AppPalette.textPrimaryDark,
      subtitle: AppPalette.completedSubtitleDark,
      button: AppPalette.sky,
      onButton: AppPalette.onSkyDark,
    ),
    secondaryBackground: Colors.transparent,
    secondaryForeground: AppPalette.leaveSecondaryTextDark,
    secondaryBorder: AppPalette.yellow,
    secondaryBorderWidth: 1.5,
    leaveAccent: AppPalette.yellow,
    createAccent: AppPalette.mint,
    completedAccent: AppPalette.sky,
    badge: AppPalette.coralDark,
    onBadge: AppPalette.surfaceLight,
    borderWidth: 1.2,
    activeChipBackground: AppPalette.activePillDark,
    activeChipText: AppPalette.mint,
    activeChipDot: AppPalette.mint,
    activeChipBorder: AppPalette.activeChipBorderDark,
    stickerChip: AppPalette.surfaceLight,
    cardBorder: AppPalette.hairlineDark,
    toggleTrack: AppPalette.surfaceDark,
    toggleBorder: AppPalette.hairlineDark,
    toggleSelected: AppPalette.toggleSelectedDark,
    onToggleSelected: AppPalette.surfaceLight,
    toggleUnselected: AppPalette.textSecondaryDark,
    chipSelected: AppPalette.secondaryUi,
    onChipSelected: AppPalette.pageDark,
    chipBackground: AppPalette.surfaceDark,
    chipBorder: AppPalette.hairlineDark,
    chipForeground: AppPalette.chipTextDark,
    chipDanger: AppPalette.coralDark,
    activePillBackground: AppPalette.activePillDark,
    activePillForeground: AppPalette.mint,
    progressTrack: AppPalette.progressTrackDark,
    progressFill: AppPalette.mint,
    dueChipBackground: AppPalette.raisedDark,
    dueChipForeground: AppPalette.chipTextDark,
    cardMenu: AppPalette.textSecondaryDark,
    navTopBorder: AppPalette.chromeHairlineDark,
    navDot: AppPalette.coralDark,
  );

  @override
  HomeColors copyWith({
    HomeBoxColors? leave,
    HomeBoxColors? create,
    HomeBoxColors? completed,
    Color? secondaryBackground,
    Color? secondaryForeground,
    Color? secondaryBorder,
    double? secondaryBorderWidth,
    Color? leaveAccent,
    Color? createAccent,
    Color? completedAccent,
    Color? badge,
    Color? onBadge,
    double? borderWidth,
    Color? activeChipBackground,
    Color? activeChipText,
    Color? activeChipDot,
    Color? activeChipBorder,
    Color? stickerChip,
    Color? cardBorder,
    Color? toggleTrack,
    Color? toggleBorder,
    Color? toggleSelected,
    Color? onToggleSelected,
    Color? toggleUnselected,
    Color? chipSelected,
    Color? onChipSelected,
    Color? chipBackground,
    Color? chipBorder,
    Color? chipForeground,
    Color? chipDanger,
    Color? activePillBackground,
    Color? activePillForeground,
    Color? progressTrack,
    Color? progressFill,
    Color? dueChipBackground,
    Color? dueChipForeground,
    Color? cardMenu,
    Color? navTopBorder,
    Color? navDot,
  }) => HomeColors(
    leave: leave ?? this.leave,
    create: create ?? this.create,
    completed: completed ?? this.completed,
    secondaryBackground: secondaryBackground ?? this.secondaryBackground,
    secondaryForeground: secondaryForeground ?? this.secondaryForeground,
    secondaryBorder: secondaryBorder ?? this.secondaryBorder,
    secondaryBorderWidth: secondaryBorderWidth ?? this.secondaryBorderWidth,
    leaveAccent: leaveAccent ?? this.leaveAccent,
    createAccent: createAccent ?? this.createAccent,
    completedAccent: completedAccent ?? this.completedAccent,
    badge: badge ?? this.badge,
    onBadge: onBadge ?? this.onBadge,
    borderWidth: borderWidth ?? this.borderWidth,
    activeChipBackground: activeChipBackground ?? this.activeChipBackground,
    activeChipText: activeChipText ?? this.activeChipText,
    activeChipDot: activeChipDot ?? this.activeChipDot,
    activeChipBorder: activeChipBorder ?? this.activeChipBorder,
    stickerChip: stickerChip ?? this.stickerChip,
    cardBorder: cardBorder ?? this.cardBorder,
    toggleTrack: toggleTrack ?? this.toggleTrack,
    toggleBorder: toggleBorder ?? this.toggleBorder,
    toggleSelected: toggleSelected ?? this.toggleSelected,
    onToggleSelected: onToggleSelected ?? this.onToggleSelected,
    toggleUnselected: toggleUnselected ?? this.toggleUnselected,
    chipSelected: chipSelected ?? this.chipSelected,
    onChipSelected: onChipSelected ?? this.onChipSelected,
    chipBackground: chipBackground ?? this.chipBackground,
    chipBorder: chipBorder ?? this.chipBorder,
    chipForeground: chipForeground ?? this.chipForeground,
    chipDanger: chipDanger ?? this.chipDanger,
    activePillBackground: activePillBackground ?? this.activePillBackground,
    activePillForeground: activePillForeground ?? this.activePillForeground,
    progressTrack: progressTrack ?? this.progressTrack,
    progressFill: progressFill ?? this.progressFill,
    dueChipBackground: dueChipBackground ?? this.dueChipBackground,
    dueChipForeground: dueChipForeground ?? this.dueChipForeground,
    cardMenu: cardMenu ?? this.cardMenu,
    navTopBorder: navTopBorder ?? this.navTopBorder,
    navDot: navDot ?? this.navDot,
  );

  @override
  HomeColors lerp(ThemeExtension<HomeColors>? other, double t) {
    if (other is! HomeColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    Color? n(Color? a, Color? b) => _lerpNullable(a, b, t);
    return HomeColors(
      leave: HomeBoxColors.lerp(leave, other.leave, t),
      create: HomeBoxColors.lerp(create, other.create, t),
      completed: HomeBoxColors.lerp(completed, other.completed, t),
      secondaryBackground: l(secondaryBackground, other.secondaryBackground),
      secondaryForeground: l(secondaryForeground, other.secondaryForeground),
      secondaryBorder: l(secondaryBorder, other.secondaryBorder),
      secondaryBorderWidth:
          secondaryBorderWidth +
          (other.secondaryBorderWidth - secondaryBorderWidth) * t,
      leaveAccent: l(leaveAccent, other.leaveAccent),
      createAccent: l(createAccent, other.createAccent),
      completedAccent: l(completedAccent, other.completedAccent),
      badge: l(badge, other.badge),
      onBadge: l(onBadge, other.onBadge),
      borderWidth: borderWidth + (other.borderWidth - borderWidth) * t,
      activeChipBackground: l(activeChipBackground, other.activeChipBackground),
      activeChipText: l(activeChipText, other.activeChipText),
      activeChipDot: l(activeChipDot, other.activeChipDot),
      activeChipBorder: l(activeChipBorder, other.activeChipBorder),
      stickerChip: n(stickerChip, other.stickerChip),
      cardBorder: n(cardBorder, other.cardBorder),
      toggleTrack: n(toggleTrack, other.toggleTrack),
      toggleBorder: n(toggleBorder, other.toggleBorder),
      toggleSelected: n(toggleSelected, other.toggleSelected),
      onToggleSelected: n(onToggleSelected, other.onToggleSelected),
      toggleUnselected: n(toggleUnselected, other.toggleUnselected),
      chipSelected: n(chipSelected, other.chipSelected),
      onChipSelected: n(onChipSelected, other.onChipSelected),
      chipBackground: n(chipBackground, other.chipBackground),
      chipBorder: n(chipBorder, other.chipBorder),
      chipForeground: n(chipForeground, other.chipForeground),
      chipDanger: n(chipDanger, other.chipDanger),
      activePillBackground: n(activePillBackground, other.activePillBackground),
      activePillForeground: n(activePillForeground, other.activePillForeground),
      progressTrack: n(progressTrack, other.progressTrack),
      progressFill: n(progressFill, other.progressFill),
      dueChipBackground: n(dueChipBackground, other.dueChipBackground),
      dueChipForeground: n(dueChipForeground, other.dueChipForeground),
      cardMenu: n(cardMenu, other.cardMenu),
      navTopBorder: n(navTopBorder, other.navTopBorder),
      navDot: n(navDot, other.navDot),
    );
  }
}

/// Convenience accessor: `Theme.of(context).homeColors` (the light set if
/// a theme lacks the extension, e.g. a bare `ThemeData` in a test).
extension HomeColorsX on ThemeData {
  HomeColors get homeColors =>
      extension<HomeColors>() ??
      (brightness == Brightness.dark ? HomeColors.dark : HomeColors.light);
}

/// Design-system colors with no home on [ColorScheme]: the AppBar/nav
/// chrome, dialog/dropdown surfaces, text field styling, the progress bar,
/// success/warning, and per-status task badges (Not Started / In Progress
/// / On Hold / Blocked / Completed / Overdue).
///
/// Access via `Theme.of(context).appColors`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.sidebar,
    required this.sidebarBorder,
    required this.sidebarHover,
    required this.sidebarInactive,
    required this.sidebarSelected,
    required this.sidebarIndicator,
    required this.primaryHover,
    required this.textOnPage,
    required this.secondaryTextOnPage,
    required this.overlayBackground,
    required this.dialogBorder,
    required this.textFieldFill,
    required this.textFieldBorder,
    required this.progressTrack,
    required this.progressFill,
    required this.chipBackground,
    required this.chipText,
    required this.success,
    required this.warning,
    required this.logoTile,
    required this.avatarColors,
    required this.statusToDoBackground,
    required this.statusToDoText,
    required this.statusInProgressBackground,
    required this.statusInProgressText,
    required this.statusOnHoldBackground,
    required this.statusOnHoldText,
    required this.statusBlockedBackground,
    required this.statusBlockedText,
    required this.statusCompletedBackground,
    required this.statusCompletedText,
    required this.statusOverdueBackground,
    required this.statusOverdueText,
  });

  final Color sidebar;
  final Color sidebarBorder;
  final Color sidebarHover;
  final Color sidebarInactive;
  final Color sidebarSelected;
  final Color sidebarIndicator;
  final Color primaryHover;
  final Color textOnPage;
  final Color secondaryTextOnPage;
  final Color overlayBackground;
  final Color dialogBorder;
  final Color textFieldFill;
  final Color textFieldBorder;
  final Color progressTrack;
  final Color progressFill;
  final Color chipBackground;
  final Color chipText;

  /// "Available", met password rules, Good/Strong passwords.
  final Color success;

  /// "Fair" passwords.
  final Color warning;

  /// Behind the (transparent) logo mark — dark in both modes, since the
  /// mark is designed for a dark ground.
  final Color logoTile;

  /// Backgrounds for initials avatars (white text on each passes 4.5:1),
  /// picked deterministically per user.
  final List<Color> avatarColors;

  final Color statusToDoBackground;
  final Color statusToDoText;
  final Color statusInProgressBackground;
  final Color statusInProgressText;

  /// On Hold: a navy tint, distinct from Not Started's grey and In
  /// Progress's accent blue.
  final Color statusOnHoldBackground;
  final Color statusOnHoldText;
  final Color statusBlockedBackground;
  final Color statusBlockedText;
  final Color statusCompletedBackground;
  final Color statusCompletedText;
  final Color statusOverdueBackground;
  final Color statusOverdueText;

  static const _avatarColors = [
    AppPalette.primaryLight,
    AppPalette.accentLight,
    AppPalette.textSecondaryLight,
    Color(0xFF334155),
    Color(0xFF3B5874),
  ];

  static final light = AppColors(
    // Chrome: the brand navy, as before.
    sidebar: AppPalette.primaryLight,
    sidebarBorder: AppPalette.textPrimaryDark.withValues(alpha: 0.12),
    sidebarHover: Colors.white.withValues(alpha: 0.08),
    sidebarInactive: AppPalette.textSecondaryDark,
    sidebarSelected: AppPalette.textPrimaryDark,
    sidebarIndicator: AppPalette.accentLight,
    primaryHover: AppPalette.textPrimaryLight,
    textOnPage: AppPalette.textPrimaryLight,
    secondaryTextOnPage: AppPalette.textSecondaryLight,
    overlayBackground: AppPalette.surfaceLight,
    dialogBorder: AppPalette.borderLight,
    textFieldFill: AppPalette.surfaceLight,
    textFieldBorder: AppPalette.borderLight,
    progressTrack: AppPalette.borderLight,
    progressFill: AppPalette.accentLight,
    chipBackground: AppPalette.accentLight.withValues(alpha: 0.12),
    chipText: AppPalette.primaryLight,
    success: AppPalette.successLight,
    warning: AppPalette.warningLight,
    logoTile: AppPalette.backgroundDark,
    avatarColors: _avatarColors,
    statusToDoBackground: AppPalette.borderLight,
    statusToDoText: AppPalette.textSecondaryLight,
    statusInProgressBackground: AppPalette.accentLight.withValues(alpha: 0.14),
    statusInProgressText: AppPalette.accentLight,
    statusOnHoldBackground: AppPalette.primaryLight.withValues(alpha: 0.10),
    statusOnHoldText: AppPalette.primaryLight,
    statusBlockedBackground: AppPalette.warningLight.withValues(alpha: 0.12),
    statusBlockedText: AppPalette.warningLight,
    statusCompletedBackground: AppPalette.successLight.withValues(alpha: 0.12),
    statusCompletedText: AppPalette.successLight,
    statusOverdueBackground: AppPalette.errorLight.withValues(alpha: 0.10),
    statusOverdueText: AppPalette.errorLight,
  );

  static final dark = AppColors(
    // Chrome = the dark page, with a white 8 % hairline edge.
    sidebar: AppPalette.pageDark,
    sidebarBorder: AppPalette.chromeHairlineDark,
    sidebarHover: Colors.white.withValues(alpha: 0.06),
    sidebarInactive: AppPalette.textSecondaryDark,
    sidebarSelected: AppPalette.textPrimaryDark,
    sidebarIndicator: AppPalette.primaryDark,
    primaryHover: Color.lerp(AppPalette.primaryDark, Colors.white, 0.12)!,
    textOnPage: AppPalette.textPrimaryDark,
    secondaryTextOnPage: AppPalette.textSecondaryDark,
    overlayBackground: AppPalette.surfaceDark,
    dialogBorder: AppPalette.borderDark,
    textFieldFill: AppPalette.surfaceDark,
    textFieldBorder: AppPalette.borderDark,
    progressTrack: AppPalette.borderDark,
    progressFill: AppPalette.accentDark,
    chipBackground: AppPalette.accentDark.withValues(alpha: 0.16),
    chipText: AppPalette.accentDark,
    success: AppPalette.successDark,
    warning: AppPalette.warningDark,
    logoTile: AppPalette.backgroundDark,
    avatarColors: _avatarColors,
    statusToDoBackground: AppPalette.borderDark,
    statusToDoText: AppPalette.textSecondaryDark,
    statusInProgressBackground: AppPalette.accentDark.withValues(alpha: 0.16),
    statusInProgressText: AppPalette.accentDark,
    statusOnHoldBackground: AppPalette.primaryDark.withValues(alpha: 0.28),
    statusOnHoldText: AppPalette.textPrimaryDark,
    statusBlockedBackground: AppPalette.warningDark.withValues(alpha: 0.14),
    statusBlockedText: AppPalette.warningDark,
    statusCompletedBackground: AppPalette.successDark.withValues(alpha: 0.14),
    statusCompletedText: AppPalette.successDark,
    statusOverdueBackground: AppPalette.errorDark.withValues(alpha: 0.14),
    statusOverdueText: AppPalette.errorDark,
  );

  @override
  AppColors copyWith({
    Color? sidebar,
    Color? sidebarBorder,
    Color? sidebarHover,
    Color? sidebarInactive,
    Color? sidebarSelected,
    Color? sidebarIndicator,
    Color? primaryHover,
    Color? textOnPage,
    Color? secondaryTextOnPage,
    Color? overlayBackground,
    Color? dialogBorder,
    Color? textFieldFill,
    Color? textFieldBorder,
    Color? progressTrack,
    Color? progressFill,
    Color? chipBackground,
    Color? chipText,
    Color? success,
    Color? warning,
    Color? logoTile,
    List<Color>? avatarColors,
    Color? statusToDoBackground,
    Color? statusToDoText,
    Color? statusInProgressBackground,
    Color? statusInProgressText,
    Color? statusOnHoldBackground,
    Color? statusOnHoldText,
    Color? statusBlockedBackground,
    Color? statusBlockedText,
    Color? statusCompletedBackground,
    Color? statusCompletedText,
    Color? statusOverdueBackground,
    Color? statusOverdueText,
  }) {
    return AppColors(
      sidebar: sidebar ?? this.sidebar,
      sidebarBorder: sidebarBorder ?? this.sidebarBorder,
      sidebarHover: sidebarHover ?? this.sidebarHover,
      sidebarInactive: sidebarInactive ?? this.sidebarInactive,
      sidebarSelected: sidebarSelected ?? this.sidebarSelected,
      sidebarIndicator: sidebarIndicator ?? this.sidebarIndicator,
      primaryHover: primaryHover ?? this.primaryHover,
      textOnPage: textOnPage ?? this.textOnPage,
      secondaryTextOnPage: secondaryTextOnPage ?? this.secondaryTextOnPage,
      overlayBackground: overlayBackground ?? this.overlayBackground,
      dialogBorder: dialogBorder ?? this.dialogBorder,
      textFieldFill: textFieldFill ?? this.textFieldFill,
      textFieldBorder: textFieldBorder ?? this.textFieldBorder,
      progressTrack: progressTrack ?? this.progressTrack,
      progressFill: progressFill ?? this.progressFill,
      chipBackground: chipBackground ?? this.chipBackground,
      chipText: chipText ?? this.chipText,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      logoTile: logoTile ?? this.logoTile,
      avatarColors: avatarColors ?? this.avatarColors,
      statusToDoBackground: statusToDoBackground ?? this.statusToDoBackground,
      statusToDoText: statusToDoText ?? this.statusToDoText,
      statusInProgressBackground:
          statusInProgressBackground ?? this.statusInProgressBackground,
      statusInProgressText: statusInProgressText ?? this.statusInProgressText,
      statusOnHoldBackground:
          statusOnHoldBackground ?? this.statusOnHoldBackground,
      statusOnHoldText: statusOnHoldText ?? this.statusOnHoldText,
      statusBlockedBackground:
          statusBlockedBackground ?? this.statusBlockedBackground,
      statusBlockedText: statusBlockedText ?? this.statusBlockedText,
      statusCompletedBackground:
          statusCompletedBackground ?? this.statusCompletedBackground,
      statusCompletedText: statusCompletedText ?? this.statusCompletedText,
      statusOverdueBackground:
          statusOverdueBackground ?? this.statusOverdueBackground,
      statusOverdueText: statusOverdueText ?? this.statusOverdueText,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      sidebar: l(sidebar, other.sidebar),
      sidebarBorder: l(sidebarBorder, other.sidebarBorder),
      sidebarHover: l(sidebarHover, other.sidebarHover),
      sidebarInactive: l(sidebarInactive, other.sidebarInactive),
      sidebarSelected: l(sidebarSelected, other.sidebarSelected),
      sidebarIndicator: l(sidebarIndicator, other.sidebarIndicator),
      primaryHover: l(primaryHover, other.primaryHover),
      textOnPage: l(textOnPage, other.textOnPage),
      secondaryTextOnPage: l(secondaryTextOnPage, other.secondaryTextOnPage),
      overlayBackground: l(overlayBackground, other.overlayBackground),
      dialogBorder: l(dialogBorder, other.dialogBorder),
      textFieldFill: l(textFieldFill, other.textFieldFill),
      textFieldBorder: l(textFieldBorder, other.textFieldBorder),
      progressTrack: l(progressTrack, other.progressTrack),
      progressFill: l(progressFill, other.progressFill),
      chipBackground: l(chipBackground, other.chipBackground),
      chipText: l(chipText, other.chipText),
      success: l(success, other.success),
      warning: l(warning, other.warning),
      logoTile: l(logoTile, other.logoTile),
      avatarColors: t < 0.5 ? avatarColors : other.avatarColors,
      statusToDoBackground: l(statusToDoBackground, other.statusToDoBackground),
      statusToDoText: l(statusToDoText, other.statusToDoText),
      statusInProgressBackground: l(
        statusInProgressBackground,
        other.statusInProgressBackground,
      ),
      statusInProgressText: l(statusInProgressText, other.statusInProgressText),
      statusOnHoldBackground: l(
        statusOnHoldBackground,
        other.statusOnHoldBackground,
      ),
      statusOnHoldText: l(statusOnHoldText, other.statusOnHoldText),
      statusBlockedBackground: l(
        statusBlockedBackground,
        other.statusBlockedBackground,
      ),
      statusBlockedText: l(statusBlockedText, other.statusBlockedText),
      statusCompletedBackground: l(
        statusCompletedBackground,
        other.statusCompletedBackground,
      ),
      statusCompletedText: l(statusCompletedText, other.statusCompletedText),
      statusOverdueBackground: l(
        statusOverdueBackground,
        other.statusOverdueBackground,
      ),
      statusOverdueText: l(statusOverdueText, other.statusOverdueText),
    );
  }
}

/// Convenience accessor: `Theme.of(context).appColors`.
extension AppColorsX on ThemeData {
  AppColors get appColors => extension<AppColors>()!;
}

/// Draws a single 1px line along the bottom edge only, used to give the
/// AppBar (and the sidebar's inner edge) a border without adding one on all
/// four sides.
class _EdgeBorderShape extends ShapeBorder {
  const _EdgeBorderShape({required this.color, this.width = 1});

  final Color color;
  final double width;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.only(bottom: width);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRect(rect.deflate(width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRect(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width;
    canvas.drawLine(
      Offset(rect.left, rect.bottom - width / 2),
      Offset(rect.right, rect.bottom - width / 2),
      paint,
    );
  }

  @override
  ShapeBorder scale(double t) =>
      _EdgeBorderShape(color: color, width: width * t);
}

class AppTheme {
  AppTheme._();

  static final lightTheme = _build(
    brightness: Brightness.light,
    colorScheme: const ColorScheme.light(
      primary: AppPalette.primaryLight,
      onPrimary: Colors.white,
      secondary: AppPalette.accentLight,
      onSecondary: Colors.white,
      surface: AppPalette.surfaceLight,
      onSurface: AppPalette.textPrimaryLight,
      onSurfaceVariant: AppPalette.textSecondaryLight,
      surfaceContainer: AppPalette.backgroundLight,
      surfaceContainerHighest: AppPalette.borderLight,
      outline: AppPalette.borderLight,
      outlineVariant: AppPalette.borderLight,
      error: AppPalette.errorLight,
      onError: Colors.white,
    ),
    scaffoldBackground: AppPalette.backgroundLight,
    appColors: AppColors.light,
  );

  static final darkTheme = _build(
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: AppPalette.primaryDark,
      onPrimary: Colors.white,
      secondary: AppPalette.accentDark,
      onSecondary: AppPalette.backgroundDark,
      surface: AppPalette.surfaceDark,
      onSurface: AppPalette.textPrimaryDark,
      onSurfaceVariant: AppPalette.textSecondaryDark,
      surfaceContainer: AppPalette.pageDark,
      surfaceContainerHighest: AppPalette.borderDark,
      outline: AppPalette.borderDark,
      outlineVariant: AppPalette.borderDark,
      error: AppPalette.errorDark,
      onError: AppPalette.backgroundDark,
    ),
    scaffoldBackground: AppPalette.pageDark,
    appColors: AppColors.dark,
  );

  static ThemeData _build({
    required Brightness brightness,
    required ColorScheme colorScheme,
    required Color scaffoldBackground,
    required AppColors appColors,
  }) {
    // Elevation shadows are pinned to the brand navy instead of the
    // Material default black.
    const shadow = AppPalette.primaryLight;
    const buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    );
    // Not Size.fromHeight: an infinite min width breaks buttons in Rows.
    const buttonMinSize = Size(64, 48);
    const buttonText = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
    final fieldRadius = BorderRadius.circular(10);

    // Disabled buttons must look disabled (e.g. Create Account until the
    // password meets the policy).
    Color filledBackground(Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) {
        return colorScheme.surfaceContainerHighest;
      }
      return states.contains(WidgetState.hovered)
          ? appColors.primaryHover
          : colorScheme.primary;
    }

    Color filledForeground(Set<WidgetState> states) =>
        states.contains(WidgetState.disabled)
        ? colorScheme.onSurfaceVariant
        : colorScheme.onPrimary;

    final filledStyle = ButtonStyle(
      foregroundColor: WidgetStateProperty.resolveWith(filledForeground),
      backgroundColor: WidgetStateProperty.resolveWith(filledBackground),
      minimumSize: const WidgetStatePropertyAll(buttonMinSize),
      shape: const WidgetStatePropertyAll(buttonShape),
      textStyle: const WidgetStatePropertyAll(buttonText),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      shadowColor: shadow,
      dividerTheme: DividerThemeData(color: colorScheme.outline, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: appColors.sidebar,
        foregroundColor: appColors.sidebarSelected,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: _EdgeBorderShape(color: appColors.sidebarBorder),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: shadow.withValues(alpha: 0.25),
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colorScheme.outline),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: appColors.overlayBackground,
        surfaceTintColor: Colors.transparent,
        shadowColor: shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: appColors.dialogBorder),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: appColors.overlayBackground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: appColors.dialogBorder),
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(appColors.overlayBackground),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          side: WidgetStatePropertyAll(
            BorderSide(color: appColors.dialogBorder),
          ),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(appColors.overlayBackground),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          side: WidgetStatePropertyAll(
            BorderSide(color: appColors.dialogBorder),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: appColors.textFieldFill,
        hintStyle: TextStyle(color: colorScheme.onSurfaceVariant),
        prefixIconColor: colorScheme.onSurfaceVariant,
        suffixIconColor: colorScheme.onSurfaceVariant,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: appColors.textFieldBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: appColors.textFieldBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: colorScheme.secondary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: colorScheme.error, width: 2),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: appColors.progressFill,
        linearTrackColor: appColors.progressTrack,
        circularTrackColor: appColors.progressTrack,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: appColors.sidebar,
        indicatorColor: appColors.sidebarIndicator,
        selectedIconTheme: IconThemeData(color: appColors.sidebarSelected),
        selectedLabelTextStyle: TextStyle(color: appColors.sidebarSelected),
        unselectedIconTheme: IconThemeData(color: appColors.sidebarInactive),
        unselectedLabelTextStyle: TextStyle(color: appColors.sidebarInactive),
      ),
      // Dark: the page color, a #1F3047 pill with a white icon / label,
      // #7F92A6 unselected (the top hairline is `HomeColors.navTopBorder`,
      // drawn by AdaptiveShell). Light keeps the navy chrome.
      navigationBarTheme: brightness == Brightness.dark
          ? NavigationBarThemeData(
              backgroundColor: AppPalette.pageDark,
              indicatorColor: AppPalette.navIndicatorDark,
              iconTheme: WidgetStateProperty.resolveWith(
                (states) => IconThemeData(
                  color: states.contains(WidgetState.selected)
                      ? AppPalette.surfaceLight
                      : AppPalette.navInactiveDark,
                ),
              ),
              labelTextStyle: WidgetStateProperty.resolveWith(
                (states) => TextStyle(
                  color: states.contains(WidgetState.selected)
                      ? AppPalette.surfaceLight
                      : AppPalette.navInactiveDark,
                  fontWeight: states.contains(WidgetState.selected)
                      ? FontWeight.w600
                      : null,
                ),
              ),
            )
          : NavigationBarThemeData(
              backgroundColor: appColors.sidebar,
              indicatorColor: appColors.sidebarIndicator,
              iconTheme: WidgetStateProperty.resolveWith(
                (states) => IconThemeData(
                  color: states.contains(WidgetState.selected)
                      ? appColors.sidebarSelected
                      : appColors.sidebarInactive,
                ),
              ),
              labelTextStyle: WidgetStateProperty.resolveWith(
                (states) => TextStyle(
                  color: states.contains(WidgetState.selected)
                      ? appColors.sidebarSelected
                      : appColors.sidebarInactive,
                ),
              ),
            ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        hoverColor: appColors.primaryHover,
        extendedTextStyle: buttonText,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(style: filledStyle),
      filledButtonTheme: FilledButtonThemeData(style: filledStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(colorScheme.onSurface),
          backgroundColor: WidgetStatePropertyAll(colorScheme.surface),
          minimumSize: const WidgetStatePropertyAll(buttonMinSize),
          shape: const WidgetStatePropertyAll(buttonShape),
          textStyle: const WidgetStatePropertyAll(buttonText),
          side: WidgetStatePropertyAll(BorderSide(color: colorScheme.outline)),
        ),
      ),
      // Links ("Forgot password?", "Back to login") use the accent.
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? colorScheme.onSurfaceVariant
                : colorScheme.secondary,
          ),
        ),
      ),
      extensions: [
        appColors,
        brightness == Brightness.dark ? HomeColors.dark : HomeColors.light,
        brightness == Brightness.dark ? AppShadows.dark : AppShadows.light,
        brightness == Brightness.dark ? LeaveColors.dark : LeaveColors.light,
        brightness == Brightness.dark ? SearchColors.dark : SearchColors.light,
        brightness == Brightness.dark ? ChatColors.dark : ChatColors.light,
      ],
    );
  }
}

/// Elevation tokens (CLAUDE.md decision 10), the same on the Admin and
/// Member dashboards:
/// - [card]: project / meeting / task / summary / team cards, the Live
///   meeting card and notification tiles ([ShadowCard]) and the Home
///   boxes (dark boxes add a faint accent glow, in [HomeBoxColors]);
/// - [soft]: the All / My Projects toggle and the filter chips;
/// - [cardOutline]: light only, the 1 px subtle edge of white cards on the
///   off-white page (null in dark, where cards keep their hairline).
/// Flat lists (chat rows, Settings rows) never use them.
///
/// Access via `Theme.of(context).appShadows`.
@immutable
class AppShadows extends ThemeExtension<AppShadows> {
  const AppShadows({required this.card, required this.soft, this.cardOutline});

  final List<BoxShadow> card;
  final List<BoxShadow> soft;
  final Color? cardOutline;

  static const lightCard = [
    BoxShadow(
      color: AppPalette.cardShadowLight,
      blurRadius: 24,
      offset: Offset(0, 10),
    ),
    BoxShadow(
      color: AppPalette.cardShadowTightLight,
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
  ];

  static const darkCard = [
    BoxShadow(
      color: AppPalette.cardShadowDark,
      blurRadius: 24,
      offset: Offset(0, 10),
    ),
    BoxShadow(
      color: AppPalette.cardShadowTightDark,
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
  ];

  static const light = AppShadows(
    card: lightCard,
    soft: [
      BoxShadow(
        color: AppPalette.softShadowLight,
        blurRadius: 12,
        offset: Offset(0, 4),
      ),
      BoxShadow(
        color: AppPalette.softShadowTightLight,
        blurRadius: 3,
        offset: Offset(0, 1),
      ),
    ],
    cardOutline: AppPalette.cardOutlineLight,
  );

  static const dark = AppShadows(
    card: darkCard,
    soft: [
      BoxShadow(
        color: AppPalette.softShadowDark,
        blurRadius: 14,
        offset: Offset(0, 5),
      ),
    ],
  );

  @override
  AppShadows copyWith({
    List<BoxShadow>? card,
    List<BoxShadow>? soft,
    Color? cardOutline,
  }) => AppShadows(
    card: card ?? this.card,
    soft: soft ?? this.soft,
    cardOutline: cardOutline ?? this.cardOutline,
  );

  @override
  AppShadows lerp(ThemeExtension<AppShadows>? other, double t) {
    if (other is! AppShadows) return this;
    return AppShadows(
      card: BoxShadow.lerpList(card, other.card, t) ?? const [],
      soft: BoxShadow.lerpList(soft, other.soft, t) ?? const [],
      cardOutline: _lerpNullable(cardOutline, other.cardOutline, t),
    );
  }
}

/// `Theme.of(context).appShadows` (the light / dark set by brightness if a
/// theme lacks the extension, e.g. a bare `ThemeData` in a test).
extension AppShadowsX on ThemeData {
  AppShadows get appShadows =>
      extension<AppShadows>() ??
      (brightness == Brightness.dark ? AppShadows.dark : AppShadows.light);
}

/// One Leave stat card's colors (My leaves: Used / Remaining / Pending):
/// tint, 1.2 px accent border, the big number (and icon), the label /
/// caption.
@immutable
class LeaveStatColors {
  const LeaveStatColors({
    required this.background,
    required this.border,
    required this.value,
    required this.label,
  });

  final Color background;
  final Color border;
  final Color value;
  final Color label;

  static LeaveStatColors lerp(LeaveStatColors a, LeaveStatColors b, double t) =>
      LeaveStatColors(
        background: Color.lerp(a.background, b.background, t)!,
        border: Color.lerp(a.border, b.border, t)!,
        value: Color.lerp(a.value, b.value, t)!,
        label: Color.lerp(a.label, b.label, t)!,
      );
}

/// Leave screens' colors, in the Home box families: Used = mint (the
/// Create box), Remaining = sky (Completed), Pending = butter (Leave).
/// The form's balance banner uses [remaining]. Status pills keep the
/// shared status colors (Approved = success green, Pending = the amber
/// warning, Rejected = error outline).
///
/// Access via `Theme.of(context).leaveColors`.
@immutable
class LeaveColors extends ThemeExtension<LeaveColors> {
  const LeaveColors({
    required this.used,
    required this.remaining,
    required this.pending,
    this.borderWidth = 1.2,
  });

  final LeaveStatColors used;
  final LeaveStatColors remaining;
  final LeaveStatColors pending;
  final double borderWidth;

  static const light = LeaveColors(
    used: LeaveStatColors(
      background: AppPalette.mintTint,
      border: AppPalette.createBorderLight,
      value: AppPalette.leaveUsedTextLight,
      label: AppPalette.leaveUsedTextLight,
    ),
    remaining: LeaveStatColors(
      background: AppPalette.skyTint,
      border: AppPalette.completedBorderLight,
      value: AppPalette.leaveRemainingTextLight,
      label: AppPalette.leaveRemainingTextLight,
    ),
    pending: LeaveStatColors(
      background: AppPalette.yellowTint,
      border: AppPalette.leaveBorderLight,
      value: AppPalette.leavePendingTextLight,
      label: AppPalette.leavePendingTextLight,
    ),
  );

  static const dark = LeaveColors(
    used: LeaveStatColors(
      background: AppPalette.createBoxDark,
      border: AppPalette.mintBorder60,
      value: AppPalette.mint,
      label: AppPalette.createSubtitleDark,
    ),
    remaining: LeaveStatColors(
      background: AppPalette.completedBoxDark,
      border: AppPalette.skyBorder60,
      value: AppPalette.sky,
      label: AppPalette.completedSubtitleDark,
    ),
    pending: LeaveStatColors(
      background: AppPalette.leaveBoxDark,
      border: AppPalette.yellowBorder60,
      value: AppPalette.yellow,
      label: AppPalette.leaveSubtitleDark,
    ),
  );

  @override
  LeaveColors copyWith({
    LeaveStatColors? used,
    LeaveStatColors? remaining,
    LeaveStatColors? pending,
    double? borderWidth,
  }) => LeaveColors(
    used: used ?? this.used,
    remaining: remaining ?? this.remaining,
    pending: pending ?? this.pending,
    borderWidth: borderWidth ?? this.borderWidth,
  );

  @override
  LeaveColors lerp(ThemeExtension<LeaveColors>? other, double t) {
    if (other is! LeaveColors) return this;
    return LeaveColors(
      used: LeaveStatColors.lerp(used, other.used, t),
      remaining: LeaveStatColors.lerp(remaining, other.remaining, t),
      pending: LeaveStatColors.lerp(pending, other.pending, t),
      borderWidth: borderWidth + (other.borderWidth - borderWidth) * t,
    );
  }
}

/// `Theme.of(context).leaveColors` (the light / dark set by brightness if
/// a theme lacks the extension).
extension LeaveColorsX on ThemeData {
  LeaveColors get leaveColors =>
      extension<LeaveColors>() ??
      (brightness == Brightness.dark ? LeaveColors.dark : LeaveColors.light);
}

/// Global Search's section accents (icon in a tinted circle beside each
/// section header): projects navy, tasks blue, people green, meetings
/// yellow, chats coral; dark uses the lighter accents.
///
/// Access via `Theme.of(context).searchColors`.
@immutable
class SearchColors extends ThemeExtension<SearchColors> {
  const SearchColors({
    required this.projects,
    required this.tasks,
    required this.people,
    required this.meetings,
    required this.chats,
    required this.highlight,
  });

  final Color projects;
  final Color tasks;
  final Color people;
  final Color meetings;
  final Color chats;

  /// The matched part of a result title (bold, in this color).
  final Color highlight;

  static const light = SearchColors(
    projects: AppPalette.primaryLight,
    tasks: AppPalette.completedBorderLight,
    people: AppPalette.createBorderLight,
    meetings: AppPalette.leaveBorderLight,
    chats: AppPalette.coral,
    highlight: AppPalette.accentLight,
  );

  static const dark = SearchColors(
    projects: AppPalette.secondaryUi,
    tasks: AppPalette.sky,
    people: AppPalette.mint,
    meetings: AppPalette.yellow,
    chats: AppPalette.coralDark,
    highlight: AppPalette.accentDark,
  );

  @override
  SearchColors copyWith({
    Color? projects,
    Color? tasks,
    Color? people,
    Color? meetings,
    Color? chats,
    Color? highlight,
  }) => SearchColors(
    projects: projects ?? this.projects,
    tasks: tasks ?? this.tasks,
    people: people ?? this.people,
    meetings: meetings ?? this.meetings,
    chats: chats ?? this.chats,
    highlight: highlight ?? this.highlight,
  );

  @override
  SearchColors lerp(ThemeExtension<SearchColors>? other, double t) {
    if (other is! SearchColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return SearchColors(
      projects: l(projects, other.projects),
      tasks: l(tasks, other.tasks),
      people: l(people, other.people),
      meetings: l(meetings, other.meetings),
      chats: l(chats, other.chats),
      highlight: l(highlight, other.highlight),
    );
  }
}

/// `Theme.of(context).searchColors` (the light / dark set by brightness if
/// a theme lacks the extension).
extension SearchColorsX on ThemeData {
  SearchColors get searchColors =>
      extension<SearchColors>() ??
      (brightness == Brightness.dark ? SearchColors.dark : SearchColors.light);
}

/// One Chat filter chip's colors: unselected (pastel fill, 1.2 px accent
/// border, accent text / icon) and selected (solid accent fill and its
/// strong-contrast text).
@immutable
class ChatChipColors {
  const ChatChipColors({
    required this.background,
    required this.border,
    required this.foreground,
    required this.selectedBackground,
    required this.onSelected,
  });

  final Color background;
  final Color border;
  final Color foreground;
  final Color selectedBackground;
  final Color onSelected;

  static ChatChipColors lerp(ChatChipColors a, ChatChipColors b, double t) {
    Color l(Color x, Color y) => Color.lerp(x, y, t)!;
    return ChatChipColors(
      background: l(a.background, b.background),
      border: l(a.border, b.border),
      foreground: l(a.foreground, b.foreground),
      selectedBackground: l(a.selectedBackground, b.selectedBackground),
      onSelected: l(a.onSelected, b.onSelected),
    );
  }
}

/// The Chat tab's All / Unread / Groups chips, in the Home box families:
/// All = sky, Unread = mint, Groups = butter.
///
/// Access via `Theme.of(context).chatColors`.
@immutable
class ChatColors extends ThemeExtension<ChatColors> {
  const ChatColors({
    required this.all,
    required this.unread,
    required this.groups,
    this.chipBorderWidth = 1.2,
  });

  final ChatChipColors all;
  final ChatChipColors unread;
  final ChatChipColors groups;
  final double chipBorderWidth;

  static const light = ChatColors(
    all: ChatChipColors(
      background: AppPalette.skyTint,
      border: AppPalette.completedBorderLight,
      foreground: AppPalette.leaveRemainingTextLight,
      selectedBackground: AppPalette.completedBorderLight,
      onSelected: AppPalette.surfaceLight,
    ),
    unread: ChatChipColors(
      background: AppPalette.mintTint,
      border: AppPalette.createBorderLight,
      foreground: AppPalette.leaveUsedTextLight,
      selectedBackground: AppPalette.createBorderLight,
      onSelected: AppPalette.surfaceLight,
    ),
    groups: ChatChipColors(
      background: AppPalette.yellowTint,
      border: AppPalette.leaveBorderLight,
      foreground: AppPalette.leavePendingTextLight,
      selectedBackground: AppPalette.yellow,
      onSelected: AppPalette.onYellowLight,
    ),
  );

  static const dark = ChatColors(
    all: ChatChipColors(
      background: AppPalette.completedBoxDark,
      border: AppPalette.skyBorder55,
      foreground: AppPalette.sky,
      selectedBackground: AppPalette.sky,
      onSelected: AppPalette.onSkyDark,
    ),
    unread: ChatChipColors(
      background: AppPalette.createBoxDark,
      border: AppPalette.mintBorder55,
      foreground: AppPalette.mint,
      selectedBackground: AppPalette.mint,
      onSelected: AppPalette.onMintDark,
    ),
    groups: ChatChipColors(
      background: AppPalette.leaveBoxDark,
      border: AppPalette.yellowBorder55,
      foreground: AppPalette.yellow,
      selectedBackground: AppPalette.yellow,
      onSelected: AppPalette.onYellowDark,
    ),
  );

  @override
  ChatColors copyWith({
    ChatChipColors? all,
    ChatChipColors? unread,
    ChatChipColors? groups,
    double? chipBorderWidth,
  }) => ChatColors(
    all: all ?? this.all,
    unread: unread ?? this.unread,
    groups: groups ?? this.groups,
    chipBorderWidth: chipBorderWidth ?? this.chipBorderWidth,
  );

  @override
  ChatColors lerp(ThemeExtension<ChatColors>? other, double t) {
    if (other is! ChatColors) return this;
    return ChatColors(
      all: ChatChipColors.lerp(all, other.all, t),
      unread: ChatChipColors.lerp(unread, other.unread, t),
      groups: ChatChipColors.lerp(groups, other.groups, t),
      chipBorderWidth:
          chipBorderWidth + (other.chipBorderWidth - chipBorderWidth) * t,
    );
  }
}

/// `Theme.of(context).chatColors` (the light / dark set by brightness if a
/// theme lacks the extension).
extension ChatColorsX on ThemeData {
  ChatColors get chatColors =>
      extension<ChatColors>() ??
      (brightness == Brightness.dark ? ChatColors.dark : ChatColors.light);
}
