import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/presentation/meet_tab_screen.dart';
import 'package:team_project_manager/features/projects/data/project.dart';
import 'package:team_project_manager/navigation/adaptive_shell.dart';

import '../support/project_fixtures.dart';
import 'meeting_test_harness.dart';

// Regression: the Admin's "New" speed-dial vanished when the Admin led no
// ACTIVE project (all completed / archived / deleted). It now depends on
// the Admin role only.

const _tabs = [
  NavDestinationSpec(
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    label: 'Home',
  ),
  NavDestinationSpec(
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month,
    label: 'Calendar',
  ),
  NavDestinationSpec(
    icon: Icons.chat_bubble_outline,
    selectedIcon: Icons.chat_bubble,
    label: 'Chat',
  ),
  NavDestinationSpec(
    icon: Icons.videocam_outlined,
    selectedIcon: Icons.videocam,
    label: 'Meet',
  ),
  NavDestinationSpec(
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    label: 'Profile',
  ),
];

/// The Meet tab inside the real phone shell (bottom navigation bar).
Widget _shell() => AdaptiveShell(
  appBar: AppBar(title: const Text('ProTrack')),
  destinations: _tabs,
  selectedIndex: 3,
  onDestinationSelected: (_) {},
  body: const MeetTabScreen(),
);

final _past = testMeeting(
  id: 'past1',
  title: 'Old retro',
  start: meetingTestNow.subtract(const Duration(days: 2)),
);
final _upcoming = testMeeting(
  id: 'up1',
  title: 'Planning',
  start: meetingTestNow.add(const Duration(days: 1)),
);

Finder get _newButton => find.byKey(const ValueKey('meet-new'));

Future<void> _pump(
  WidgetTester tester, {
  String uid = 'admin',
  List<Project>? projects,
  List<Meeting> meetings = const [],
  Size size = const Size(390, 900),
  double textScale = 1,
  ThemeData? theme,
}) => pumpMeetings(
  tester,
  uid: uid,
  home: _shell(),
  projects: projects,
  meetings: meetings,
  size: size,
  textScale: textScale,
  theme: theme,
);

/// The New button sits fully above the bottom navigation bar.
void _expectAboveNav(WidgetTester tester) {
  final fab = tester.getRect(_newButton);
  final nav = tester.getRect(find.byType(NavigationBar));
  expect(fab.bottom, lessThanOrEqualTo(nav.top));
  expect(fab.right, greaterThan(nav.width / 2), reason: 'bottom-right');
}

void main() {
  testWidgets('Admin: New on Upcoming, above the bottom nav', (tester) async {
    await _pump(tester, meetings: [_upcoming, _past]);
    expect(find.text('Upcoming (1)'), findsOneWidget);
    expect(_newButton, findsOneWidget);
    expect(find.text('New'), findsOneWidget);
    _expectAboveNav(tester);
  });

  testWidgets('Admin: New stays on the Past tab', (tester) async {
    await _pump(tester, meetings: [_upcoming, _past]);
    await tester.tap(find.text('Past (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Old retro'), findsOneWidget);
    expect(_newButton, findsOneWidget);
    _expectAboveNav(tester);
  });

  testWidgets('Admin with no meetings: New on the empty state', (tester) async {
    await _pump(tester);
    expect(find.text('Upcoming (0)'), findsOneWidget);
    expect(_newButton, findsOneWidget);
  });

  testWidgets('Admin leading no active project (completed / archived): New '
      'still shows; Schedule explains there is no project', (tester) async {
    await _pump(
      tester,
      meetings: [_past],
      projects: [
        testProject(status: ProjectStatus.archived),
        testProject(id: 'done1234').withStatus(
          ProjectStatus.completed,
          completedAt: DateTime(2026, 11, 1),
        ),
      ],
    );
    expect(find.text('Upcoming (0)'), findsOneWidget);
    expect(find.text('Past (1)'), findsOneWidget);
    expect(_newButton, findsOneWidget);
    await tester.tap(_newButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('meet-schedule')));
    await tester.pumpAndSettle();
    expect(find.text('No projects you lead'), findsOneWidget);
  });

  testWidgets('tap opens both options', (tester) async {
    await _pump(tester, meetings: [_upcoming]);
    await tester.tap(_newButton);
    await tester.pumpAndSettle();
    expect(find.text('Start instant meeting'), findsOneWidget);
    expect(find.text('Schedule meeting'), findsOneWidget);
  });

  testWidgets('a Member never sees it', (tester) async {
    await _pump(tester, uid: 'member1', meetings: [_upcoming, _past]);
    expect(_newButton, findsNothing);
    expect(find.text('New'), findsNothing);
  });

  for (final dark in [false, true]) {
    testWidgets('320 px, text scale 1.3${dark ? ' (dark)' : ''}: visible, '
        'above the nav, no overflow, list padded past it', (tester) async {
      await _pump(
        tester,
        meetings: [_upcoming, _past],
        size: const Size(320, 700),
        textScale: 1.3,
        theme: dark ? AppTheme.darkTheme : null,
      );
      expect(tester.takeException(), isNull);
      expect(_newButton, findsOneWidget);
      _expectAboveNav(tester);
      // The list ends with room for the button: scrolled to the bottom, the
      // last card sits above it.
      final list = tester.widget<ListView>(
        find.descendant(
          of: find.byType(MeetTabScreen),
          matching: find.byType(ListView),
        ),
      );
      final pad = (list.padding! as EdgeInsets).bottom;
      expect(pad, greaterThanOrEqualTo(tester.getSize(_newButton).height + 16));
      await tester.tap(_newButton);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Start instant meeting'), findsOneWidget);
    });
  }
}
