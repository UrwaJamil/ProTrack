import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_chat_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_leave_repository.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/features/chat/data/chat_repository.dart';
import 'package:team_project_manager/features/leader/screens/chat_screen.dart';
import 'package:team_project_manager/features/leader/screens/team_members_screen.dart';
import 'package:team_project_manager/features/leave/data/leave_repository.dart';
import 'package:team_project_manager/features/meetings/data/meeting_repository.dart';
import 'package:team_project_manager/features/chat/data/user_directory_repository.dart';
import 'package:team_project_manager/features/profile/presentation/settings_routes.dart';
import 'package:team_project_manager/features/profile/presentation/widgets/settings_list.dart';
import 'package:team_project_manager/features/profile/presentation/widgets/settings_row.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/projects/data/project_repository.dart';
import 'package:team_project_manager/features/tasks/data/task_repository.dart';
import 'package:team_project_manager/navigation/adaptive_shell.dart';
import 'package:team_project_manager/navigation/leader_shell.dart';

import 'support/fake_chat.dart';
import 'support/fake_meetings.dart';
import 'support/fake_projects.dart';
import 'support/fake_tasks.dart';
import 'support/people.dart';
import 'support/project_fixtures.dart';
import 'support/task_fixtures.dart';

/// Admin nav after the 2026-11-28 follow-up: tabs Home, Calendar, Chat,
/// Meet, Profile; Chat is the chats list (Chat v1); Team is a pushed page
/// opened from the Profile tab's "Team members" row.
Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  Size? size,
  String? location,
}) async {
  tester.view.physicalSize = size ?? const Size(390, 884);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final router = GoRouter(
    initialLocation: location ?? '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: home),
      ),
      GoRoute(
        path: '/leader/team',
        builder: (_, _) => const TeamMembersScreen(),
      ),
      ...settingsRoutes(),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        projectRepositoryProvider.overrideWithValue(
          FakeProjectRepository([testProject()]),
        ),
        taskRepositoryProvider.overrideWithValue(
          FakeTaskRepository([testTask()]),
        ),
        userRepositoryProvider.overrideWithValue(testUsers()),
        leaveRepositoryProvider.overrideWithValue(PreviewLeaveRepository()),
        meetingRepositoryProvider.overrideWithValue(fakeMeetings()),
        chatRepositoryProvider.overrideWithValue(
          PreviewChatRepository(
            currentUid: () => 'admin',
            userExists: (_) => true,
          ),
        ),
        currentUidProvider.overrideWithValue('admin'),
        userDirectoryRepositoryProvider.overrideWithValue(
          PreviewUserDirectory(directoryPeople()),
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _shell(int index) => AdaptiveShell(
  appBar: AppBar(),
  destinations: leaderDestinations,
  selectedIndex: index,
  onDestinationSelected: (_) {},
  body: const SizedBox.shrink(),
);

void main() {
  testWidgets('bottom nav: Home, Calendar, Chat, Meet, Profile', (
    tester,
  ) async {
    await _pump(tester, _shell(2));
    final labels = tester
        .widgetList<NavigationDestination>(find.byType(NavigationDestination))
        .map((d) => d.label);
    expect(labels, ['Home', 'Calendar', 'Chat', 'Meet', 'Profile']);
    expect(find.text('Team'), findsNothing);
    // Chat selected: filled bubble; the outlined one is the inactive icon.
    final chat = tester
        .widgetList<NavigationDestination>(find.byType(NavigationDestination))
        .elementAt(2);
    // Icons sit in the unread-dot Badge (hidden here: no dot indexes).
    Icon iconOf(Widget w) => (w as Badge).child! as Icon;
    expect(iconOf(chat.icon).icon, Icons.chat_bubble_outline);
    expect(iconOf(chat.selectedIcon!).icon, Icons.chat_bubble);
    expect((chat.icon as Badge).isLabelVisible, isFalse);
  });

  testWidgets('the Chat tab shows a dot when asked', (tester) async {
    await _pump(
      tester,
      AdaptiveShell(
        appBar: AppBar(),
        destinations: leaderDestinations,
        selectedIndex: 0,
        onDestinationSelected: (_) {},
        body: const SizedBox.shrink(),
        dotIndexes: const {2},
      ),
    );
    final badges = tester
        .widgetList<NavigationDestination>(find.byType(NavigationDestination))
        .map((d) => (d.icon as Badge).isLabelVisible);
    expect(badges, [false, false, true, false, false]);
  });

  testWidgets('wide sidebar uses the same order and labels', (tester) async {
    await _pump(tester, _shell(0), size: const Size(1280, 900));
    final labels = tester
        .widget<NavigationRail>(find.byType(NavigationRail))
        .destinations
        .map((d) => (d.label as Text).data);
    expect(labels, ['Home', 'Calendar', 'Chat', 'Meet', 'Profile']);
  });

  testWidgets('Chat tab: "Chat" heading, chats list and a New chat button', (
    tester,
  ) async {
    await _pump(tester, const ChatScreen());
    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('No chats yet'), findsOneWidget);
    expect(find.byTooltip('New chat'), findsOneWidget);
    // No second app bar under the shell's shared one.
    expect(find.byType(AppBar), findsNothing);
  });

  testWidgets(
    'Settings › Team members opens the all-users list, with a back arrow',
    (tester) async {
      await _pump(
        tester,
        const SingleChildScrollView(child: SettingsList(isAdmin: true)),
      );
      expect(find.text('Team members'), findsOneWidget);
      // In "Your team", above "Insights" › Analytics & reports.
      expect(
        tester.getTopLeft(find.text('Team members')).dy,
        lessThan(tester.getTopLeft(find.text('Analytics & reports')).dy),
      );
      await tester.tap(find.text('Team members'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Team members'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('Search by name or email'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Analytics & reports'), findsOneWidget);
    },
  );

  testWidgets('the old /leader/team page still works (no longer linked)', (
    tester,
  ) async {
    await _pump(tester, const SizedBox.shrink(), location: '/leader/team');
    expect(find.widgetWithText(AppBar, 'Team members'), findsOneWidget);
    expect(find.text('Search team members…'), findsOneWidget);
  });

  testWidgets('Admin settings have no Meeting records row (recording was '
      'removed)', (tester) async {
    await _pump(
      tester,
      const SingleChildScrollView(child: SettingsList(isAdmin: true)),
    );
    expect(find.text('Team members'), findsOneWidget);
    expect(find.text('Meeting records'), findsNothing);
    expect(find.textContaining('recording'), findsNothing);
  });

  testWidgets('Member settings have no Team members row', (tester) async {
    await _pump(
      tester,
      const SingleChildScrollView(child: SettingsList(isAdmin: false)),
    );
    expect(find.text('Team members'), findsNothing);
    expect(find.text('Analytics & reports'), findsNothing);
    expect(find.text('Meeting records'), findsNothing);
    // Exactly: Appearance, Monthly leave (own), Change password, Sign out.
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Monthly leave'), findsOneWidget);
    expect(find.text('Your leave by month'), findsOneWidget);
    expect(find.text('Change password'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.byType(SettingsRow), findsNWidgets(4));
  });
}
