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
import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/projects/data/project.dart';
import 'package:team_project_manager/features/projects/data/project_repository.dart';
import 'package:team_project_manager/features/projects/presentation/projects_overview_screen.dart';
import 'package:team_project_manager/features/tasks/data/task_repository.dart';

import '../support/fake_projects.dart';
import '../support/fake_tasks.dart';
import '../support/people.dart';
import '../support/project_fixtures.dart';

final _today = DateTime(2026, 10, 15);

Project _completed(Project p, DateTime at) =>
    p.withStatus(ProjectStatus.completed, completedAt: at);

/// Archived, but still carrying a `completedAt` (completed, then archived):
/// archived wins.
Project _completedAndArchived(String id, String name) => Project(
  id: id,
  name: name,
  description: '',
  startDate: DateTime(2026, 9, 1),
  deadline: DateTime(2026, 9, 30),
  status: ProjectStatus.archived,
  createdBy: 'admin',
  members: testProject().members,
  createdAt: DateTime(2026, 9, 1),
  completedAt: DateTime(2026, 9, 20),
);

/// One of each: active, overdue, completed (twice), archived, and
/// completed + archived.
List<Project> _all() => [
  testProject(id: 'aaaa1', name: 'On Track', deadline: DateTime(2026, 12, 1)),
  testProject(
    id: 'bbbb2',
    name: 'Running Late',
    deadline: DateTime(2026, 10, 1),
  ),
  _completed(
    testProject(id: 'dddd4', name: 'Shipped Early'),
    DateTime(2026, 10, 2),
  ),
  _completed(
    testProject(
      id: 'gggg7',
      name: 'Shipped Late',
      deadline: DateTime(2026, 10, 1),
    ),
    DateTime(2026, 10, 12),
  ),
  testProject(id: 'cccc3', name: 'Old Stuff', status: ProjectStatus.archived),
  _completedAndArchived('ffff6', 'Done And Shelved'),
];

int _noProgress(Project _) => 0;

List<String> _names(List<Project> list) => [for (final p in list) p.name];

Future<FakeProjectRepository> _pumpHome(
  WidgetTester tester, {
  bool admin = true,
  List<Project>? projects,
  Size size = const Size(420, 3000),
  double textScale = 1,
  ThemeData? theme,
}) async {
  final repo = FakeProjectRepository(projects ?? _all());
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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
        taskRepositoryProvider.overrideWithValue(FakeTaskRepository(const [])),
        userRepositoryProvider.overrideWithValue(testUsers()),
        leaveRepositoryProvider.overrideWithValue(PreviewLeaveRepository()),
        currentUidProvider.overrideWithValue(admin ? 'admin' : 'member1'),
        todayProvider.overrideWithValue(_today),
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
  await tester.pumpAndSettle();
  return repo;
}

/// Created by someone else, with `admin` as a Member: in My Projects.
Project _theirs(Project p) => Project(
  id: p.id,
  name: p.name,
  description: p.description,
  startDate: p.startDate,
  deadline: p.deadline,
  status: p.status,
  createdBy: 'member1',
  members: const {'member1': UserRole.leader, 'admin': UserRole.member},
  createdAt: p.createdAt,
  completedAt: p.completedAt,
);

Finder _chip(String label, int count) =>
    find.bySemanticsLabel('$label, $count');

void main() {
  group('splitProjects', () {
    test('completed only: in completed, nowhere else', () {
      final p = _completed(testProject(id: 'x1', name: 'C'), _today);
      final s = splitProjects([p], today: _today, progressOf: _noProgress);
      expect(s.completed, [p]);
      expect(s.live, isEmpty);
      expect(s.active, isEmpty);
      expect(s.overdue, isEmpty);
      expect(s.archived, isEmpty);
    });

    test('archived only: in archived, nowhere else', () {
      final p = testProject(id: 'x2', status: ProjectStatus.archived);
      final s = splitProjects([p], today: _today, progressOf: _noProgress);
      expect(s.archived, [p]);
      expect(s.completed, isEmpty);
      expect(s.live, isEmpty);
    });

    test('completed and archived: treated as archived only', () {
      final p = _completedAndArchived('x3', 'Both');
      expect(p.completedAt, isNotNull);
      final s = splitProjects([p], today: _today, progressOf: _noProgress);
      expect(s.archived, [p]);
      expect(s.completed, isEmpty);
      expect(s.live, isEmpty);
      expect(
        projectBucket(p, today: _today, progressOf: _noProgress),
        ProjectBucket.archived,
      );
    });

    test('active: live and Active, including all-tasks-done ones', () {
      final open = testProject(id: 'x4', deadline: DateTime(2026, 12, 1));
      final allDone = testProject(id: 'x5', deadline: DateTime(2026, 12, 1));
      final s = splitProjects(
        [open, allDone],
        today: _today,
        progressOf: (p) => p.id == 'x5' ? 100 : 0,
      );
      expect(s.active, [open, allDone]);
      expect(s.live, [open, allDone]);
      expect(s.completed, isEmpty);
    });

    test('overdue: past deadline and live; never completed or archived', () {
      final late = testProject(id: 'x6', deadline: DateTime(2026, 10, 1));
      final lateDone = _completed(
        testProject(id: 'x7', deadline: DateTime(2026, 10, 1)),
        _today,
      );
      final lateArchived = testProject(
        id: 'x8',
        deadline: DateTime(2026, 10, 1),
        status: ProjectStatus.archived,
      );
      final s = splitProjects(
        [late, lateDone, lateArchived],
        today: _today,
        progressOf: _noProgress,
      );
      expect(s.overdue, [late]);
      expect(s.live, [late]);
      expect(s.active, isEmpty);
      expect(s.completed, [lateDone]);
      expect(s.archived, [lateArchived]);
    });

    test('the full mix: buckets, order and counts', () {
      final s = splitProjects(_all(), today: _today, progressOf: _noProgress);
      expect(_names(s.live), ['On Track', 'Running Late']);
      expect(_names(s.active), ['On Track']);
      expect(_names(s.overdue), ['Running Late']);
      // Most recently completed first.
      expect(_names(s.completed), ['Shipped Late', 'Shipped Early']);
      expect(_names(s.archived), ['Old Stuff', 'Done And Shelved']);
      expect(s.counts, {
        ProjectFilter.all: 2,
        ProjectFilter.active: 1,
        ProjectFilter.overdue: 1,
        ProjectFilter.archived: 2,
      });
      // Every project is in exactly one bucket.
      expect(
        s.live.length + s.completed.length + s.archived.length,
        _all().length,
      );
      // filterCounts / matchesFilter agree with the split.
      expect(
        filterCounts(_all(), today: _today, progressOf: _noProgress),
        s.counts,
      );
      for (final f in ProjectFilter.values) {
        expect(
          _names(
            _all()
                .where(
                  (p) => matchesFilter(
                    p,
                    f,
                    today: _today,
                    progressOf: _noProgress,
                  ),
                )
                .toList(),
          ),
          _names(s.forFilter(f)),
          reason: '$f',
        );
      }
    });
  });

  for (final admin in [true, false]) {
    final who = admin ? 'Admin' : 'Member';
    group('$who view', () {
      testWidgets('chips, "N active" and the Completed box count the split', (
        tester,
      ) async {
        await _pumpHome(tester, admin: admin);
        expect(_chip('All', 2), findsOneWidget);
        expect(_chip('Active', 1), findsOneWidget);
        expect(_chip('Overdue', 1), findsOneWidget);
        expect(_chip('Archived', 2), findsOneWidget);
        expect(find.text('1 active'), findsOneWidget);
        expect(find.text(completedBoxSubtitle(2)), findsOneWidget);
        // The main list: live projects only.
        expect(find.text('On Track'), findsOneWidget);
        expect(find.text('Running Late'), findsOneWidget);
        expect(find.text('Shipped Early'), findsNothing);
        expect(find.text('Old Stuff'), findsNothing);
        expect(find.text('Done And Shelved'), findsNothing);
      });

      testWidgets('the Archived chip lists the archived ones only', (
        tester,
      ) async {
        await _pumpHome(tester, admin: admin);
        await tester.ensureVisible(_chip('Archived', 2));
        await tester.pumpAndSettle();
        await tester.tap(_chip('Archived', 2));
        await tester.pumpAndSettle();
        expect(find.text('Old Stuff'), findsOneWidget);
        expect(find.text('Done And Shelved'), findsOneWidget);
        expect(find.text('On Track'), findsNothing);
        expect(find.text('Shipped Early'), findsNothing);
        expect(find.text('Shipped Late'), findsNothing);
      });

      testWidgets('Completed projects shows completed ones, never archived '
          'or completed + archived', (tester) async {
        await _pumpHome(tester, admin: admin);
        await tester.tap(find.byKey(const ValueKey('home-view-record')));
        await tester.pumpAndSettle();
        expect(find.text('Completed (2)'), findsOneWidget);
        expect(find.text('Shipped Early'), findsOneWidget);
        expect(find.text('Shipped Late'), findsOneWidget);
        expect(find.text('Old Stuff'), findsNothing);
        expect(find.text('Done And Shelved'), findsNothing);
        expect(find.text('On Track'), findsNothing);
        expect(find.text('Running Late'), findsNothing);
        expect(find.textContaining('Archived'), findsNothing);
      });

      testWidgets('only archived projects: the Completed screen is empty and '
          'the box shows no count', (tester) async {
        await _pumpHome(
          tester,
          admin: admin,
          projects: [
            testProject(
              id: 'cccc3',
              name: 'Old Stuff',
              status: ProjectStatus.archived,
            ),
            _completedAndArchived('ffff6', 'Done And Shelved'),
          ],
        );
        expect(find.text(completedBoxSubtitle(0)), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('home-view-record')));
        await tester.pumpAndSettle();
        expect(find.text('No completed projects yet'), findsOneWidget);
        expect(find.text('Old Stuff'), findsNothing);
      });
    });
  }

  testWidgets('Admin "My Projects": the chips follow the same split', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      projects: [
        ..._all(),
        _theirs(testProject(id: 'hhhh8', name: 'Their Live')),
        _theirs(
          testProject(
            id: 'iiii9',
            name: 'Their Archive',
            status: ProjectStatus.archived,
          ),
        ),
      ],
    );
    expect(_chip('All', 3), findsOneWidget);
    expect(_chip('Archived', 3), findsOneWidget);
    await tester.tap(find.text('My Projects'));
    await tester.pumpAndSettle();
    expect(_chip('All', 1), findsOneWidget);
    expect(_chip('Active', 1), findsOneWidget);
    expect(_chip('Overdue', 0), findsOneWidget);
    expect(_chip('Archived', 1), findsOneWidget);
    expect(find.text('Their Live'), findsOneWidget);
    expect(find.text('Their Archive'), findsNothing);
  });

  group('Archived chip count', () {
    for (final admin in [true, false]) {
      final who = admin ? 'Admin' : 'Member';
      testWidgets('$who: "Archived (0)" when there are none', (tester) async {
        await _pumpHome(
          tester,
          admin: admin,
          projects: [
            testProject(id: 'aaaa1', name: 'On Track'),
            _completed(testProject(id: 'dddd4', name: 'Shipped'), _today),
          ],
        );
        expect(find.text('Archived (0)'), findsOneWidget);
        expect(find.text('All (1)'), findsOneWidget);
        expect(find.text('Active (1)'), findsOneWidget);
      });

      testWidgets('$who: "Archived (2)" counts archived and completed + '
          'archived; All / Active unchanged', (tester) async {
        await _pumpHome(tester, admin: admin);
        expect(find.text('Archived (2)'), findsOneWidget);
        expect(find.text('All (2)'), findsOneWidget);
        expect(find.text('Active (1)'), findsOneWidget);
        expect(find.text('Overdue (1)'), findsOneWidget);
      });
    }

    testWidgets('follows the All Projects / My Projects toggle', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        projects: [
          ..._all(),
          _theirs(
            testProject(
              id: 'iiii9',
              name: 'Their Archive',
              status: ProjectStatus.archived,
            ),
          ),
        ],
      );
      expect(find.text('Archived (3)'), findsOneWidget);
      await tester.tap(find.text('My Projects'));
      await tester.pumpAndSettle();
      expect(find.text('Archived (1)'), findsOneWidget);
      await tester.tap(find.text('All Projects'));
      await tester.pumpAndSettle();
      expect(find.text('Archived (3)'), findsOneWidget);
    });

    testWidgets('updates live on archive and restore', (tester) async {
      final repo = await _pumpHome(tester);
      expect(find.text('Archived (2)'), findsOneWidget);
      await repo.setStatus('aaaa1', ProjectStatus.archived);
      await tester.pumpAndSettle();
      expect(find.text('Archived (3)'), findsOneWidget);
      expect(find.text('All (1)'), findsOneWidget);
      await repo.setStatus('cccc3', ProjectStatus.active);
      await repo.setStatus('aaaa1', ProjectStatus.active);
      await tester.pumpAndSettle();
      expect(find.text('Archived (1)'), findsOneWidget);
    });

    for (final dark in [false, true]) {
      testWidgets('no overflow at 320 px × 1.3 (${dark ? 'dark' : 'light'}); '
          'the chips row scrolls to "Archived (2)"', (tester) async {
        await _pumpHome(
          tester,
          size: const Size(320, 3000),
          textScale: 1.3,
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        );
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Archived (2)'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final chip = tester.getRect(find.text('Archived (2)'));
        expect(chip.left, greaterThanOrEqualTo(0));
        expect(chip.right, lessThanOrEqualTo(320));
      });
    }
  });
}
