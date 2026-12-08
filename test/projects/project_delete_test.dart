import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_project_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_task_activity_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_task_repository.dart';
import 'package:team_project_manager/dev_preview/mock/mock_activity.dart';
import 'package:team_project_manager/dev_preview/mock/mock_people.dart';
import 'package:team_project_manager/dev_preview/mock/mock_projects.dart';
import 'package:team_project_manager/dev_preview/mock/mock_tasks.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_leave_repository.dart';
import 'package:team_project_manager/features/auth/application/session_role_provider.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/features/home/presentation/home_routes.dart';
import 'package:team_project_manager/features/leave/data/leave_repository.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/projects/data/project.dart';
import 'package:team_project_manager/features/projects/data/project_delete.dart';
import 'package:team_project_manager/features/projects/data/project_repository.dart';
import 'package:team_project_manager/features/projects/presentation/projects_overview_screen.dart';
import 'package:team_project_manager/features/projects/presentation/widgets/delete_project_dialog.dart';
import 'package:team_project_manager/features/tasks/data/task_repository.dart';
import 'package:team_project_manager/features/tasks/data/task_status.dart';
import 'package:team_project_manager/features/tasks/presentation/task_detail_screen.dart';

import '../support/fake_projects.dart';
import '../support/fake_tasks.dart';
import '../support/people.dart';
import '../support/project_fixtures.dart';
import '../support/task_fixtures.dart';

/// Records every batch; can fail the n-th batch once.
class _Store implements ProjectDeleteStore {
  _Store({required this.tasks});

  final Set<String> tasks;
  final int childrenPerTask = 2;
  final batches = <List<String>>[];
  final deleted = <String>{};
  int? failAt;
  Object failure = FirebaseException(
    plugin: 'cloud_firestore',
    code: 'unavailable',
  );

  @override
  Future<List<String>> taskIds(String projectId) async => [
    for (final t in tasks)
      if (!deleted.contains(taskPath(projectId, t))) t,
  ];

  @override
  Future<List<String>> taskChildPaths(
    String projectId,
    String taskId,
  ) async => [
    for (var i = 0; i < childrenPerTask; i++)
      '${taskPath(projectId, taskId)}/${i.isEven ? 'comments' : 'history'}/c$i',
  ].where((p) => !deleted.contains(p)).toList();

  @override
  Future<void> deleteBatch(List<String> paths) async {
    if (failAt == batches.length) {
      failAt = null;
      throw failure;
    }
    batches.add(paths);
    deleted.addAll(paths);
  }
}

final _today = DateTime(2026, 10, 15);

typedef _Fakes = ({FakeProjectRepository projects, FakeTaskRepository tasks});

Future<_Fakes> _pumpHome(
  WidgetTester tester, {
  String uid = 'admin',
  bool adminSession = true,
  List<Project>? projects,
  String location = '/leader/projects',
}) async {
  tester.view.physicalSize = const Size(420, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = FakeProjectRepository(
    projects ??
        [
          testProject(
            id: 'aaaa1',
            name: 'On Track',
            deadline: DateTime(2026, 12, 1),
          ),
        ],
  );
  final tasks = FakeTaskRepository([
    testTask(id: 't1', projectId: 'aaaa1'),
    testTask(id: 't2', projectId: 'aaaa1', status: TaskStatus.completed),
    testTask(id: 't3', projectId: 'aaaa1', status: TaskStatus.inProgress),
  ]);
  final home = location.startsWith('/member')
      ? '/member/projects'
      : '/leader/projects';
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: home,
        builder: (_, _) => Scaffold(
          body: ProjectsOverviewScreen(adminView: home == '/leader/projects'),
        ),
      ),
      ...homeRoutes().where((r) => r.path.endsWith('/completed')),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        projectRepositoryProvider.overrideWithValue(repo),
        taskRepositoryProvider.overrideWithValue(tasks),
        userRepositoryProvider.overrideWithValue(testUsers()),
        leaveRepositoryProvider.overrideWithValue(PreviewLeaveRepository()),
        currentUidProvider.overrideWithValue(uid),
        isAdminSessionProvider.overrideWithValue(adminSession),
        todayProvider.overrideWithValue(_today),
      ],
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (projects: repo, tasks: tasks);
}

Future<void> _openDelete(WidgetTester tester, String name) async {
  await tester.tap(find.byTooltip('More actions for $name'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Delete project'));
  await tester.pumpAndSettle();
}

/// The dialog alone, at [width] and [textScale].
Future<void> _pumpDialog(
  WidgetTester tester, {
  required ThemeData theme,
  double width = 320,
  double textScale = 1.3,
  FakeProjectRepository? repo,
  ProjectTaskCounts? counts = (total: 12, open: 5),
}) async {
  tester.view.physicalSize = Size(width, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final project = testProject(
    id: 'p1',
    name: 'A very long project name that has to wrap nicely',
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        projectRepositoryProvider.overrideWithValue(
          repo ?? FakeProjectRepository([project]),
        ),
      ],
      child: MaterialApp(
        theme: theme,
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 640),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: DeleteProjectDialog(project: project, counts: counts),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('projectDeletePlan / cascadeDeleteProject', () {
    test('children first, then tasks, then the project doc alone', () {
      final plan = projectDeletePlan(
        'p',
        taskIds: ['a', 'b'],
        childPaths: ['projects/p/tasks/a/comments/1'],
      );
      expect(plan, [
        ['projects/p/tasks/a/comments/1'],
        ['projects/p/tasks/a', 'projects/p/tasks/b'],
        ['projects/p'],
      ]);
    });

    test('chunks at 400 deletes per batch', () async {
      final store = _Store(tasks: {for (var i = 0; i < 260; i++) 't$i'});
      await cascadeDeleteProject(store, 'p');
      // 520 children -> 400 + 120; 260 tasks -> 1 batch; project last.
      expect(store.batches.map((b) => b.length), [400, 120, 260, 1]);
      expect(store.batches.every((b) => b.length <= 400), isTrue);
      expect(store.batches.last, ['projects/p']);
      final firstTask = store.batches.indexWhere(
        (b) => b.any((p) => RegExp(r'tasks/[^/]+$').hasMatch(p)),
      );
      expect(
        store.batches
            .take(firstTask)
            .expand((b) => b)
            .every((p) => p.contains('/comments/') || p.contains('/history/')),
        isTrue,
      );
    });

    test('a project without tasks deletes just the project doc', () async {
      final store = _Store(tasks: {});
      final progress = <(int, int)>[];
      await cascadeDeleteProject(
        store,
        'p',
        onProgress: (d, t) => progress.add((d, t)),
      );
      expect(store.batches, [
        ['projects/p'],
      ]);
      expect(progress, [(0, 1), (1, 1)]);
    });

    test(
      'a failure part-way keeps the project, and a retry finishes',
      () async {
        final store = _Store(tasks: {for (var i = 0; i < 260; i++) 't$i'})
          ..failAt = 2;
        await expectLater(
          cascadeDeleteProject(store, 'p'),
          throwsA(
            isA<ProjectDeleteException>().having(
              (e) => e.deletedSome,
              'deletedSome',
              isTrue,
            ),
          ),
        );
        expect(store.deleted, isNot(contains('projects/p')));
        await cascadeDeleteProject(store, 'p');
        expect(store.deleted, contains('projects/p'));
        expect(store.deleted.length, 260 * 2 + 260 + 1);
      },
    );

    test('a failure on the first batch reports nothing deleted', () async {
      final store = _Store(tasks: {'a'})..failAt = 0;
      await expectLater(
        cascadeDeleteProject(store, 'p'),
        throwsA(
          isA<ProjectDeleteException>().having(
            (e) => e.deletedSome,
            'deletedSome',
            isFalse,
          ),
        ),
      );
    });
  });

  group('projectDeleteErrorMessage', () {
    FirebaseException fe(String code) =>
        FirebaseException(plugin: 'cloud_firestore', code: code);

    test('maps errors to clear text', () {
      expect(
        projectDeleteErrorMessage(fe('permission-denied')),
        contains("don't have permission"),
      );
      expect(
        projectDeleteErrorMessage(fe('unavailable')),
        contains('No connection'),
      );
      expect(
        projectDeleteErrorMessage(TimeoutException('x')),
        contains('No connection'),
      );
      expect(
        projectDeleteErrorMessage(fe('not-found')),
        'This project was already deleted.',
      );
      expect(
        projectDeleteErrorMessage(StateError('x')),
        "Couldn't delete the project. Please try again.",
      );
    });

    test('a partial delete tells the user to tap Delete again', () {
      final msg = projectDeleteErrorMessage(
        ProjectDeleteException(fe('unavailable'), deletedSome: true),
      );
      expect(msg, contains('No connection'));
      expect(msg, contains('tap Delete again'));
    });
  });

  group('deleteProjectMessage', () {
    test('counts, singular, zero and unknown', () {
      expect(
        deleteProjectMessage((total: 12, open: 5)),
        'This will permanently delete the project and its 12 tasks '
        '(5 not completed). This cannot be undone.',
      );
      expect(
        deleteProjectMessage((total: 1, open: 1)),
        contains('its 1 task (1 not completed)'),
      );
      expect(
        deleteProjectMessage((total: 3, open: 0)),
        contains('its 3 tasks (all completed)'),
      );
      expect(
        deleteProjectMessage((total: 0, open: 0)),
        'This will permanently delete the project. This cannot be undone.',
      );
      expect(deleteProjectMessage(null), contains('and all its tasks'));
    });
  });

  group('Delete project from Home', () {
    testWidgets('an Admin deletes a project with open tasks', (tester) async {
      final fakes = await _pumpHome(tester);
      await _openDelete(tester, 'On Track');

      expect(find.text('Delete project?'), findsOneWidget);
      expect(
        find.text(
          'This will permanently delete the project and its 3 tasks '
          '(2 not completed). This cannot be undone.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('delete-project-confirm')));
      await tester.pumpAndSettle();

      expect(fakes.projects.calls, ['delete']);
      expect(find.text('"On Track" deleted'), findsOneWidget);
      expect(find.text('On Track'), findsNothing);
    });

    testWidgets('Cancel deletes nothing', (tester) async {
      final fakes = await _pumpHome(tester);
      await _openDelete(tester, 'On Track');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(fakes.projects.calls, isEmpty);
      expect(find.text('On Track'), findsOneWidget);
    });

    testWidgets('archived and completed projects can be deleted too', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        projects: [
          testProject(
            id: 'cccc3',
            name: 'Old Stuff',
            status: ProjectStatus.archived,
          ),
        ],
      );
      await tester.ensureVisible(find.text('Archived (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archived (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More actions for Old Stuff'));
      await tester.pumpAndSettle();
      expect(find.text('Delete project'), findsOneWidget);
    });

    testWidgets('the Completed screen offers Delete to an Admin', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        location: '/leader/projects/completed',
        projects: [
          testProject(
            id: 'dddd4',
            name: 'Shipped',
            status: ProjectStatus.completed,
          ).withStatus(
            ProjectStatus.completed,
            completedAt: DateTime(2026, 10, 10),
          ),
        ],
      );
      await tester.tap(find.byTooltip('More actions for Shipped'));
      await tester.pumpAndSettle();
      expect(find.text('Delete project'), findsOneWidget);
    });

    testWidgets('a Member never sees Delete project', (tester) async {
      await _pumpHome(
        tester,
        uid: 'member1',
        adminSession: false,
        location: '/member/projects',
      );
      await tester.tap(find.byTooltip('More actions for On Track'));
      await tester.pumpAndSettle();
      expect(find.text('Delete project'), findsNothing);
    });

    testWidgets('a project leader on a Member account sees no Delete', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        uid: 'lead2',
        adminSession: false,
        projects: [
          testProject(
            id: 'aaaa1',
            name: 'On Track',
            members: {'admin': UserRole.leader, 'lead2': UserRole.leader},
          ),
        ],
      );
      await tester.tap(find.byTooltip('More actions for On Track'));
      await tester.pumpAndSettle();
      expect(find.text('Delete project'), findsNothing);
    });

    testWidgets('an Admin account that is only a Member sees no Delete', (
      tester,
    ) async {
      await _pumpHome(tester, uid: 'member1');
      await tester.tap(find.byTooltip('More actions for On Track'));
      await tester.pumpAndSettle();
      expect(find.text('Delete project'), findsNothing);
    });
  });

  group('DeleteProjectDialog', () {
    testWidgets('shows progress, disables buttons and blocks double taps', (
      tester,
    ) async {
      final repo = FakeProjectRepository([testProject(id: 'p1')])
        ..deleteGate = Completer<void>();
      await _pumpDialog(tester, theme: AppTheme.lightTheme, repo: repo);
      await tester.tap(find.byKey(const ValueKey('delete-project-confirm')));
      await tester.pump();

      expect(
        find.byKey(const ValueKey('delete-project-progress')),
        findsOneWidget,
      );
      expect(find.text('Deleting…'), findsOneWidget);
      final confirm = tester.widget<FilledButton>(
        find.byKey(const ValueKey('delete-project-confirm')),
      );
      expect(confirm.onPressed, isNull);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
            .onPressed,
        isNull,
      );
      await tester.tap(
        find.byKey(const ValueKey('delete-project-confirm')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(repo.calls, ['delete']);

      repo.deleteGate!.complete();
      await tester.pump();
    });

    testWidgets('an error shows a clear message and Delete can be retried', (
      tester,
    ) async {
      final repo = FakeProjectRepository([testProject(id: 'p1')])
        ..deleteError = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
        );
      await _pumpDialog(tester, theme: AppTheme.lightTheme, repo: repo);
      await tester.tap(find.byKey(const ValueKey('delete-project-confirm')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('delete-project-error')),
        findsOneWidget,
      );
      expect(find.textContaining("don't have permission"), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      final confirm = tester.widget<FilledButton>(
        find.byKey(const ValueKey('delete-project-confirm')),
      );
      expect(confirm.onPressed, isNotNull);

      repo.deleteError = null;
      await tester.tap(find.byKey(const ValueKey('delete-project-confirm')));
      await tester.pumpAndSettle();
      expect(repo.calls, ['delete', 'delete']);
      expect(repo.projects, isEmpty);
    });

    for (final (name, theme) in [
      ('light', AppTheme.lightTheme),
      ('dark', AppTheme.darkTheme),
    ]) {
      testWidgets('no overflow at 320 px, text scale 1.3 ($name)', (
        tester,
      ) async {
        final repo = FakeProjectRepository([testProject(id: 'p1')])
          ..deleteError = StateError('x');
        await _pumpDialog(tester, theme: theme, repo: repo);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('delete-project-confirm')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('delete-project-error')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        final error = tester.widget<Text>(
          find.byKey(const ValueKey('delete-project-error')),
        );
        expect(error.style?.color, theme.colorScheme.error);
        final confirm = tester.widget<FilledButton>(
          find.byKey(const ValueKey('delete-project-confirm')),
        );
        expect(
          confirm.style?.backgroundColor?.resolve({}),
          theme.colorScheme.error,
        );
      });
    }
  });

  group('preview fake mirrors the rules', () {
    ({
      PreviewProjectRepository projects,
      PreviewTaskRepository tasks,
      PreviewTaskActivityRepository activity,
    })
    build(String uid) {
      final tasks = PreviewTaskRepository(MockTasks.all);
      final projects = PreviewProjectRepository(
        MockProjects.all,
        tasks,
        currentUid: () => uid,
        isAdmin: (id) => MockPeople.all.any(
          (u) => u.uid == id && u.defaultRole == UserRole.leader,
        ),
      );
      final activity = PreviewTaskActivityRepository(
        tasks,
        comments: MockActivity.comments,
        history: MockActivity.history,
      );
      projects.activity = activity;
      return (projects: projects, tasks: tasks, activity: activity);
    }

    // A project with tasks and comments in the mock data.
    final key = MockActivity.comments.keys.first.split('/');
    final projectId = key[0];
    final taskId = key[1];
    final project = MockProjects.all.firstWhere((p) => p.id == projectId);
    final leader = project.members.entries
        .firstWhere(
          (e) =>
              e.value == UserRole.leader &&
              MockPeople.all.any(
                (u) => u.uid == e.key && u.defaultRole == UserRole.leader,
              ),
        )
        .key;
    final member = project.members.entries
        .firstWhere((e) => e.value == UserRole.member)
        .key;

    test(
      'the Admin deletes the project, its tasks and their comments',
      () async {
        final f = build(leader);
        expect(f.tasks.taskIdsOf(projectId), isNotEmpty);
        expect(f.activity.childPaths(projectId, taskId), isNotEmpty);
        await f.projects.delete(projectId);
        expect(f.projects.byId(projectId), isNull);
        expect(f.tasks.taskIdsOf(projectId), isEmpty);
        expect(f.activity.childPaths(projectId, taskId), isEmpty);
      },
    );

    test(
      'a Member is refused with permission-denied, nothing removed',
      () async {
        final f = build(member);
        final before = f.tasks.taskIdsOf(projectId).length;
        Object? error;
        try {
          await f.projects.delete(projectId);
        } catch (e) {
          error = e;
        }
        expect(error, isA<ProjectDeleteException>());
        expect(
          projectDeleteErrorMessage(error!),
          contains("don't have permission"),
        );
        expect(f.projects.byId(projectId), isNotNull);
        expect(f.tasks.taskIdsOf(projectId).length, before);
      },
    );
  });

  group('deleted project elsewhere', () {
    test('projectLabel: name, unavailable, or blank while loading', () {
      expect(projectLabel({'p': 'Alpha'}, 'p'), 'Alpha');
      expect(projectLabel({'p': 'Alpha'}, 'gone'), unavailableProjectName);
      expect(projectLabel(null, 'gone'), '');
      expect(projectLabel(const {}, ''), '');
    });

    testWidgets('an open task detail shows "Project deleted", no error', (
      tester,
    ) async {
      final projects = FakeProjectRepository([testProject()]);
      final router = GoRouter(
        initialLocation: '/t',
        routes: [
          GoRoute(
            path: '/t',
            builder: (_, _) => const TaskDetailScreen(
              projectId: 'abcd1234',
              taskId: 'tid12345',
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            projectRepositoryProvider.overrideWithValue(projects),
            taskRepositoryProvider.overrideWithValue(
              FakeTaskRepository([testTask()]),
            ),
            userRepositoryProvider.overrideWithValue(testUsers()),
            currentUidProvider.overrideWithValue('member1'),
            todayProvider.overrideWithValue(_today),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Design login screen'), findsWidgets);

      await projects.delete('abcd1234');
      await tester.pumpAndSettle();
      expect(find.text('Project deleted'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining("couldn't load"), findsNothing);
    });
  });
}
