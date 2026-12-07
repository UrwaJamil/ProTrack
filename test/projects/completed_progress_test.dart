import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/features/calendar/application/calendar_providers.dart';
import 'package:team_project_manager/features/projects/application/progress.dart';
import 'package:team_project_manager/features/projects/application/project_filters.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/projects/data/project.dart';
import 'package:team_project_manager/features/projects/data/project_repository.dart';
import 'package:team_project_manager/features/projects/presentation/completed_projects_screen.dart';
import 'package:team_project_manager/features/projects/presentation/project_detail_screen.dart';
import 'package:team_project_manager/features/projects/presentation/widgets/project_status_badge.dart';
import 'package:team_project_manager/features/reports/application/analytics_providers.dart';
import 'package:team_project_manager/features/tasks/application/tasks_providers.dart';
import 'package:team_project_manager/features/tasks/data/task_repository.dart';
import 'package:team_project_manager/features/tasks/data/task_status.dart';

import '../support/fake_projects.dart';
import '../support/fake_tasks.dart';
import '../support/people.dart';
import '../support/project_fixtures.dart';
import '../support/task_fixtures.dart';

final _today = DateTime(2026, 10, 15);

Project _completed(Project p) =>
    p.withStatus(ProjectStatus.completed, completedAt: _today);

/// Real (task) progress 50 %: one task done out of two.
FakeTaskRepository _halfDone(Iterable<String> projectIds) =>
    FakeTaskRepository([
      for (final id in projectIds) ...[
        testTask(id: '${id}_t1', projectId: id),
        testTask(id: '${id}_t2', projectId: id, status: TaskStatus.completed),
      ],
    ]);

ProviderScope _scope({
  required FakeProjectRepository projects,
  required FakeTaskRepository tasks,
  required Widget child,
  String uid = 'admin',
}) => ProviderScope(
  overrides: [
    projectRepositoryProvider.overrideWithValue(projects),
    taskRepositoryProvider.overrideWithValue(tasks),
    userRepositoryProvider.overrideWithValue(testUsers()),
    currentUidProvider.overrideWithValue(uid),
    todayProvider.overrideWithValue(_today),
  ],
  child: MaterialApp(theme: AppTheme.lightTheme, home: child),
);

/// The progress bars under [of], as their 0–1 values.
List<double?> _bars(WidgetTester tester, Finder of) => [
  for (final bar in tester.widgetList<LinearProgressIndicator>(
    find.descendant(of: of, matching: find.byType(LinearProgressIndicator)),
  ))
    bar.value,
];

void main() {
  group('effectiveProgress (the one helper)', () {
    final active = testProject(id: 'a1');
    final completed = _completed(active);
    final archived = testProject(id: 'r1', status: ProjectStatus.archived);

    test('completed → 100 % whatever the real progress is', () {
      for (final real in [0, 40, 100]) {
        expect(effectiveProgress(completed, taskProgress: real), 100);
      }
    });

    test('active (and archived) → the real value', () {
      for (final real in [0, 40, 100]) {
        expect(effectiveProgress(active, taskProgress: real), real);
        expect(effectiveProgress(archived, taskProgress: real), real);
      }
    });

    test('reopen → the real value again (nothing was stored)', () {
      final reopened = completed.withStatus(ProjectStatus.active);
      expect(effectiveProgress(reopened, taskProgress: 40), 40);
    });

    test('ref.projectProgress applies it to the live task progress', () async {
      final tasks = _halfDone(['a1']);
      final container = ProviderContainer(
        overrides: [taskRepositoryProvider.overrideWithValue(tasks)],
      );
      addTearDown(container.dispose);
      final shown = Provider.family<int, bool>(
        (ref, done) => ref.projectProgress(done ? completed : active),
      );
      container
        ..listen(shown(true), (_, _) {})
        ..listen(shown(false), (_, _) {});
      await container.read(projectTasksProvider('a1').future);
      expect(container.read(projectTaskProgressProvider('a1')), 50);
      expect(container.read(shown(false)), 50);
      expect(container.read(shown(true)), 100);
      // No task was changed to get there.
      expect(tasks.calls, isEmpty);
      expect(
        tasks.tasks.values.where((t) => t.status == TaskStatus.completed),
        hasLength(1),
      );
    });
  });

  group('Overdue, chips and the record', () {
    final late = testProject(id: 'l1', deadline: DateTime(2026, 10, 1));
    final lateCompleted = _completed(
      testProject(id: 'l2', deadline: DateTime(2026, 10, 1)),
    );

    test('a completed project is never Overdue, even past its deadline '
        'with 0 % real progress', () {
      expect(isOverdue(late, today: _today, progress: 0), isTrue);
      expect(
        isOverdue(
          lateCompleted,
          today: _today,
          progress: effectiveProgress(lateCompleted, taskProgress: 0),
        ),
        isFalse,
      );
      expect(isOverdue(lateCompleted, today: _today, progress: 0), isFalse);
      expect(
        ProjectBadgeKind.of(lateCompleted, overdue: false),
        ProjectBadgeKind.completed,
      );
    });

    test('Overdue / All / Active chips exclude completed projects', () {
      int progressOf(Project p) => effectiveProgress(p, taskProgress: 0);
      final counts = filterCounts(
        [late, lateCompleted],
        today: _today,
        progressOf: progressOf,
      );
      expect(counts[ProjectFilter.overdue], 1);
      expect(counts[ProjectFilter.all], 1);
      expect(counts[ProjectFilter.active], 0);
      expect(
        matchesFilter(
          lateCompleted,
          ProjectFilter.overdue,
          today: _today,
          progressOf: progressOf,
        ),
        isFalse,
      );
      final split = splitProjects(
        [late, lateCompleted],
        today: _today,
        progressOf: progressOf,
      );
      expect(split.completed, [lateCompleted]);
      expect(split.overdue, [late]);
    });
  });

  group('Analytics', () {
    final active = testProject(id: 'act1', name: 'Active One');
    final done = _completed(testProject(id: 'don1', name: 'Done One'));
    CalendarTask t(Project p, String id, TaskStatus s) => (
      task: testTask(
        id: id,
        projectId: p.id,
        status: s,
        deadline: DateTime(2026, 10, 1),
      ),
      project: p,
    );

    test('a completed project counts as 100 %, and its open tasks are not '
        'live work', () {
      final a = computeAnalytics(
        [active, done],
        [
          t(active, 'a1', TaskStatus.completed),
          t(active, 'a2', TaskStatus.todo),
          // Real progress 0 %, overdue, in a completed project.
          t(done, 'd1', TaskStatus.todo),
          t(done, 'd2', TaskStatus.blocked),
        ],
        today: _today,
      );
      expect(a.projectCount, 2);
      expect(
        {for (final p in a.projectProgress) p.project.name: p.percent},
        {'Active One': 50, 'Done One': 100},
      );
      expect(a.totalTasks, 2);
      expect(a.overdue, 1);
      expect(a.blocked, 0);
      expect(a.completedPercent, 50);
    });

    test('covers active and completed projects I lead, not archived ones '
        'or ones I only belong to', () async {
      final projects = FakeProjectRepository([
        active,
        done,
        testProject(id: 'arc1', status: ProjectStatus.archived),
        testProject(
          id: 'oth1',
          createdBy: 'other',
          members: {'other': UserRole.leader, 'admin': UserRole.member},
        ),
      ]);
      final container = ProviderContainer(
        overrides: [
          projectRepositoryProvider.overrideWithValue(projects),
          currentUidProvider.overrideWithValue('admin'),
        ],
      );
      addTearDown(container.dispose);
      container.listen(analyticsProjectsProvider, (_, _) {});
      await container.read(myProjectsProvider.future);
      expect(
        container.read(analyticsProjectsProvider).value!.map((p) => p.id),
        unorderedEquals(['act1', 'don1']),
      );
    });
  });

  group('screens show 100 % and a full bar for completed projects', () {
    testWidgets('Completed projects: the completed card shows 100 %, the '
        '"all tasks done" one its real 100 %, neither is Overdue', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(420, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Real progress 50 % and a passed deadline: would be "Overdue 50 %"
      // if it weren't completed.
      final done = _completed(
        testProject(
          id: 'don1',
          name: 'Done One',
          deadline: DateTime(2026, 10, 1),
        ),
      );
      await tester.pumpWidget(
        _scope(
          projects: FakeProjectRepository([done]),
          tasks: _halfDone(['don1']),
          child: const CompletedProjectsScreen(adminView: true),
        ),
      );
      await tester.pumpAndSettle();
      final card = find.byKey(const ValueKey('completed-marked'));
      expect(
        find.descendant(of: card, matching: find.text('100%')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('50%')),
        findsNothing,
      );
      expect(_bars(tester, card), [1.0]);
      expect(find.text('Overdue'), findsNothing);
      expect(
        find.descendant(of: card, matching: find.text('Completed')),
        findsOneWidget,
      );
    });

    testWidgets('detail: completed shows 100 % and a full bar; reopening '
        'shows the real 50 % again', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final projects = FakeProjectRepository([
        _completed(testProject(id: 'abcd1234')),
      ]);
      final tasks = _halfDone(['abcd1234']);
      await tester.pumpWidget(
        _scope(
          projects: projects,
          tasks: tasks,
          child: const ProjectDetailScreen(projectId: 'abcd1234'),
        ),
      );
      await tester.pumpAndSettle();
      final summary = find.byType(ListView).first;
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('50%'), findsNothing);
      expect(_bars(tester, summary).first, 1.0);

      await tester.tap(find.byKey(const ValueKey('project-detail-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reopen project'));
      await tester.pumpAndSettle();
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('100%'), findsNothing);
      expect(_bars(tester, summary).first, 0.5);
      // Tasks untouched throughout.
      expect(tasks.calls, isEmpty);
    });

    testWidgets('an active project shows its real progress, not 100 %', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _scope(
          projects: FakeProjectRepository([testProject(id: 'abcd1234')]),
          tasks: _halfDone(['abcd1234']),
          child: const ProjectDetailScreen(projectId: 'abcd1234'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('100%'), findsNothing);
      expect(_bars(tester, find.byType(ListView).first).first, 0.5);
    });
  });
}
