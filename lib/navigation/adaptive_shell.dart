import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/responsive.dart';

class NavDestinationSpec {
  const NavDestinationSpec({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// A dashboard shell that shows a sidebar (NavigationRail) on wide/web
/// windows and a bottom navigation bar on narrow/mobile windows, sharing a
/// single list of destinations and selection callback between both.
class AdaptiveShell extends StatelessWidget {
  const AdaptiveShell({
    super.key,
    required this.appBar,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    this.dotIndexes = const {},
  });

  final PreferredSizeWidget appBar;
  final List<NavDestinationSpec> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;

  /// Destinations whose icon shows a small unread dot (e.g. Chat).
  final Set<int> dotIndexes;

  /// The same small dot as the bell's unread Badge in ProTrackAppBar.
  /// Dark mode: coral (`HomeColors.navDot`); light: the Badge default.
  static Widget _dot(IconData icon, bool show, [Color? color]) => Badge(
    isLabelVisible: show,
    smallSize: 8,
    backgroundColor: color,
    child: Icon(icon),
  );

  @override
  Widget build(BuildContext context) {
    final wide = isWideScreen(context);
    final appColors = Theme.of(context).appColors;
    final navDot = Theme.of(context).homeColors.navDot;

    if (wide) {
      return Scaffold(
        appBar: appBar,
        body: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                border: Border(
                  right: BorderSide(color: appColors.sidebarBorder),
                ),
              ),
              child: Theme(
                data: Theme.of(context)
                    .copyWith(hoverColor: appColors.sidebarHover),
                child: NavigationRail(
                  extended: MediaQuery.sizeOf(context).width >= 1100,
                  selectedIndex: selectedIndex,
                  onDestinationSelected: onDestinationSelected,
                  labelType: MediaQuery.sizeOf(context).width >= 1100
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.selected,
                  destinations: [
                    for (final (i, d) in destinations.indexed)
                      NavigationRailDestination(
                        icon: _dot(d.icon, dotIndexes.contains(i)),
                        selectedIcon: _dot(
                          d.selectedIcon,
                          dotIndexes.contains(i),
                        ),
                        label: Text(d.label),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: appBar,
      body: body,
      bottomNavigationBar: Theme(
        data: Theme.of(context).copyWith(hoverColor: appColors.sidebarHover),
        // Dark mode: a top hairline (none in light mode, as before).
        child: _TopHairline(
          color: Theme.of(context).homeColors.navTopBorder,
          child: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: onDestinationSelected,
            destinations: [
              for (final (i, d) in destinations.indexed)
                NavigationDestination(
                  icon: _dot(d.icon, dotIndexes.contains(i), navDot),
                  selectedIcon: _dot(
                    d.selectedIcon,
                    dotIndexes.contains(i),
                    navDot,
                  ),
                  label: d.label,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopHairline extends StatelessWidget {
  const _TopHairline({required this.color, required this.child});

  final Color? color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = color;
    if (c == null) return child;
    return DecoratedBox(
      key: const ValueKey('nav-top-hairline'),
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c)),
      ),
      child: child,
    );
  }
}
