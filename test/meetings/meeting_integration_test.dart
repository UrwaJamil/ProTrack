import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_leave_repository.dart';
import 'package:team_project_manager/features/leader/screens/calendar_screen.dart';
import 'package:team_project_manager/features/leave/data/leave_repository.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_repository.dart';
import 'package:team_project_manager/features/meetings/presentation/meeting_routes.dart';
import 'package:team_project_manager/features/meetings/presentation/widgets/calendar_meetings.dart';
import 'package:team_project_manager/features/notifications/application/notification_center_providers.dart';
import 'package:team_project_manager/features/notifications/data/app_notification.dart';
import 'package:team_project_manager/features/notifications/presentation/widgets/notification_tile.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/projects/data/project_repository.dart';
import 'package:team_project_manager/features/projects/presentation/projects_overview_screen.dart';
import 'package:team_project_manager/features/tasks/data/task_repository.dart';
import 'package:team_project_manager/features/tasks/presentation/my_tasks_screen.dart';

import '../support/fake_meetings.dart';
import '../support/fake_projects.dart';
import '../support/fake_tasks.dart';
import '../support/people.dart';
import '../support/project_fixtures.dart';
import '../support/task_fixtures.dart';
import 'meeting_test_harness.dart';

/// Screens outside the meetings feature that show meetings: the Admin
/// Calendar (markers, day panel; no meetings card, which the Meet tab
/// replaced, nor on My Tasks / Home) and the notification center's routing
/// for the three meeting types.
Future<void> _pump(
  WidgetTester tester, {
  required String uid,
  required Widget home,
  required List<Meeting> meetings,
  Object? projectsLoadError,
}) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final project = testProject();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: home),
      ),
      ...meetingRoutes(),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        projectRepositoryProvider.overrideWithValue(
          FakeProjectRepository([project])..loadError = projectsLoadError,
        ),
        taskRepositoryProvider.overrideWithValue(
          FakeTaskRepository([testTask(deadline: DateTime(2026, 11, 18))]),
        ),
        userRepositoryProvider.overrideWithValue(testUsers()),
        leaveRepositoryProvider.overrideWithValue(PreviewLeaveRepository()),
        meetingRepositoryProvider.overrideWithValue(
          fakeMeetings(meetings: meetings, projects: [project], uid: uid),
        ),
        currentUidProvider.overrideWithValue(uid),
        todayProvider.overrideWithValue(meetingTestNow),
      ],
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Key _meetingMarker(DateTime day) =>
    ValueKey('meeting-${day.toIso8601String()}');

void main() {
  final meetings = [
    testMeeting(
      id: 'today',
      title: 'Stand-up',
      start: DateTime(2026, 11, 17, 15),
    ),
    testMeeting(
      id: 'fri',
      title: 'Planning',
      start: DateTime(2026, 11, 20, 10),
    ),
  ];

  group('Admin Calendar', () {
    testWidgets('meeting days get a square marker, separate from task dots', (
      tester,
    ) async {
      await _pump(
        tester,
        uid: 'admin',
        home: const CalendarScreen(),
        meetings: meetings,
      );
      expect(
        find.byKey(_meetingMarker(DateTime(2026, 11, 17))),
        findsOneWidget,
      );
      expect(
        find.byKey(_meetingMarker(DateTime(2026, 11, 20))),
        findsOneWidget,
      );
      // Nov 18 has a task due but no meeting: dot only.
      expect(find.byKey(_meetingMarker(DateTime(2026, 11, 18))), findsNothing);
      expect(
        find.byKey(
          ValueKey('dot-due-${DateTime(2026, 11, 18).toIso8601String()}'),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Friday, Nov 20.*has a meeting')),
        findsOneWidget,
      );
    });

    testWidgets('the selected day lists its meetings above tasks; tap opens', (
      tester,
    ) async {
      await _pump(
        tester,
        uid: 'admin',
        home: const CalendarScreen(),
        meetings: meetings,
      );
      expect(find.text('Meetings on selected day'), findsOneWidget);
      expect(find.text('Stand-up'), findsOneWidget);
      // Start time only; no end time. (The Meetings card on top shows
      // the time too, so look inside the day list's tile.)
      expect(
        find.descendant(
          of: find.byType(CalendarMeetingTile),
          matching: find.textContaining('3:00 PM'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('4:00 PM'), findsNothing);
      final meetingsY = tester
          .getTopLeft(find.text('Meetings on selected day'))
          .dy;
      final tasksY = tester.getTopLeft(find.text('Tasks on selected day')).dy;
      expect(meetingsY, lessThan(tasksY));

      await tester.tap(find.text('Stand-up'));
      await tester.pumpAndSettle();
      expect(find.text('Meeting'), findsOneWidget);
      expect(find.text('Cancel meeting'), findsOneWidget);
    });

    testWidgets('no Meetings card or bar any more (meetings: the Meet tab)', (
      tester,
    ) async {
      await _pump(
        tester,
        uid: 'admin',
        home: const CalendarScreen(),
        meetings: meetings,
      );
      expect(find.text('All meetings'), findsNothing);
      expect(find.text('Schedule a meeting'), findsNothing);
      expect(find.text('Stand-up · Today 3:00 PM'), findsNothing);
      // The month is the first thing on the Calendar again.
      expect(find.text('November 2026'), findsOneWidget);
    });
  });

  // The next-meeting card is gone: meetings have their own Meet tab.
  group('no next-meeting card', () {
    testWidgets('not on My Tasks (with tasks or without)', (tester) async {
      await _pump(
        tester,
        uid: 'member1',
        home: const MyTasksScreen(),
        meetings: meetings,
      );
      expect(find.text('Stand-up · Today 3:00 PM'), findsNothing);
      expect(find.text('Meetings'), findsNothing);
      await _pump(
        tester,
        uid: 'member2',
        home: const MyTasksScreen(),
        meetings: meetings,
      );
      expect(find.text('No tasks yet'), findsOneWidget);
      expect(find.text('No upcoming meetings'), findsNothing);
    });

    for (final admin in [false, true]) {
      testWidgets('not on Home (${admin ? 'Admin' : 'Member'})', (
        tester,
      ) async {
        await _pump(
          tester,
          uid: admin ? 'admin' : 'member1',
          home: ProjectsOverviewScreen(adminView: admin),
          meetings: meetings,
        );
        expect(find.text('Mobile App Redesign'), findsWidgets);
        expect(find.text('Stand-up · Today 3:00 PM'), findsNothing);
      });
    }
  });

  group('notification center', () {
    AppNotification? parse(String type, {String? meetingId}) =>
        AppNotification.tryParse('n1', {
          'userId': 'member1',
          'senderId': 'admin',
          'type': type,
          'projectId': 'p1',
          'meetingId': ?meetingId,
          'message': 'm',
          'read': false,
        });

    test('meeting notices open the meeting on your dashboard', () {
      for (final type in ['meeting_scheduled', 'meeting_updated']) {
        final n = parse(type, meetingId: 'mt1')!;
        expect(n.meetingId, 'mt1');
        expect(notificationTarget(n, UserRole.member), '/member/meetings/mt1');
        expect(notificationTarget(n, UserRole.leader), '/leader/meetings/mt1');
      }
      expect(
        notificationTarget(parse('meeting_updated')!, UserRole.member),
        isNull,
      );
    });

    test('a cancelled notice opens nothing (the meeting was deleted)', () {
      final n = parse('meeting_cancelled', meetingId: 'mt1')!;
      expect(notificationTarget(n, UserRole.member), isNull);
      expect(notificationTarget(n, UserRole.leader), isNull);
    });

    test('each meeting type has its own icon', () {
      final icons = {
        notificationIcon(NotificationType.meetingScheduled),
        notificationIcon(NotificationType.meetingUpdated),
        notificationIcon(NotificationType.meetingCancelled),
      };
      expect(icons, hasLength(3));
    });

    test('existing types are unchanged', () {
      final n = AppNotification.tryParse('n2', {
        'userId': 'member1',
        'type': 'comment_added',
        'projectId': 'p1',
        'taskId': 't1',
        'message': 'm',
      })!;
      expect(n.meetingId, isNull);
      expect(
        notificationTarget(n, UserRole.member),
        '/member/projects/p1/tasks/t1/activity',
      );
    });
  });
}
