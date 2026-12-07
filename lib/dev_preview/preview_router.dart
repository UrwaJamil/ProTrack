import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/choose_role_screen.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/chat/presentation/chat_routes.dart';
import '../features/common/notifications_screen.dart';
import '../features/common/splash_screen.dart';
import '../features/leader/screens/analytics_screen.dart';
import '../features/leader/screens/calendar_screen.dart';
import '../features/leader/screens/chat_screen.dart';
import '../features/home/presentation/home_routes.dart';
import '../features/leader/screens/team_members_screen.dart';
import '../features/leave/presentation/leave_detail_screen.dart';
import '../features/leave/presentation/leave_request_form_screen.dart';
import '../features/meetings/presentation/meet_tab_screen.dart';
import '../features/meetings/presentation/meeting_call_screen.dart';
import '../features/meetings/presentation/meeting_routes.dart';
import '../features/member/screens/project_chat_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/profile/presentation/settings_routes.dart';
import '../features/projects/presentation/project_detail_screen.dart';
import '../features/projects/presentation/project_form_screen.dart';
import '../features/projects/presentation/projects_overview_screen.dart';
import '../features/tasks/presentation/my_tasks_screen.dart';
import '../features/tasks/presentation/need_help_screen.dart';
import '../features/tasks/presentation/task_activity_screen.dart';
import '../features/tasks/presentation/task_detail_screen.dart';
import '../features/tasks/presentation/task_form_screen.dart';
import '../features/team/presentation/member_profile_screen.dart';
import '../navigation/leader_shell.dart';
import '../navigation/member_shell.dart';
import '../features/meetings/application/meeting_call_providers.dart';
import '../features/meetings/application/meeting_records_providers.dart';
import '../features/meetings/data/meeting_recording_controller.dart';
import '../features/meetings/data/meeting_room_controller.dart';
import '../features/meetings/data/recorder_client.dart';
import '../features/meetings/presentation/meeting_record_screen.dart';
import 'fakes/fake_meeting_room_controller.dart';
import 'fakes/preview_recorder_server.dart';
import 'mock/mock_call.dart';
import 'mock/mock_meetings.dart';
import 'mock/mock_people.dart';
import 'preview_home_screen.dart';

const previewHomePath = '/';

/// The preview's own router: the real app's paths and screens (mirrors
/// `lib/routing/app_router.dart`, so in-screen navigation keeps working)
/// plus the screen list at `/`, and **no auth redirect**.
///
/// When a phase adds a route to `app_router.dart`, add it here too; the
/// smoke test in `test/dev_preview/` opens every catalog entry.
final previewRouterProvider = Provider<GoRouter>(
  (ref) => GoRouter(
    initialLocation: previewHomePath,
    routes: [
      GoRoute(
        path: previewHomePath,
        builder: (context, state) => const PreviewHomeScreen(),
      ),
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => ForgotPasswordScreen(
          initialEmail: state.extra is String ? state.extra! as String : null,
        ),
      ),
      GoRoute(
        path: '/choose-role',
        builder: (context, state) => const ChooseRoleScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      // Phase 13 (same as app_router.dart).
      ...meetingRoutes(),
      // Preview only: the call screen already joined (`call`), with the
      // participants sheet open (`participants`), the host recording
      // (`recording`), recording not set up (`record-unset`), the
      // recorder laptop unreachable (`record-offline`), or a participant
      // told the host is recording (`recorded`), on the fake room.
      GoRoute(
        path: '/preview/call/:meetingId/:stage',
        builder: (context, state) => _previewCall(
          state.pathParameters['meetingId']!,
          state.pathParameters['stage']!,
        ),
      ),
      // Preview only: a meeting record with the recorder laptop offline.
      GoRoute(
        path: '/preview/record-offline/:meetingId',
        builder: (context, state) => ProviderScope(
          overrides: [
            recorderReachableProvider.overrideWith((ref) async => false),
            recorderClientProvider.overrideWithValue(_offlineRecorder()),
          ],
          child: MeetingRecordScreen(
            meetingId: state.pathParameters['meetingId']!,
          ),
        ),
      ),
      // Chat v1 (same as app_router.dart).
      ...chatRoutes(),
      // Settings (same as app_router.dart).
      ...settingsRoutes(),
      GoRoute(
        path: '/leader/analytics',
        builder: (context, state) => const AnalyticsScreen(),
      ),
      // Home: Leave screens + Completed projects (same as app_router.dart;
      // before '/…/projects/:projectId').
      ...homeRoutes(),
      // Phase 6 (same as app_router.dart).
      GoRoute(
        path: '/member/leave/new',
        builder: (context, state) => const LeaveRequestFormScreen(),
      ),
      GoRoute(
        path: '/member/leave/:leaveId',
        builder: (context, state) =>
            LeaveDetailScreen(leaveId: state.pathParameters['leaveId']!),
      ),
      // Team is no longer a tab: pushed from the Admin's Profile tab.
      GoRoute(
        path: '/leader/team',
        builder: (context, state) => const TeamMembersScreen(),
      ),
      GoRoute(
        path: '/leader/team/:uid',
        builder: (context, state) =>
            MemberProfileScreen(uid: state.pathParameters['uid']!),
      ),
      GoRoute(
        path: '/leader/projects/new',
        builder: (context, state) => const ProjectFormScreen(),
      ),
      GoRoute(
        path: '/leader/projects/:projectId',
        builder: (context, state) => ProjectDetailScreen(
          projectId: state.pathParameters['projectId']!,
          adminView: true,
        ),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (context, state) => ProjectFormScreen(
              projectId: state.pathParameters['projectId']!,
            ),
          ),
          GoRoute(
            path: 'tasks/new',
            builder: (context, state) =>
                TaskFormScreen(projectId: state.pathParameters['projectId']!),
          ),
          GoRoute(
            path: 'tasks/:taskId',
            builder: (context, state) => TaskDetailScreen(
              projectId: state.pathParameters['projectId']!,
              taskId: state.pathParameters['taskId']!,
            ),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (context, state) => TaskFormScreen(
                  projectId: state.pathParameters['projectId']!,
                  taskId: state.pathParameters['taskId']!,
                ),
              ),
              ..._taskActivityRoutes(),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/member/projects/:projectId',
        builder: (context, state) =>
            ProjectDetailScreen(projectId: state.pathParameters['projectId']!),
        routes: [
          GoRoute(
            path: 'tasks/:taskId',
            builder: (context, state) => TaskDetailScreen(
              projectId: state.pathParameters['projectId']!,
              taskId: state.pathParameters['taskId']!,
            ),
            routes: _taskActivityRoutes(),
          ),
          GoRoute(
            path: 'chat',
            builder: (context, state) => ProjectChatScreen(
              projectId: state.pathParameters['projectId']!,
            ),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            LeaderShell(navigationShell: navigationShell),
        branches: [
          _tab(
            '/leader/projects',
            const ProjectsOverviewScreen(adminView: true),
          ),
          _tab('/leader/calendar', const CalendarScreen()),
          _tab('/leader/chat', const ChatScreen()),
          _tab('/leader/meet', const MeetTabScreen()),
          _tab('/leader/profile', const ProfileScreen()),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MemberShell(navigationShell: navigationShell),
        branches: [
          _tab(
            '/member/projects',
            const ProjectsOverviewScreen(adminView: false),
          ),
          _tab('/member/tasks', const MyTasksScreen()),
          _tab('/member/chat', const ChatScreen()),
          _tab('/member/meet', const MeetTabScreen()),
          _tab('/member/profile', const ProfileScreen()),
        ],
      ),
    ],
  ),
);

StatefulShellBranch _tab(String path, Widget screen) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (context, state) => screen)],
);

/// Phase 4: Comments / History and Need Help under a task, on both
/// dashboards (same as `app_router.dart`).
List<GoRoute> _taskActivityRoutes() => [
  GoRoute(
    path: 'activity',
    builder: (context, state) => TaskActivityScreen(
      projectId: state.pathParameters['projectId']!,
      taskId: state.pathParameters['taskId']!,
    ),
  ),
  GoRoute(
    path: 'help',
    builder: (context, state) => NeedHelpScreen(
      projectId: state.pathParameters['projectId']!,
      taskId: state.pathParameters['taskId']!,
    ),
  ),
];

/// A recorder client whose laptop never answers.
RecorderClient _offlineRecorder() => RecorderClient(
  baseUri: Uri.parse(MockCall.config.recorderUrl),
  client: OfflineHttpClient(),
  idToken: () async => 'preview',
);

Widget _previewCall(String meetingId, String stage) {
  final screen = MeetingCallScreen(
    meetingId: meetingId,
    autoJoin: true,
    openParticipants: stage == 'participants',
    autoRecord: stage == 'recording',
  );
  return switch (stage) {
    'record-unset' => ProviderScope(
      overrides: [
        meetingRecordingControllerFactoryProvider.overrideWithValue(
          () => RecorderMeetingRecordingController(client: null),
        ),
      ],
      child: screen,
    ),
    'record-offline' => ProviderScope(
      overrides: [
        meetingRecordingControllerFactoryProvider.overrideWithValue(
          () => RecorderMeetingRecordingController(client: _offlineRecorder()),
        ),
      ],
      child: screen,
    ),
    'recorded' => ProviderScope(
      overrides: [
        meetingRoomControllerFactoryProvider.overrideWithValue(
          () => FakeMeetingRoomController(
            others: MockCall.others,
            signalsAfterConnect: [
              CallSignal(
                CallSignalType.recordingStarted,
                from: MockMeetings.all
                    .firstWhere((m) => m.id == meetingId)
                    .organizerId,
                data: {
                  'by': MockPeople.all
                      .firstWhere((u) => u.uid == MockPeople.tariq)
                      .name,
                  'elapsedSec': 95,
                },
              ),
            ],
          ),
        ),
      ],
      child: screen,
    ),
    _ => screen,
  };
}
