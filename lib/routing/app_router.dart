import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/application/auth_controller.dart';
import '../features/auth/data/app_user.dart';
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
import '../features/meetings/presentation/meeting_routes.dart';
import '../features/member/screens/project_chat_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/profile/presentation/settings_routes.dart';
import '../features/projects/presentation/project_detail_screen.dart';
import '../features/projects/presentation/project_form_screen.dart';
import '../features/projects/presentation/projects_overview_screen.dart';
import '../features/search/presentation/search_paths.dart';
import '../features/tasks/presentation/my_tasks_screen.dart';
import '../features/tasks/presentation/need_help_screen.dart';
import '../features/tasks/presentation/task_activity_screen.dart';
import '../features/tasks/presentation/task_detail_screen.dart';
import '../features/tasks/presentation/task_form_screen.dart';
import '../features/team/presentation/member_profile_screen.dart';
import '../navigation/leader_shell.dart';
import '../navigation/member_shell.dart';
import 'router_refresh.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ref.watch(routerRefreshProvider);
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final target = authRedirect(auth, state.matchedLocation);
      authLog(
        'redirect: ${state.matchedLocation} -> ${target ?? '(stay)'} '
        '[status=${auth.status.name}, role=${auth.sessionRole?.value}]',
      );
      return target;
    },
    routes: [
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
      // Global Search, both roles (the app bar magnifier).
      searchRoute(),
      // Phase 13: Meetings on both dashboards.
      ...meetingRoutes(),
      // Chat v1: New chat + conversation on both dashboards.
      ...chatRoutes(),
      // Settings (Profile tab): Appearance, Change password, Monthly leave;
      // Admin-only Team members (all users).
      ...settingsRoutes(),
      GoRoute(
        path: '/leader/analytics',
        builder: (context, state) => const AnalyticsScreen(),
      ),
      // Home: Leave screens (no longer tabs) and Completed projects.
      // Before '/…/projects/:projectId' so "completed" isn't read as an id.
      ...homeRoutes(),
      // Phase 6. Before '/member/leave/:leaveId' so "new" isn't read as
      // an id.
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
      // Before '/leader/projects/:projectId' so "new" isn't read as an id.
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
          // Before 'tasks/:taskId' so "new" isn't read as an id.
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
  );
});

/// One bottom-nav / sidebar tab: a shell branch holding a single route.
StatefulShellBranch _tab(String path, Widget screen) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (context, state) => screen)],
);

/// Phase 4: Comments / History and Need Help under a task, on both
/// dashboards. What each screen allows comes from the project's `members`
/// map, never the route.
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

/// Pure auth gate behind [routerProvider]'s `redirect`; `null` means stay.
String? authRedirect(AuthState auth, String location) {
  final atSplash = location == '/splash';
  final atAuthScreen =
      location == '/login' ||
      location == '/register' ||
      location == '/forgot-password';
  final atChooseRole = location == '/choose-role';

  switch (auth.status) {
    // First Google sign-in: nothing else is reachable until a role is
    // picked (or the sign-up is cancelled).
    case AuthStatus.needsRole:
      return atChooseRole ? null : '/choose-role';

    // Signed-in-but-unresolved (or about to be signed out): hold on the
    // splash so no dashboard — or login — flashes in the meantime.
    case AuthStatus.loading:
    case AuthStatus.profileMissing:
      return atSplash ? null : '/splash';

    case AuthStatus.unauthenticated:
      return atAuthScreen ? null : '/login';

    case AuthStatus.authenticated:
      final home = switch (auth.sessionRole!) {
        UserRole.leader => '/leader/projects',
        UserRole.member => '/member/projects',
      };
      if (atAuthScreen || atSplash || atChooseRole) return home;
      if (auth.sessionRole == UserRole.leader &&
          location.startsWith('/member')) {
        return home;
      }
      if (auth.sessionRole == UserRole.member &&
          location.startsWith('/leader')) {
        return home;
      }
      return null;
  }
}
