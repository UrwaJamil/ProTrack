import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_leave_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_meeting_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_notification_repository.dart';
import 'package:team_project_manager/features/leave/data/leave_repository.dart';
import 'package:team_project_manager/features/leave/data/leave_request.dart';
import 'package:team_project_manager/features/leave/data/leave_type.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_repository.dart';
import 'package:team_project_manager/features/meetings/presentation/meet_tab_screen.dart';
import 'package:team_project_manager/features/meetings/presentation/meeting_routes.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/projects/data/project.dart';
import 'package:team_project_manager/features/projects/data/project_repository.dart';
import 'package:team_project_manager/features/tasks/data/task_repository.dart';

import '../support/fake_auth.dart';
import '../support/fake_projects.dart';
import '../support/fake_tasks.dart';
import '../support/people.dart';
import '../support/project_fixtures.dart';

/// "Now" in these tests: Tue, 17 Nov 2026, 14:30.
final meetingTestNow = DateTime(2026, 11, 17, 14, 30);

/// A meeting in project `abcd1234`, organized by `admin`, with `member1`
/// invited, unless told otherwise.
Meeting testMeeting({
  String id = 'mt1',
  String title = 'Sprint review',
  DateTime? start,
  int minutes = 60,
  String organizer = 'admin',
  List<String> invited = const ['member1'],
  Map<String, Rsvp> rsvp = const {},
  MeetingStatus status = MeetingStatus.scheduled,
  String agenda = '',
  String? link,
  String? location,
}) {
  final s = start ?? DateTime(2026, 11, 17, 15);
  return Meeting(
    id: id,
    title: title,
    agenda: agenda,
    projectId: 'abcd1234',
    organizerId: organizer,
    startAt: s,
    endAt: s.add(Duration(minutes: minutes)),
    link: link,
    location: location,
    participantIds: [organizer, ...invited],
    rsvp: rsvp,
    status: status,
    scheduleVersion: 0,
    createdAt: DateTime(2026, 11, 1),
  );
}

/// Approved leave for [uid] covering [day].
LeaveRequest approvedLeave(String uid, DateTime day) => LeaveRequest(
  id: 'leave-$uid',
  userId: uid,
  type: LeaveType.casual,
  fromDate: day,
  toDate: day,
  halfDay: false,
  reason: '',
  workingDays: 1,
  status: LeaveStatus.approved,
  approverIds: const ['admin'],
  createdAt: DateTime(2026, 11, 1),
);

typedef MeetingTestApp = ({
  PreviewMeetingRepository repo,
  PreviewNotificationRepository notices,
  GoRouter router,
});

/// Pumps the meeting routes behind [home] (a stand-in page by default),
/// then pushes [location] if given (so `pop` has somewhere to go), at
/// phone width.
Future<MeetingTestApp> pumpMeetings(
  WidgetTester tester, {
  required String uid,
  String? location,
  Widget? home,
  List<Meeting> meetings = const [],
  List<Project>? projects,
  List<LeaveRequest> leave = const [],
  Size size = const Size(390, 1400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final projectList = projects ?? [testProject()];
  final byId = {for (final p in projectList) p.id: p};
  final notices = PreviewNotificationRepository();
  final repo = PreviewMeetingRepository(
    projectOf: (id) => byId[id],
    currentUid: () => uid,
    meetings: meetings,
    sink: notices,
  );
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: home ?? const Text('Home')),
      ),
      // The Meet tabs (in the app they're shell branches).
      for (final path in ['/leader/meet', '/member/meet'])
        GoRoute(path: path, builder: (_, _) => const MeetTabScreen()),
      ...meetingRoutes(),
    ],
  );
  final users = testUsers();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...fakeAuthOverrides(users: users),
        meetingRepositoryProvider.overrideWithValue(repo),
        projectRepositoryProvider.overrideWithValue(
          FakeProjectRepository(projectList),
        ),
        taskRepositoryProvider.overrideWithValue(FakeTaskRepository()),
        leaveRepositoryProvider.overrideWithValue(
          PreviewLeaveRepository(requests: leave),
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
  if (location != null) router.push(location);
  await tester.pumpAndSettle();
  return (repo: repo, notices: notices, router: router);
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
