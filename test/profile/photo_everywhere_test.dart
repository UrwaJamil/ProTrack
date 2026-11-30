import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/core/widgets/user_avatar.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_chat_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_leave_repository.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/features/chat/application/chat_providers.dart';
import 'package:team_project_manager/features/chat/data/chat_repository.dart';
import 'package:team_project_manager/features/chat/data/user_directory_repository.dart';
import 'package:team_project_manager/features/chat/presentation/chat_routes.dart';
import 'package:team_project_manager/features/leave/data/leave_repository.dart';
import 'package:team_project_manager/features/meetings/data/meeting_repository.dart';
import 'package:team_project_manager/features/projects/application/project_permissions.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/projects/data/project_repository.dart';
import 'package:team_project_manager/features/projects/presentation/widgets/assign_member_search.dart';
import 'package:team_project_manager/features/projects/presentation/widgets/team_members_section.dart';
import 'package:team_project_manager/features/tasks/data/task_repository.dart';
import 'package:team_project_manager/features/tasks/presentation/widgets/assignee_picker.dart';
import 'package:team_project_manager/features/tasks/presentation/widgets/task_info_card.dart';

import '../support/fake_chat.dart';
import '../support/fake_meetings.dart';
import '../support/fake_projects.dart';
import '../support/fake_tasks.dart';
import '../support/people.dart';
import '../support/project_fixtures.dart';
import '../support/task_fixtures.dart';

/// Mo Member (member1) uploaded a photo; nobody else has one. Each screen
/// that lists Mo must show his photo — so any photo found is his.
final _moPhoto = base64Encode(
  img.encodeJpg(img.Image(width: 160, height: 160), quality: 70),
);

Finder get _photo => find.byKey(const ValueKey('avatar-photo'));

/// The users collection, with a photo for the uids in [withPhoto].
UserRepository _users(Set<String> withPhoto) {
  final users = testUsers();
  for (final uid in withPhoto) {
    users.docs[uid]!['photoB64'] = _moPhoto;
  }
  return users;
}

Future<void> _pump(
  WidgetTester tester, {
  Widget? home,
  String? location,
  Set<String> withPhoto = const {'member1'},
}) async {
  tester.view.physicalSize = const Size(390, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  AvatarImageCache.clear();
  final project = testProject();
  final messages = [
    testMessage('g1', 'member1', 'Hello team', DateTime(2026, 11, 9, 9)),
    testMessage('g2', 'admin', 'Hi Mo', DateTime(2026, 11, 9, 9, 10)),
  ];
  final group = testGroup('grpDesign', 'Design Team', [
    'admin',
    'member1',
    'member2',
  ], messages);
  final directory = [
    for (final u in directoryPeople())
      withPhoto.contains(u.uid) ? u.copyWith(photoB64: _moPhoto) : u,
  ];
  final router = GoRouter(
    initialLocation: location ?? '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: SingleChildScrollView(child: home)),
      ),
      ...chatRoutes(),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userRepositoryProvider.overrideWithValue(_users(withPhoto)),
        currentUidProvider.overrideWithValue('admin'),
        projectRepositoryProvider.overrideWithValue(
          FakeProjectRepository([project]),
        ),
        taskRepositoryProvider.overrideWithValue(FakeTaskRepository()),
        leaveRepositoryProvider.overrideWithValue(PreviewLeaveRepository()),
        meetingRepositoryProvider.overrideWithValue(fakeMeetings()),
        chatRepositoryProvider.overrideWithValue(
          fakeChat(conversations: [group], messages: {group.id: messages}),
        ),
        userDirectoryRepositoryProvider.overrideWithValue(
          PreviewUserDirectory(directory),
        ),
        canCreateGroupsProvider.overrideWithValue(true),
        todayProvider.overrideWithValue(DateTime(2026, 11, 9, 10)),
      ],
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('group chats', () {
    testWidgets('members list', (tester) async {
      await _pump(tester, location: '/leader/chat/g/grpDesign/members');
      expect(find.text('Mo Member'), findsOneWidget);
      expect(_photo, findsOneWidget);
    });

    testWidgets('create-group picker', (tester) async {
      await _pump(tester, location: '/leader/chat/new-group');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('pick-member1')),
          matching: _photo,
        ),
        findsOneWidget,
      );
      expect(_photo, findsOneWidget);
    });

    testWidgets("the small avatar beside Mo's group messages", (tester) async {
      await _pump(tester, location: '/leader/chat/g/grpDesign');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('sender-avatar-member1')),
          matching: _photo,
        ),
        findsOneWidget,
      );
      // None beside my own message.
      expect(find.byKey(const ValueKey('sender-avatar-admin')), findsNothing);
    });
  });

  group('project screens', () {
    final project = testProject();

    testWidgets('project members list', (tester) async {
      await _pump(
        tester,
        home: TeamMembersSection(
          project: project,
          permissions: ProjectPermissions(project, 'admin'),
        ),
      );
      expect(find.text('Mo Member'), findsWidgets);
      expect(_photo, findsOneWidget);
    });

    testWidgets('add-member search', (tester) async {
      // Mo is already in the project (left out of the search), so here
      // the photo is Mia's, who isn't.
      await _pump(
        tester,
        home: AssignMemberSearch(project: project),
        withPhoto: const {'member2'},
      );
      await tester.enterText(find.byType(TextField), 'member2');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(find.text('Mia Member'), findsWidgets);
      expect(_photo, findsOneWidget);
    });

    testWidgets('task assignees (info card and picker)', (tester) async {
      final task = testTask(assignedTo: ['member1']);
      await _pump(tester, home: TaskInfoCard(task: task, overdue: false));
      expect(_photo, findsOneWidget);
      await _pump(
        tester,
        home: AssigneePicker(
          project: project,
          selected: const ['member1'],
          onChanged: (_) {},
        ),
      );
      expect(_photo, findsWidgets);
    });
  });
}
