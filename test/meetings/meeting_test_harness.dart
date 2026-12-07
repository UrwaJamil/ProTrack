import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/core/utils/screen_awake.dart';
import 'package:team_project_manager/dev_preview/fakes/fake_meeting_room_controller.dart';

import 'package:team_project_manager/dev_preview/fakes/preview_meeting_record_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_meeting_recording_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_recorder_server.dart';
import 'package:team_project_manager/features/meetings/application/meeting_records_providers.dart';
import 'package:team_project_manager/features/meetings/data/meeting_recording.dart';
import 'package:team_project_manager/features/meetings/data/meeting_recording_repository.dart';
import 'package:team_project_manager/features/meetings/data/recording_player.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_leave_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_meeting_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_notification_repository.dart';
import 'package:team_project_manager/features/leave/data/leave_repository.dart';
import 'package:team_project_manager/features/leave/data/leave_request.dart';
import 'package:team_project_manager/features/leave/data/leave_type.dart';
import 'package:team_project_manager/features/meetings/application/meeting_call_providers.dart';
import 'package:team_project_manager/features/meetings/data/livekit_config.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_record_repository.dart';
import 'package:team_project_manager/features/meetings/data/meeting_room_controller.dart';
import 'package:team_project_manager/features/meetings/data/meeting_token_provider.dart';
import 'package:team_project_manager/features/meetings/data/meeting_repository.dart';
import 'package:team_project_manager/features/meetings/data/meeting_recording_controller.dart';
import 'package:team_project_manager/features/meetings/presentation/meet_tab_screen.dart';
import 'package:team_project_manager/features/meetings/presentation/meeting_routes.dart';
import 'package:team_project_manager/features/notifications/data/notification_repository.dart';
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
  bool inApp = false,
  DateTime? startedAt,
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
    inApp: inApp,
    startedAt: startedAt,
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
  PreviewRecorderServer recorder,
  PreviewMeetingRecordingRepository recordings,
  PreviewRecordingFileSaver saver,
});

/// The test ID token of [uid] (the fake recorder "verifies" it).
String testIdToken(String uid) => 'id:$uid';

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
  LiveKitConfig liveKit = testLiveKitConfig,
  MeetingRoomController Function()? room,
  ThemeData? theme,
  Map<String, Map<String, dynamic>> seedNotices = const {},
  double textScale = 1,
  MeetingRecordingController Function()? recording,
  MeetingRecordRepository? records,
  List<MeetingRecording> recordingDocs = const [],
  void Function(PreviewRecorderServer recorder)? setUpRecorder,
  RecordingPlayer Function()? player,
  List<RouteBase> extraRoutes = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final projectList = projects ?? [testProject()];
  final byId = {for (final p in projectList) p.id: p};
  final notices = PreviewNotificationRepository(seedNotices);
  final repo = PreviewMeetingRepository(
    projectOf: (id) => byId[id],
    currentUid: () => uid,
    meetings: meetings,
    sink: notices,
    now: () => meetingTestNow,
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
      ...extraRoutes,
    ],
  );
  final byMeeting = {for (final m in meetings) m.id: m};
  final users = testUsers();
  bool isAdmin(String id) => {'admin', 'admin2'}.contains(id);
  final recordings = PreviewMeetingRecordingRepository(
    isAdmin: isAdmin,
    recordings: recordingDocs,
  );
  final recorder = PreviewRecorderServer(
    recordings: recordings,
    meetingOf: (id) => byMeeting[id],
    isAdmin: isAdmin,
    uidOfToken: (t) => t.startsWith('id:') ? t.substring(3) : null,
    now: () => meetingTestNow,
  );
  setUpRecorder?.call(recorder);
  final saver = PreviewRecordingFileSaver();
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
        liveKitConfigProvider.overrideWithValue(liveKit),
        meetingTokenProvider.overrideWithValue(const FakeTokenProvider()),
        meetingRoomControllerFactoryProvider.overrideWithValue(
          room ?? FakeMeetingRoomController.new,
        ),
        screenAwakeProvider.overrideWithValue(const NoScreenAwake()),
        if (recording != null)
          meetingRecordingControllerFactoryProvider.overrideWithValue(
            recording,
          ),
        meetingRecordingRepositoryProvider.overrideWithValue(recordings),
        recorderHttpClientProvider.overrideWithValue(recorder),
        recorderIdTokenProvider.overrideWithValue(() async => testIdToken(uid)),
        recordingPlayerFactoryProvider.overrideWithValue(
          player ?? PreviewRecordingPlayer.new,
        ),
        recordingFileSaverProvider.overrideWithValue(saver),
        meetingRecordRepositoryProvider.overrideWithValue(
          records ??
              PreviewMeetingRecordRepository(
                currentUid: () => uid,
                meetingOf: (id) => byMeeting[id],
                isAdmin: {'admin', 'admin2'}.contains,
                now: () => meetingTestNow,
              ),
        ),
        notificationRepositoryProvider.overrideWithValue(notices),
      ],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.lightTheme,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  if (location != null) router.push(location);
  await tester.pumpAndSettle();
  return (
    repo: repo,
    notices: notices,
    router: router,
    recorder: recorder,
    recordings: recordings,
    saver: saver,
  );
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Dummy settings (never real ones) so Join / Start are enabled; the
/// recorder URL points at the in-memory [PreviewRecorderServer].
const testLiveKitConfig = LiveKitConfig(
  url: 'wss://test.invalid',
  apiKey: 'test-key',
  apiSecret: 'test-secret-test-secret-test-secret',
  recorderUrl: 'http://recorder.test:8082',
);

/// A fixed token per room and person; the fake room ignores it.
class FakeTokenProvider implements MeetingTokenProvider {
  const FakeTokenProvider();

  @override
  Future<String> tokenFor({
    required String roomName,
    required String identity,
    required String displayName,
  }) async => 'token:$roomName:$identity';
}

/// The screen stays awake without touching a platform channel.
class NoScreenAwake implements ScreenAwake {
  const NoScreenAwake();

  @override
  Future<void> enable() async {}

  @override
  Future<void> disable() async {}
}
