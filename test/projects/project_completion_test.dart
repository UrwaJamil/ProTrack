import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_leave_repository.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/features/home/presentation/home_routes.dart';
import 'package:team_project_manager/features/home/presentation/widgets/home_boxes.dart';
import 'package:team_project_manager/features/leave/data/leave_repository.dart';
import 'package:team_project_manager/features/projects/application/project_filters.dart';
import 'package:team_project_manager/features/projects/application/project_permissions.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/projects/data/project.dart';
import 'package:team_project_manager/features/projects/data/project_repository.dart';
import 'package:team_project_manager/features/projects/presentation/project_detail_screen.dart';
import 'package:team_project_manager/features/projects/presentation/projects_overview_screen.dart';
import 'package:team_project_manager/features/tasks/data/task_repository.dart';
import 'package:team_project_manager/features/tasks/data/task_status.dart';

import '../support/fake_projects.dart';
import '../support/fake_tasks.dart';
import '../support/people.dart';
import '../support/project_fixtures.dart';
import '../support/task_fixtures.dart';

final _today = DateTime(2026, 10, 15);

/// On Track (active), Running Late (overdue), Old Stuff (archived), all led
/// by `admin` with `member1` as a Member.
List<Project> _projects({List<Project> extra = const []}) => [
  testProject(id: 'aaaa1', name: 'On Track', deadline: DateTime(2026, 12, 1)),
  testProject(
    id: 'bbbb2',
    name: 'Running Late',
    deadline: DateTime(2026, 10, 1),
  ),
  testProject(id: 'cccc3', name: 'Old Stuff', status: ProjectStatus.archived),
  ...extra,
];

FakeTaskRepository _tasks() => FakeTaskRepository([
  testTask(id: 't1', projectId: 'aaaa1'),
  testTask(id: 't2', projectId: 'aaaa1', status: TaskStatus.inProgress),
]);

typedef _Fakes = ({FakeProjectRepository projects, FakeTaskRepository tasks});

/// Home with the real Completed projects screen; detail is a stub.
Future<_Fakes> _pumpHome(
  WidgetTester tester, {
  bool admin = true,
  List<Project>? projects,
}) async {
  tester.view.physicalSize = const Size(420, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = FakeProjectRepository(projects ?? _projects());
  final tasks = _tasks();
  final home = admin ? '/leader/projects' : '/member/projects';
  final router = GoRouter(
    initialLocation: home,
    routes: [
      GoRoute(
        path: home,
        builder: (_, _) =>
            Scaffold(body: ProjectsOverviewScreen(adminView: admin)),
      ),
      ...homeRoutes().where((r) => r.path.endsWith('/completed')),
      for (final prefix in ['/leader', '/member'])
        GoRoute(
          path: '$prefix/projects/:id',
          builder: (_, s) =>
              Scaffold(body: Text('Detail ${s.pathParameters['id']}')),
        ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        projectRepositoryProvider.overrideWithValue(repo),
        taskRepositoryProvider.overrideWithValue(tasks),
        userRepositoryProvider.overrideWithValue(testUsers()),
        leaveRepositoryProvider.overrideWithValue(PreviewLeaveRepository()),
        currentUidProvider.overrideWithValue(admin ? 'admin' : 'member1'),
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

Finder _chip(String label, int count) =>
    find.bySemanticsLabel('$label, $count');

String _activeChip(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('projects-active-count')),
        matching: find.byType(Text),
      ),
    )
    .data!;

Future<void> _openMenu(WidgetTester tester, String name) async {
  await tester.tap(find.byTooltip('More actions for $name'));
  await tester.pumpAndSettle();
}

/// Home's counters: chips, "N active" and the Completed box.
void _expectHomeCounts(
  WidgetTester tester, {
  required int all,
  required int active,
  required int overdue,
  required int archived,
  required int record,
}) {
  expect(_chip('All', all), findsOneWidget);
  expect(_chip('Active', active), findsOneWidget);
  expect(_chip('Overdue', overdue), findsOneWidget);
  expect(_chip('Archived', archived), findsOneWidget);
  expect(_activeChip(tester), '$active active');
  expect(find.text(completedBoxSubtitle(record)), findsOneWidget);
}

void main() {
  group('Home card menu', () {
    testWidgets('an Admin who leads the project sees Mark as completed', (
      tester,
    ) async {
      await _pumpHome(tester);
      await _openMenu(tester, 'On Track');
      expect(find.text('View details'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Mark as completed'), findsOneWidget);
      expect(find.text('Archive'), findsOneWidget);
      expect(find.text('Reopen project'), findsNothing);
    });

    testWidgets('a Member never sees Mark as completed', (tester) async {
      await _pumpHome(tester, admin: false);
      await _openMenu(tester, 'On Track');
      expect(find.text('View details'), findsOneWidget);
      expect(find.text('Mark as completed'), findsNothing);
      expect(find.text('Reopen project'), findsNothing);
      expect(find.text('Edit'), findsNothing);
    });

    testWidgets('an Admin who is only a Member of the project does not '
        'see it', (tester) async {
      await _pumpHome(
        tester,
        projects: [
          testProject(
            id: 'dddd4',
            name: 'Joined',
            createdBy: 'other',
            members: {'other': UserRole.leader, 'admin': UserRole.member},
          ),
        ],
      );
      await _openMenu(tester, 'Joined');
      expect(find.text('Mark as completed'), findsNothing);
    });

    testWidgets('archived projects offer Restore, not Mark as completed', (
      tester,
    ) async {
      await _pumpHome(tester);
      await tester.ensureVisible(_chip('Archived', 1));
      await tester.pumpAndSettle();
      await tester.tap(_chip('Archived', 1));
      await tester.pumpAndSettle();
      await _openMenu(tester, 'Old Stuff');
      expect(find.text('Restore'), findsOneWidget);
      expect(find.text('Mark as completed'), findsNothing);
    });
  });

  group('Mark as completed', () {
    testWidgets('asks first; Cancel changes nothing', (tester) async {
      final fakes = await _pumpHome(tester);
      await _openMenu(tester, 'On Track');
      await tester.tap(find.text('Mark as completed'));
      await tester.pumpAndSettle();
      expect(
        find.text('Mark On Track as completed? You can reopen it later.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(fakes.projects.calls, isEmpty);
      expect(find.text('On Track'), findsOneWidget);
      _expectHomeCounts(
        tester,
        all: 2,
        active: 1,
        overdue: 1,
        archived: 1,
        record: 0,
      );
    });

    testWidgets('moves the project from Home to Completed projects, keeps '
        'counters consistent, and leaves tasks and members alone', (
      tester,
    ) async {
      final fakes = await _pumpHome(tester);
      final membersBefore = fakes.projects.projects['aaaa1']!.members;
      final tasksBefore = Map.of(fakes.tasks.tasks);
      _expectHomeCounts(
        tester,
        all: 2,
        active: 1,
        overdue: 1,
        archived: 1,
        record: 0,
      );

      await _openMenu(tester, 'On Track');
      await tester.tap(find.text('Mark as completed'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mark-completed-confirm')));
      await tester.pumpAndSettle();

      expect(fakes.projects.calls, ['markCompleted']);
      final stored = fakes.projects.projects['aaaa1']!;
      expect(stored.status, ProjectStatus.completed);
      expect(stored.completedAt, isNotNull);
      expect(stored.members, membersBefore);
      expect(fakes.tasks.tasks, tasksBefore);
      expect(fakes.tasks.calls, isEmpty);

      // Off the Home list; the chips, "N active" and the box follow.
      expect(find.text('On Track'), findsNothing);
      expect(find.textContaining('marked as completed'), findsOneWidget);
      _expectHomeCounts(
        tester,
        all: 1,
        active: 0,
        overdue: 1,
        archived: 1,
        record: 1,
      );

      // Listed under Completed on the Completed projects screen.
      await tester.tap(find.byKey(const ValueKey('home-view-record')));
      await tester.pumpAndSettle();
      expect(find.text('Completed (1)'), findsOneWidget);
      // Archived projects are never on this screen.
      expect(find.text('Archived (1)'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('completed-marked')),
          matching: find.text('On Track'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('completed-marked')),
          matching: find.text('Completed'),
        ),
        findsOneWidget,
      );
    });
  });

  group('Reopen project', () {
    final done = testProject(
      id: 'ffff6',
      name: 'Shipped',
      status: ProjectStatus.completed,
    ).withStatus(ProjectStatus.completed, completedAt: DateTime(2026, 10, 10));

    testWidgets('an Admin reopens from Completed projects; it returns to '
        'Home with consistent counters', (tester) async {
      final fakes = await _pumpHome(tester, projects: _projects(extra: [done]));
      _expectHomeCounts(
        tester,
        all: 2,
        active: 1,
        overdue: 1,
        archived: 1,
        record: 1,
      );
      expect(find.text('Shipped'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('home-view-record')));
      await tester.pumpAndSettle();
      await _openMenu(tester, 'Shipped');
      expect(find.text('View details'), findsOneWidget);
      expect(find.text('Reopen project'), findsOneWidget);
      // The Completed screen stays read-only otherwise.
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Archive'), findsNothing);
      expect(find.text('Mark as completed'), findsNothing);

      await tester.tap(find.text('Reopen project'));
      await tester.pumpAndSettle();
      expect(fakes.projects.calls, ['reopen']);
      expect(fakes.projects.projects['ffff6']!.status, ProjectStatus.active);
      expect(fakes.projects.projects['ffff6']!.completedAt, isNull);
      expect(find.byKey(const ValueKey('completed-marked')), findsNothing);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Shipped'), findsOneWidget);
      _expectHomeCounts(
        tester,
        all: 3,
        active: 2,
        overdue: 1,
        archived: 1,
        record: 0,
      );
    });

    testWidgets('a Member never sees Reopen project', (tester) async {
      await _pumpHome(tester, admin: false, projects: _projects(extra: [done]));
      await tester.tap(find.byKey(const ValueKey('home-view-record')));
      await tester.pumpAndSettle();
      await _openMenu(tester, 'Shipped');
      expect(find.text('View details'), findsOneWidget);
      expect(find.text('Reopen project'), findsNothing);
    });
  });

  group('Project detail menu', () {
    Future<FakeProjectRepository> pumpDetail(
      WidgetTester tester, {
      required String uid,
      Project? project,
    }) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = FakeProjectRepository([
        project ?? testProject(id: 'abcd1234'),
      ]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            projectRepositoryProvider.overrideWithValue(repo),
            taskRepositoryProvider.overrideWithValue(FakeTaskRepository()),
            userRepositoryProvider.overrideWithValue(testUsers()),
            currentUidProvider.overrideWithValue(uid),
            todayProvider.overrideWithValue(_today),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const ProjectDetailScreen(projectId: 'abcd1234'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return repo;
    }

    const menu = ValueKey('project-detail-menu');

    testWidgets('Admin: mark as completed (confirmed), then reopen', (
      tester,
    ) async {
      final repo = await pumpDetail(tester, uid: 'admin');
      expect(find.text('Active'), findsOneWidget);
      await tester.tap(find.byKey(menu));
      await tester.pumpAndSettle();
      expect(find.text('Reopen project'), findsNothing);
      await tester.tap(find.text('Mark as completed'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Mark Mobile App Redesign as completed? You can reopen it later.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('mark-completed-confirm')));
      await tester.pumpAndSettle();

      expect(repo.calls, ['markCompleted']);
      expect(find.text('Completed'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('project-completed-note')),
        findsOneWidget,
      );
      // Read-only now: no Edit, no add-member search.
      expect(find.widgetWithText(TextButton, 'Edit'), findsNothing);

      await tester.tap(find.byKey(menu));
      await tester.pumpAndSettle();
      expect(find.text('Mark as completed'), findsNothing);
      await tester.tap(find.text('Reopen project'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['markCompleted', 'reopen']);
      expect(find.text('Active'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Edit'), findsOneWidget);
    });

    testWidgets('a Member gets no menu', (tester) async {
      await pumpDetail(tester, uid: 'member1');
      expect(find.byKey(menu), findsNothing);
      expect(find.text('Mark as completed'), findsNothing);
    });

    testWidgets('a Member of a completed project gets no Reopen either', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        uid: 'member1',
        project: testProject(id: 'abcd1234')
            .withStatus(ProjectStatus.completed, completedAt: _today),
      );
      expect(find.text('Completed'), findsOneWidget);
      expect(find.byKey(menu), findsNothing);
    });

    testWidgets('an archived project has no status menu', (tester) async {
      await pumpDetail(
        tester,
        uid: 'admin',
        project: testProject(id: 'abcd1234', status: ProjectStatus.archived),
      );
      expect(find.byKey(menu), findsNothing);
    });
  });

  group('logic', () {
    final active = testProject(id: 'a1');
    final completed = testProject(id: 'c1')
        .withStatus(ProjectStatus.completed, completedAt: _today);
    final archived = testProject(id: 'r1', status: ProjectStatus.archived);

    test('status round-trips through Firestore values', () {
      expect(ProjectStatus.fromValue('completed'), ProjectStatus.completed);
      expect(ProjectStatus.completed.value, 'completed');
      expect(ProjectStatus.fromValue('archived'), ProjectStatus.archived);
      expect(ProjectStatus.fromValue('active'), ProjectStatus.active);
    });

    test('withStatus keeps completedAt only while completed', () {
      expect(completed.completedAt, _today);
      expect(completed.withStatus(ProjectStatus.active).completedAt, isNull);
      expect(completed.members, active.members);
    });

    test('permissions: leaders only, by status', () {
      final leader = ProjectPermissions(active, 'admin');
      expect(leader.canMarkCompleted, isTrue);
      expect(leader.canReopen, isFalse);
      expect(ProjectPermissions(active, 'member1').canMarkCompleted, isFalse);

      final done = ProjectPermissions(completed, 'admin');
      expect(done.canMarkCompleted, isFalse);
      expect(done.canReopen, isTrue);
      expect(done.canEditDetails, isFalse);
      expect(done.canManageMembers, isFalse);
      expect(done.canArchiveOrRestore, isFalse);
      expect(ProjectPermissions(completed, 'member1').canReopen, isFalse);

      final old = ProjectPermissions(archived, 'admin');
      expect(old.canMarkCompleted, isFalse);
      expect(old.canReopen, isFalse);
    });

    test('completed projects are in no Home chip, and only in the record', () {
      final all = [active, completed, archived];
      final counts = filterCounts(all, today: _today, progressOf: (_) => 0);
      expect(counts[ProjectFilter.all], 1);
      expect(counts[ProjectFilter.active], 1);
      expect(counts[ProjectFilter.overdue], 0);
      expect(counts[ProjectFilter.archived], 1);
      expect(
        isOverdue(
          completed.withStatus(ProjectStatus.completed),
          today: DateTime(2027),
          progress: 0,
        ),
        isFalse,
      );

      final split = splitProjects(all, today: _today, progressOf: (_) => 0);
      expect(split.completed, [completed]);
      expect(split.archived, [archived]);
      expect(split.live, [active]);
    });
  });
}
