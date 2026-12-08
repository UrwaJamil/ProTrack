import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/core/responsive.dart';
import 'package:team_project_manager/core/widgets/pill_toggle.dart';
import 'package:team_project_manager/core/widgets/sticker_image.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_leave_repository.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/features/home/presentation/home_paths.dart';
import 'package:team_project_manager/features/home/presentation/home_routes.dart';
import 'package:team_project_manager/features/leave/data/leave_repository.dart';
import 'package:team_project_manager/features/leave/data/leave_request.dart';
import 'package:team_project_manager/features/leave/data/leave_type.dart';
import 'package:team_project_manager/features/profile/presentation/widgets/profile_header.dart';

import 'package:team_project_manager/features/projects/application/project_filters.dart';
import 'package:team_project_manager/features/projects/data/project.dart';
import 'package:team_project_manager/features/projects/data/project_repository.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/projects/presentation/projects_overview_screen.dart';
import 'package:team_project_manager/features/projects/presentation/widgets/projects_header.dart';
import 'package:team_project_manager/features/tasks/data/task_repository.dart';
import 'package:team_project_manager/features/tasks/data/task_status.dart';

import '../support/fake_projects.dart';
import '../support/fake_tasks.dart';
import '../support/people.dart';
import '../support/project_fixtures.dart';
import '../support/task_fixtures.dart';

final _today = DateTime(2026, 10, 15);

/// On Track (active), Running Late (overdue), All Done (every task done,
/// still active), Old Stuff (archived), Shipped It (completed).
List<Project> _projects() => [
  testProject(id: 'aaaa1', name: 'On Track', deadline: DateTime(2026, 12, 1)),
  testProject(
    id: 'bbbb2',
    name: 'Running Late',
    deadline: DateTime(2026, 10, 1),
  ),
  testProject(id: 'eeee5', name: 'All Done', deadline: DateTime(2026, 11, 1)),
  testProject(id: 'cccc3', name: 'Old Stuff', status: ProjectStatus.archived),
  testProject(
    id: 'dddd4',
    name: 'Shipped It',
  ).withStatus(ProjectStatus.completed, completedAt: DateTime(2026, 10, 10)),
];

LeaveRequest _pending(String id, String userId) => LeaveRequest(
  id: id,
  userId: userId,
  type: LeaveType.casual,
  fromDate: DateTime(2026, 10, 20),
  toDate: DateTime(2026, 10, 21),
  halfDay: false,
  reason: '',
  workingDays: 2,
  status: LeaveStatus.pending,
  approverIds: const ['admin'],
  createdAt: DateTime(2026, 10, 10),
);

typedef _Fakes = ({PreviewLeaveRepository leave});

Future<_Fakes> _pump(
  WidgetTester tester, {
  bool admin = true,
  List<Project>? projects,
  List<LeaveRequest> leave = const [],
  Size size = const Size(390, 2600),
  double textScale = 1,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final leaveRepo = PreviewLeaveRepository(requests: leave);
  final home = admin ? '/leader/projects' : '/member/projects';
  Widget stub(String label) => Scaffold(body: Text(label));
  final router = GoRouter(
    initialLocation: home,
    routes: [
      GoRoute(
        path: home,
        builder: (_, _) =>
            Scaffold(body: ProjectsOverviewScreen(adminView: admin)),
      ),
      // The real Completed projects screens (from Home's routes).
      ...homeRoutes().where((r) => r.path.endsWith('/completed')),
      // The other Home targets, as stubs naming the screen.
      GoRoute(
        path: '/leader/leave/new',
        builder: (_, _) => stub('Form (Admin)'),
      ),
      GoRoute(
        path: '/member/leave/new',
        builder: (_, _) => stub('Form (Member)'),
      ),
      GoRoute(
        path: '/leader/leave',
        builder: (_, _) => stub('Leave management'),
      ),
      GoRoute(
        path: '/member/leave',
        builder: (_, _) => stub('My leaves screen'),
      ),
      GoRoute(
        path: '/leader/projects/new',
        builder: (_, _) => stub('Create project'),
      ),
      GoRoute(
        path: '/leader/projects/:id',
        builder: (_, s) => stub('Detail ${s.pathParameters['id']}'),
      ),
      GoRoute(
        path: '/member/projects/:id',
        builder: (_, s) => stub('Detail ${s.pathParameters['id']}'),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        projectRepositoryProvider.overrideWithValue(
          FakeProjectRepository(projects ?? _projects()),
        ),
        taskRepositoryProvider.overrideWithValue(
          FakeTaskRepository([
            testTask(id: 't1', projectId: 'aaaa1'),
            testTask(
              id: 't2',
              projectId: 'eeee5',
              status: TaskStatus.completed,
            ),
            testTask(
              id: 't3',
              projectId: 'eeee5',
              status: TaskStatus.completed,
            ),
          ]),
        ),
        userRepositoryProvider.overrideWithValue(testUsers()),
        leaveRepositoryProvider.overrideWithValue(leaveRepo),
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
  return (leave: leaveRepo);
}

Finder _chip(String label, int count) =>
    find.bySemanticsLabel('$label, $count');

double _top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

void main() {
  group('Home order', () {
    testWidgets('Admin: Leave, Create, Projects + toggle + chips, cards, '
        'Completed', (tester) async {
      await _pump(tester);
      final order = [
        find.byKey(const ValueKey('home-leave-banner')),
        find.byKey(const ValueKey('home-create-box')),
        find.text('Projects'),
        find.text('All Projects'),
        _chip('All', 3),
        find.text('On Track'),
        find.byKey(const ValueKey('home-completed-box')),
      ];
      for (final f in order) {
        expect(f, findsOneWidget);
      }
      final ys = [for (final f in order) _top(tester, f)];
      expect(ys, orderedEquals([...ys]..sort()));
      // "N active": On Track + All Done (not overdue, not archived).
      expect(find.text('2 active'), findsOneWidget);
      expect(find.text('Admin View'), findsOneWidget);
      // The Create box replaced the floating New Project button.
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('New Project'), findsNothing);
    });

    testWidgets('Member: Leave (My leaves), no Create box, Projects, '
        'Completed', (tester) async {
      await _pump(tester, admin: false);
      expect(find.byKey(const ValueKey('home-leave-banner')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-create-box')), findsNothing);
      expect(find.text('Approve requests'), findsNothing);
      expect(find.text('My leaves'), findsOneWidget);
      // Same All / My Projects toggle as the Admin's (Member: mine = with
      // a task assigned to me).
      expect(find.text('All Projects'), findsOneWidget);
      expect(find.text('Admin View'), findsNothing);
      expect(_chip('All', 3), findsOneWidget);
      expect(
        _top(tester, find.text('Projects')),
        lessThan(
          _top(tester, find.byKey(const ValueKey('home-completed-box'))),
        ),
      );
    });
  });

  group('Leave banner', () {
    testWidgets('Apply leave opens the form (Admin and Member)', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('home-apply-leave')));
      await tester.pumpAndSettle();
      expect(find.text('Form (Admin)'), findsOneWidget);

      await _pump(tester, admin: false);
      await tester.tap(find.byKey(const ValueKey('home-apply-leave')));
      await tester.pumpAndSettle();
      expect(find.text('Form (Member)'), findsOneWidget);
    });

    testWidgets('Admin: Approve requests shows the live pending count', (
      tester,
    ) async {
      final fakes = await _pump(
        tester,
        leave: [_pending('l1', 'member1'), _pending('l2', 'member2')],
      );
      final badge = find.byKey(const ValueKey('home-approve-badge'));
      expect(
        find.descendant(of: badge, matching: find.text('2')),
        findsOneWidget,
      );
      // One is cancelled by its requester: the count follows live.
      await fakes.leave.cancel('l1');
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: badge, matching: find.text('1')),
        findsOneWidget,
      );
      await fakes.leave.cancel('l2');
      await tester.pumpAndSettle();
      expect(badge, findsNothing); // hidden at 0

      await tester.tap(find.byKey(const ValueKey('home-approve-requests')));
      await tester.pumpAndSettle();
      expect(find.text('Leave management'), findsOneWidget);
    });

    testWidgets('Member: My leaves opens the overview (no badge)', (
      tester,
    ) async {
      await _pump(tester, admin: false, leave: [_pending('l1', 'member1')]);
      expect(find.byKey(const ValueKey('home-approve-badge')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('home-my-leaves')));
      await tester.pumpAndSettle();
      expect(find.text('My leaves screen'), findsOneWidget);
    });
  });

  testWidgets('the real pushed Leave screens (no longer tabs) open with '
      'their app bars', (tester) async {
    for (final (admin, path, title) in [
      (true, '/leader/leave', 'Leave requests'),
      (false, '/member/leave', 'My leaves'),
    ]) {
      tester.view.physicalSize = const Size(390, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: path,
        routes: [
          ...homeRoutes(),
          GoRoute(path: '/', builder: (_, _) => const SizedBox()),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            projectRepositoryProvider.overrideWithValue(
              FakeProjectRepository(_projects()),
            ),
            taskRepositoryProvider.overrideWithValue(FakeTaskRepository()),
            userRepositoryProvider.overrideWithValue(testUsers()),
            leaveRepositoryProvider.overrideWithValue(
              PreviewLeaveRepository(requests: [_pending('l1', 'member1')]),
            ),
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
      expect(find.widgetWithText(AppBar, title), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Create opens the create-project flow', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('home-create-project')));
    await tester.pumpAndSettle();
    expect(find.text('Create project'), findsOneWidget);
  });

  testWidgets('the filter chips still filter', (tester) async {
    await _pump(tester);
    expect(_chip('Active', 2), findsOneWidget);
    expect(_chip('Overdue', 1), findsOneWidget);
    expect(_chip('Archived', 1), findsOneWidget);
    // "All (3)"-style labels are wider: scroll Overdue into view too.
    await tester.ensureVisible(_chip('Overdue', 1));
    await tester.pumpAndSettle();
    await tester.tap(_chip('Overdue', 1));
    await tester.pumpAndSettle();
    expect(find.text('Running Late'), findsOneWidget);
    expect(find.text('On Track'), findsNothing);
    // The chips row scrolls sideways: bring Archived into view first.
    await tester.ensureVisible(_chip('Archived', 1));
    await tester.pumpAndSettle();
    await tester.tap(_chip('Archived', 1));
    await tester.pumpAndSettle();
    expect(find.text('Old Stuff'), findsOneWidget);
  });

  testWidgets(
    '"View" opens Completed projects: only completed ones (no archived, '
    'no all-tasks-done active ones), read-only cards that open the project',
    (tester) async {
      await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('home-view-record')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Completed projects'), findsOneWidget);
      expect(find.text('Completed (1)'), findsOneWidget);
      expect(find.text('Shipped It'), findsOneWidget);
      expect(find.text('Old Stuff'), findsNothing);
      expect(find.text('Archived (1)'), findsNothing);
      expect(find.text('All Done'), findsNothing);
      expect(find.text('On Track'), findsNothing);
      // Read-only: the menu offers "View details" (and no Archive).
      await tester.tap(find.byTooltip('More actions for Shipped It'));
      await tester.pumpAndSettle();
      expect(find.text('View details'), findsOneWidget);
      expect(find.text('Archive'), findsNothing);
      await tester.tap(find.text('View details'));
      await tester.pumpAndSettle();
      expect(find.text('Detail dddd4'), findsOneWidget);
    },
  );

  testWidgets('Completed projects: empty state', (tester) async {
    await _pump(tester, projects: [_projects().first]);
    await tester.tap(find.byKey(const ValueKey('home-view-record')));
    await tester.pumpAndSettle();
    expect(find.text('No completed projects yet'), findsOneWidget);
  });

  test('splitProjects: an all-tasks-done active project stays live (Active), '
      'only the completed one is in completed, archived only in archived', () {
    final s = splitProjects(
      _projects(),
      today: _today,
      progressOf: (p) => p.id == 'eeee5' ? 100 : 40,
    );
    expect(s.live.map((p) => p.name), ['On Track', 'Running Late', 'All Done']);
    expect(s.active.map((p) => p.name), ['On Track', 'All Done']);
    expect(s.overdue.map((p) => p.name), ['Running Late']);
    expect(s.completed.map((p) => p.name), ['Shipped It']);
    expect(s.archived.map((p) => p.name), ['Old Stuff']);
  });

  group('no overflow at 360 px and text scale 1.3', () {
    for (final admin in [true, false]) {
      for (final dark in [false, true]) {
        testWidgets('${admin ? 'Admin' : 'Member'} · '
            '${dark ? 'dark' : 'light'}', (tester) async {
          await _pump(
            tester,
            admin: admin,
            size: const Size(360, 3200),
            textScale: 1.3,
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            leave: [_pending('l1', 'member1')],
          );
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('home-completed-box')),
            findsOneWidget,
          );
        });
      }
    }
  });

  group('Home theme tokens', () {
    const navy = Color(0xFF27374D);
    const white = Color(0xFFFFFFFF);

    BoxDecoration boxDecoration(WidgetTester tester, String key) =>
        tester
                .widget<Container>(
                  find
                      .descendant(
                        of: find.byKey(ValueKey(key)),
                        matching: find.byType(Container),
                      )
                      .first,
                )
                .decoration!
            as BoxDecoration;

    ButtonStyle styleOf(WidgetTester tester, String key) =>
        tester.widget<ButtonStyleButton>(find.byKey(ValueKey(key))).style!;

    /// The color a button's label is actually painted in.
    Color? labelColor(WidgetTester tester, String key, String label) => tester
        .widget<RichText>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byWidgetPredicate(
              (w) => w is RichText && w.text.toPlainText() == label,
            ),
          ),
        )
        .text
        .style
        ?.color;

    Color? textColor(WidgetTester tester, String text) =>
        tester.widget<Text>(find.text(text)).style!.color;

    Finder badge() => find.byKey(const ValueKey('home-approve-badge'));

    TextStyle badgeText(WidgetTester tester) => tester
        .widget<Text>(find.descendant(of: badge(), matching: find.byType(Text)))
        .style!;

    testWidgets('light: pastel boxes, navy text and buttons (unchanged)', (
      tester,
    ) async {
      await _pump(tester, leave: [_pending('l1', 'member1')]);
      for (final (key, bg, border) in [
        ('home-leave-banner', const Color(0xFFFFF3C4), const Color(0xFFD9A81E)),
        ('home-create-box', const Color(0xFFD8F5EA), const Color(0xFF2FA37F)),
        (
          'home-completed-box',
          const Color(0xFFDCEFFC),
          const Color(0xFF3B8FC4),
        ),
      ]) {
        expect(boxDecoration(tester, key).color, bg, reason: key);
        // A deeper shade of the box color, 1.2 px (as in dark mode).
        expect(
          boxDecoration(tester, key).border,
          Border.all(color: border, width: 1.2),
          reason: key,
        );
      }
      for (final t in ['Leave', 'Start something new', 'Completed projects']) {
        expect(textColor(tester, t), navy, reason: t);
      }
      expect(
        textColor(tester, 'Time off, requests and approvals'),
        const Color(0xFF5B6B7D),
      );
      for (final (key, label) in [
        ('home-apply-leave', 'Apply leave'),
        ('home-create-project', 'Create'),
        ('home-view-record', 'View'),
      ]) {
        expect(styleOf(tester, key).backgroundColor!.resolve({}), navy);
        expect(labelColor(tester, key, label), white, reason: key);
      }
      final approve = styleOf(tester, 'home-approve-requests');
      expect(approve.backgroundColor!.resolve({}), white);
      expect(approve.side!.resolve({}), const BorderSide(color: navy));
      expect(
        labelColor(tester, 'home-approve-requests', 'Approve requests'),
        navy,
      );
      expect(
        (tester.widget<Container>(badge()).decoration! as BoxDecoration).color,
        const Color(0xFFFF7A6B),
      );
      // Stickers sit directly on the box; the card menu stays horizontal.
      expect(find.byKey(const ValueKey('home-sticker-chip')), findsNothing);
      expect(find.byIcon(Icons.more_horiz), findsWidgets);
      expect(find.byKey(const ValueKey('project-due-chip')), findsNothing);
    });

    testWidgets('dark: the three boxes use their accent tokens', (
      tester,
    ) async {
      await _pump(
        tester,
        theme: AppTheme.darkTheme,
        leave: [_pending('l1', 'member1')],
      );
      for (final (key, bg, border, subtitle, subtitleColor) in [
        (
          'home-leave-banner',
          const Color(0xFF2B2112),
          const Color(0xB3FFC93C),
          'Time off, requests and approvals',
          const Color(0xFFD9C79A),
        ),
        (
          'home-create-box',
          const Color(0xFF11271F),
          const Color(0xB34CD6A8),
          'Create a project for your team',
          const Color(0xFF9FD9C2),
        ),
        (
          'home-completed-box',
          const Color(0xFF12243A),
          const Color(0xB35BB8F0),
          '1 project · see your finished work',
          const Color(0xFF9CC3E6),
        ),
      ]) {
        final d = boxDecoration(tester, key);
        expect(d.color, bg, reason: key);
        expect(d.border, Border.all(color: border, width: 1.2), reason: key);
        expect(d.borderRadius, BorderRadius.circular(20), reason: key);
        expect(textColor(tester, subtitle), subtitleColor, reason: key);
      }
      for (final t in ['Leave', 'Start something new', 'Completed projects']) {
        expect(textColor(tester, t), const Color(0xFFF2F5F8), reason: t);
      }

      // Solid accent buttons with their dark text (painted, not just set).
      for (final (key, label, fill, text) in [
        (
          'home-apply-leave',
          'Apply leave',
          const Color(0xFFFFC93C),
          const Color(0xFF1A1405),
        ),
        (
          'home-create-project',
          'Create',
          const Color(0xFF4CD6A8),
          const Color(0xFF06261B),
        ),
        (
          'home-view-record',
          'View',
          const Color(0xFF5BB8F0),
          const Color(0xFF06223A),
        ),
      ]) {
        final s = styleOf(tester, key);
        expect(s.backgroundColor!.resolve({}), fill, reason: key);
        expect(s.minimumSize!.resolve({})!.height, 44, reason: key);
        expect(labelColor(tester, key, label), text, reason: key);
      }

      // Approve requests: transparent, 1.5 px yellow border, cream text.
      final approve = styleOf(tester, 'home-approve-requests');
      expect(approve.backgroundColor!.resolve({}), Colors.transparent);
      expect(
        approve.side!.resolve({}),
        const BorderSide(color: Color(0xFFFFC93C), width: 1.5),
      );
      expect(
        labelColor(tester, 'home-approve-requests', 'Approve requests'),
        const Color(0xFFFFE9A8),
      );

      // Coral badge, white bold text, on the button's top-right corner.
      expect(
        (tester.widget<Container>(badge()).decoration! as BoxDecoration).color,
        const Color(0xFFFF6B5B),
      );
      expect(badgeText(tester).color, white);
      expect(badgeText(tester).fontWeight, FontWeight.w800);
      final button = tester.getRect(
        find.byKey(const ValueKey('home-approve-requests')),
      );
      final dot = tester.getRect(badge());
      expect(dot.center.dx, closeTo(button.right, 12));
      expect(dot.center.dy, closeTo(button.top, 12));
    });

    testWidgets('dark: each sticker sits on a white rounded chip', (
      tester,
    ) async {
      await _pump(tester, theme: AppTheme.darkTheme);
      final chips = find.byKey(const ValueKey('home-sticker-chip'));
      expect(chips, findsNWidgets(3));
      for (final e in chips.evaluate()) {
        final c = e.widget as Container;
        final d = c.decoration! as BoxDecoration;
        expect(d.color, white);
        expect(d.borderRadius, BorderRadius.circular(16));
        expect(tester.getSize(find.byWidget(c)), const Size(64, 64));
      }
    });

    testWidgets('Member, dark: My leaves is the yellow outlined button', (
      tester,
    ) async {
      await _pump(tester, admin: false, theme: AppTheme.darkTheme);
      final s = styleOf(tester, 'home-my-leaves');
      expect(s.backgroundColor!.resolve({}), Colors.transparent);
      expect(
        s.side!.resolve({}),
        const BorderSide(color: Color(0xFFFFC93C), width: 1.5),
      );
      expect(
        labelColor(tester, 'home-my-leaves', 'My leaves'),
        const Color(0xFFFFE9A8),
      );
    });

    for (final dark in [false, true]) {
      testWidgets('filter chips read "All (3)", counts in the label '
          '(${dark ? 'dark' : 'light'})', (tester) async {
        await _pump(
          tester,
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        );
        expect(find.text('All (3)'), findsOneWidget);
        expect(find.text('Active (2)'), findsOneWidget);
        expect(find.text('Overdue (1)'), findsOneWidget);
        expect(find.text('Archived (1)'), findsOneWidget);
        // No separate count bubble any more.
        expect(find.text('3'), findsNothing);
      });

      testWidgets('Admin View sits at the far right of the heading row '
          '(${dark ? 'dark' : 'light'})', (tester) async {
        await _pump(
          tester,
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        );
        final adminKey = find.byKey(const ValueKey('projects-admin-view'));
        // In the heading row, not on a line of its own.
        expect(
          find.descendant(of: find.byType(ProjectsHeader), matching: adminKey),
          findsOneWidget,
        );
        final header = tester.getRect(find.byType(ProjectsHeader));
        final heading = tester.getRect(find.text('Projects'));
        final count = tester.getRect(
          find.byKey(const ValueKey('projects-active-count')),
        );
        final admin = tester.getRect(adminKey);
        // Right of "Projects" and the "N active" chip, flush with the
        // row's right edge, vertically within the row. (The test font is
        // very wide, so "N active" may wrap under "Projects" here.)
        expect(admin.left, greaterThan(heading.right));
        expect(admin.left, greaterThan(count.right));
        expect(admin.right, closeTo(header.right, 0.5));
        expect(admin.top, greaterThanOrEqualTo(header.top));
        expect(admin.bottom, lessThanOrEqualTo(header.bottom));
      });
    }

    testWidgets('dark: Projects area tokens', (tester) async {
      await _pump(tester, theme: AppTheme.darkTheme);
      final theme = Theme.of(
        tester.element(find.byType(ProjectsOverviewScreen)),
      );
      expect(theme.scaffoldBackgroundColor, const Color(0xFF0E1826));
      expect(theme.colorScheme.surface, const Color(0xFF131F30));

      Material chipMaterial(String text) => tester.widget<Material>(
        find
            .ancestor(of: find.text(text), matching: find.byType(Material))
            .first,
      );
      expect(chipMaterial('All (3)').color, const Color(0xFF93AFC6));
      expect(textColor(tester, 'All (3)'), const Color(0xFF0E1826));
      expect(chipMaterial('Active (2)').color, const Color(0xFF131F30));
      expect(textColor(tester, 'Active (2)'), const Color(0xFFC5D2DE));
      expect(textColor(tester, 'Overdue (1)'), const Color(0xFFFF6B5B));

      expect(find.byIcon(Icons.more_vert), findsWidgets);
      expect(find.byKey(const ValueKey('project-due-chip')), findsWidgets);
      final bars = tester.widgetList<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bars.map((b) => b.backgroundColor).toSet(), {
        const Color(0xFF22314A),
      });
    });

    test('light HomeColors has no dark-only tokens', () {
      const l = HomeColors.light;
      expect([
        // (The box borders exist in light too, by design.)
        l.stickerChip, l.cardBorder, l.toggleSelected, l.onToggleSelected,
        l.chipSelected, l.onChipSelected, l.chipForeground,
        l.chipDanger, l.activePillBackground, l.progressTrack,
        l.dueChipBackground, l.cardMenu, l.navTopBorder, l.navDot,
      ], everyElement(isNull));
    });

    test('dark text contrast is at least 4.5:1', () {
      double ratio(Color a, Color b) {
        final la = a.computeLuminance(), lb = b.computeLuminance();
        final (hi, lo) = la > lb ? (la, lb) : (lb, la);
        return (hi + 0.05) / (lo + 0.05);
      }

      const h = HomeColors.dark;
      final pairs = {
        for (final (n, b) in [
          ('leave', h.leave),
          ('create', h.create),
          ('completed', h.completed),
        ]) ...{
          '$n title': (b.title, b.background),
          '$n subtitle': (b.subtitle, b.background),
          '$n button': (b.onButton, b.button),
        },
        'secondary button': (h.secondaryForeground, h.leave.background),
        'selected chip': (h.onChipSelected!, h.chipSelected!),
        'unselected chip': (h.chipForeground!, h.chipBackground!),
        'overdue chip': (h.chipDanger!, h.chipBackground!),
        'toggle selected': (h.onToggleSelected!, h.toggleSelected!),
        'toggle unselected': (h.toggleUnselected!, h.toggleTrack!),
        'active pill': (h.activePillForeground!, h.activePillBackground!),
        'due chip': (h.dueChipForeground!, h.dueChipBackground!),
        'active chip': (h.activeChipText, h.activeChipBackground),
      };
      for (final MapEntry(key: name, value: (fg, bg)) in pairs.entries) {
        expect(ratio(fg, bg), greaterThanOrEqualTo(4.5), reason: name);
      }
    });
  });

  group('dark borders', () {
    const border = Color(0x5993AFC6); // #93AFC6 at 35 %
    const chrome = Color(0x4793AFC6); // #93AFC6 at 28 %

    test('the dark border tokens', () {
      const h = HomeColors.dark;
      expect(h.borderWidth, 1.2);
      expect(HomeColors.light.borderWidth, 1);
      for (final c in [h.cardBorder, h.toggleBorder, h.chipBorder]) {
        expect(c, border);
      }
      expect(h.navTopBorder, chrome);
      expect(AppColors.dark.sidebarBorder, chrome); // app bar bottom line
      expect(h.leave.border, AppPalette.yellow.withAlpha(0xB3));
      expect(h.create.border, AppPalette.mint.withAlpha(0xB3));
      expect(h.completed.border, AppPalette.sky.withAlpha(0xB3));
    });

    testWidgets('applied to the boxes, cards, toggle and unselected chips', (
      tester,
    ) async {
      await _pump(tester, theme: AppTheme.darkTheme);
      const h = HomeColors.dark;

      // The three boxes: equal 1.2 px accent borders on the outer box.
      for (final (key, color) in [
        ('home-leave-banner', h.leave.border!),
        ('home-create-box', h.create.border!),
        ('home-completed-box', h.completed.border!),
      ]) {
        final d =
            tester
                    .widget<Container>(
                      find
                          .descendant(
                            of: find.byKey(ValueKey(key)),
                            matching: find.byType(Container),
                          )
                          .first,
                    )
                    .decoration!
                as BoxDecoration;
        expect(d.border, Border.all(color: color, width: 1.2), reason: key);
      }

      // Project cards: the Material's shape side.
      final cardShapes = tester
          .widgetList<Material>(find.byType(Material))
          .map((m) => m.shape)
          .whereType<RoundedRectangleBorder>()
          .where(
            (s) =>
                s.borderRadius == const BorderRadius.all(Radius.circular(20)),
          )
          .toList();
      expect(cardShapes, isNotEmpty);
      for (final s in cardShapes) {
        expect(s.side, const BorderSide(color: border, width: 1.2));
      }

      // The All / My Projects toggle container.
      final toggle =
          tester
                  .widget<Container>(
                    find
                        .descendant(
                          of: find.byType(PillToggle<ProjectScope>),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expect(toggle.border, Border.all(color: border, width: 1.2));

      // An unselected chip.
      final chip = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('Active (2)'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(
        (chip.shape! as RoundedRectangleBorder).side,
        const BorderSide(color: border, width: 1.2),
      );

      // The due-date chips.
      for (final e
          in find.byKey(const ValueKey('project-due-chip')).evaluate()) {
        final d = (e.widget as Container).decoration! as BoxDecoration;
        expect(d.border, Border.all(color: border, width: 1.2));
      }
    });

    testWidgets('light: cards get the 1 px navy-14 % edge', (tester) async {
      await _pump(tester);
      final shapes = tester
          .widgetList<Material>(find.byType(Material))
          .map((m) => m.shape)
          .whereType<RoundedRectangleBorder>()
          .where(
            (s) =>
                s.borderRadius == const BorderRadius.all(Radius.circular(20)),
          );
      expect(shapes, isNotEmpty);
      expect(
        shapes.every(
          (s) => s.side == const BorderSide(color: Color(0x1F27374D)),
        ),
        isTrue,
      );
    });
  });

  group('box borders and shadows', () {
    BoxDecoration outer(WidgetTester tester, String key) =>
        tester
                .widget<Container>(
                  find
                      .descendant(
                        of: find.byKey(ValueKey(key)),
                        matching: find.byType(Container),
                      )
                      .first,
                )
                .decoration!
            as BoxDecoration;

    const keys = ['home-leave-banner', 'home-create-box', 'home-completed-box'];

    testWidgets('light: deep-shade 1.2 px borders and the two-layer navy '
        'card shadow on each box', (tester) async {
      await _pump(tester);
      for (final (key, border) in [
        ('home-leave-banner', const Color(0xFFD9A81E)),
        ('home-create-box', const Color(0xFF2FA37F)),
        ('home-completed-box', const Color(0xFF3B8FC4)),
      ]) {
        final d = outer(tester, key);
        expect(d.border, Border.all(color: border, width: 1.2), reason: key);
        expect(d.borderRadius, BorderRadius.circular(20), reason: key);
        expect(d.boxShadow, const [
          BoxShadow(
            color: Color(0x3327374D), // navy 20 %
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
          BoxShadow(
            color: Color(0x1F27374D), // navy 12 %
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ], reason: key);
      }
    });

    testWidgets('dark: the two-layer black card shadow plus a faint glow of '
        'each box accent; borders unchanged', (tester) async {
      await _pump(tester, theme: AppTheme.darkTheme);
      for (final (key, glow, border) in [
        ('home-leave-banner', const Color(0x1FFFC93C), const Color(0xB3FFC93C)),
        ('home-create-box', const Color(0x1F4CD6A8), const Color(0xB34CD6A8)),
        (
          'home-completed-box',
          const Color(0x1F5BB8F0),
          const Color(0xB35BB8F0),
        ),
      ]) {
        final d = outer(tester, key);
        expect(d.border, Border.all(color: border, width: 1.2), reason: key);
        expect(d.boxShadow, [
          const BoxShadow(
            color: Color(0x8C000000), // black 55 %
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
          const BoxShadow(
            color: Color(0x59000000), // black 35 %
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
          BoxShadow(color: glow, blurRadius: 18, offset: const Offset(0, 4)),
        ], reason: key);
      }
    });

    for (final dark in [false, true]) {
      testWidgets('every box has a shadow, and nothing above it clips '
          '(${dark ? 'dark' : 'light'})', (tester) async {
        await _pump(
          tester,
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        );
        for (final key in keys) {
          expect(outer(tester, key).boxShadow, isNotEmpty, reason: key);
          // No clipping ancestor (the scroll view's overscroll ClipRect is
          // there but takes the list's Clip.none).
          final clips = find
              .ancestor(
                of: find.byKey(ValueKey(key)),
                matching: find.byWidgetPredicate(
                  (w) => w is ClipRRect || w is ClipRect || w is ClipPath,
                ),
              )
              .evaluate()
              .map(
                (e) => switch (e.widget) {
                  ClipRRect(:final clipBehavior) => clipBehavior,
                  ClipRect(:final clipBehavior) => clipBehavior,
                  ClipPath(:final clipBehavior) => clipBehavior,
                  _ => Clip.none,
                },
              );
          expect(clips, everyElement(Clip.none), reason: key);
        }
        // The Home list itself doesn't clip the shadows at its edges.
        expect(
          tester
              .widget<ListView>(find.byKey(const ValueKey('home-scroll')))
              .clipBehavior,
          Clip.none,
        );
      });
    }
  });

  group('Completed box "View" button', () {
    testWidgets('label "View" + chevron, full label for screen readers '
        'and the tooltip', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      final button = find.byKey(const ValueKey('home-view-record'));
      expect(
        find.descendant(of: button, matching: find.text('View')),
        findsOneWidget,
      );
      expect(find.text('View record'), findsNothing);
      expect(
        find.descendant(of: button, matching: find.byIcon(Icons.chevron_right)),
        findsOneWidget,
      );
      expect(find.byTooltip('View completed projects'), findsOneWidget);
      expect(
        tester.getSemantics(button),
        matchesSemantics(
          label: 'View completed projects',
          isButton: true,
          hasTapAction: true,
          hasFocusAction: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('compact: 16 px side padding, min height 44; the title '
        'gets the freed room and stays on one line', (tester) async {
      // 800 px: wide enough for the title on one line even in the test
      // font (every glyph is a full square).
      await _pump(tester, size: const Size(800, 2600));
      final button = find.byKey(const ValueKey('home-view-record'));
      final style = tester.widget<FilledButton>(button).style!;
      final padding = style.padding!.resolve({})! as EdgeInsets;
      expect(padding.horizontal, 16);
      expect(style.minimumSize!.resolve({})!.height, 44);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
      // Just "View" + 2 px + the 18 px chevron + 16 px padding.
      final label = tester.getSize(
        find.descendant(of: button, matching: find.text('View')),
      );
      expect(tester.getSize(button).width, closeTo(label.width + 36, 1));
      final title = find.text('Completed projects');
      final line = tester.getSize(find.text('Start something new')).height;
      expect(tester.getSize(title).height, closeTo(line, 1));
      _expectViewBeside(tester);
    });

    for (final dark in [false, true]) {
      for (final admin in [true, false]) {
        testWidgets('320 px x1.3 ${dark ? 'dark' : 'light'} '
            '${admin ? 'Admin' : 'Member'}: no overflow, "View" stays on '
            'the title row', (tester) async {
          await _pump(
            tester,
            admin: admin,
            size: const Size(320, 5200),
            textScale: 1.3,
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          );
          expect(tester.takeException(), isNull);
          _expectViewBeside(tester);
          final button = find.byKey(const ValueKey('home-view-record'));
          final box = tester.getRect(
            find.byKey(const ValueKey('home-completed-box')),
          );
          expect(tester.getRect(button).right, lessThanOrEqualTo(box.right));
          expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
          // The title wraps to at most two lines, never cut.
          final title = tester.widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('home-completed-box')),
              matching: find.byKey(const ValueKey('home-box-title')),
            ),
          );
          expect(title.data, 'Completed projects');
          expect(title.maxLines, 2);
        });
      }
    }
  });

  group('responsive Home', () {
    for (final width in [320.0, 360.0, 411.0, 800.0, 1200.0]) {
      for (final scale in [1.0, 1.5]) {
        for (final dark in [false, true]) {
          for (final admin in [true, false]) {
            testWidgets('no overflow: ${width.toInt()} px · x$scale · '
                '${dark ? 'dark' : 'light'} · '
                '${admin ? 'Admin' : 'Member'}', (tester) async {
              await _pump(
                tester,
                admin: admin,
                size: Size(width, 5200),
                textScale: scale,
                theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                leave: [_pending('l1', 'member1')],
              );
              expect(tester.takeException(), isNull);
              expect(
                find.byKey(const ValueKey('home-completed-box')),
                findsOneWidget,
              );
            });
          }
        }
      }
    }

    testWidgets('320 px at x1.5: the Leave buttons stay side by side; the '
        'Create button moves under the text, "View" stays beside it', (
      tester,
    ) async {
      await _pump(
        tester,
        size: const Size(320, 5200),
        textScale: 1.5,
        theme: AppTheme.darkTheme,
        leave: [_pending('l1', 'member1')],
      );
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('home-leave-actions-row')),
        findsOneWidget,
      );
      final apply = tester.getRect(
        find.byKey(const ValueKey('home-apply-leave')),
      );
      final approve = tester.getRect(
        find.byKey(const ValueKey('home-approve-requests')),
      );
      expect(approve.top, apply.top);
      expect(approve.left, greaterThan(apply.right));
      expect(approve.width, closeTo(apply.width, 0.5));
      expect(apply.height, greaterThanOrEqualTo(44));
      // The count badge stays on Approve requests' top-right corner.
      final badge = tester.getRect(
        find.byKey(const ValueKey('home-approve-badge')),
      );
      expect(badge.center.dx, closeTo(approve.right, 12));
      expect(badge.center.dy, closeTo(approve.top, 12));
      expect(
        find.byKey(const ValueKey('home-box-action-below')),
        findsOneWidget,
      );
      _expectViewBeside(tester);
      // The dark sticker chip shrinks to 56 px on compact phones.
      expect(
        tester.getSize(find.byKey(const ValueKey('home-sticker-chip')).first),
        const Size(56, 56),
      );
    });

    for (final width in [320.0, 360.0, 411.0, 800.0]) {
      for (final scale in [1.0, 1.3]) {
        for (final admin in [true, false]) {
          for (final dark in [false, true]) {
            testWidgets('Leave buttons in one row, equal width: '
                '${width.toInt()} px · x$scale · '
                '${admin ? 'Admin' : 'Member'} · '
                '${dark ? 'dark' : 'light'}', (tester) async {
              await _pump(
                tester,
                admin: admin,
                size: Size(width, 5200),
                textScale: scale,
                theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                leave: [_pending('l1', 'member1')],
              );
              expect(tester.takeException(), isNull);
              final apply = tester.getRect(
                find.byKey(const ValueKey('home-apply-leave')),
              );
              final other = tester.getRect(
                find.byKey(
                  ValueKey(admin ? 'home-approve-requests' : 'home-my-leaves'),
                ),
              );
              expect(other.top, apply.top);
              expect(other.width, closeTo(apply.width, 0.5));
              expect(other.left - apply.right, closeTo(10, 0.5));
              expect(apply.height, greaterThanOrEqualTo(44));
              expect(other.height, closeTo(apply.height, 0.5));
            });
          }
        }
      }
    }

    testWidgets('1200 px: a 2-column card grid, content centered and '
        'capped, 24 px gutters', (tester) async {
      await _pump(tester, size: const Size(1200, 3000));
      expect(find.byKey(const ValueKey('home-project-grid')), findsOneWidget);
      final a = tester.getRect(find.text('On Track'));
      final b = tester.getRect(find.text('Running Late'));
      expect(b.top, closeTo(a.top, 1)); // same row
      final box = tester.getRect(
        find.byKey(const ValueKey('home-leave-banner')),
      );
      // Full width of the centered 1120 px column, minus 24 px gutters.
      expect(box.width, closeTo(1120 - 48, 0.5));
      expect(box.left, closeTo((1200 - 1120) / 2 + 24, 0.5));
    });

    testWidgets('800 px: one column, centered at 720 px', (tester) async {
      await _pump(tester, size: const Size(800, 3000));
      expect(find.byKey(const ValueKey('home-project-grid')), findsNothing);
      final box = tester.getRect(
        find.byKey(const ValueKey('home-leave-banner')),
      );
      expect(box.width, closeTo(720 - 48, 0.5));
      expect(box.left, closeTo((800 - 720) / 2 + 24, 0.5));
    });

    test('breakpoints', () {
      expect(LayoutSize.of(320), LayoutSize.compact);
      expect(LayoutSize.of(360), LayoutSize.compact);
      expect(LayoutSize.of(411), LayoutSize.medium);
      expect(LayoutSize.of(800), LayoutSize.wide);
      expect(LayoutSize.of(1200), LayoutSize.expanded);
      expect(LayoutSize.medium.gutter, 16);
      expect(LayoutSize.wide.gutter, 24);
    });
  });

  group('Profile header at 320 px', () {
    for (final scale in [1.0, 1.5]) {
      testWidgets('name, email, pill and pencil fit (x$scale)', (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: ProfileHeader(
                  profile: AppUser(
                    uid: 'u1',
                    name: 'Alexandra Montgomery-Fitzgerald',
                    email: 'alexandra.montgomery-fitzgerald@example.com',
                    defaultRole: UserRole.leader,
                    skillTags: const [],
                    createdAt: DateTime(2026),
                  ),
                  saving: false,
                  onAvatarTap: () {},
                  onEditName: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final pencil = tester.getRect(find.byTooltip('Edit name'));
        expect(pencil.right, lessThanOrEqualTo(320));
      });
    }
  });

  group('StickerImage', () {
    testWidgets('falls back to a pastel circle when the asset is missing', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: StickerImage(
              'assets/does-not-exist.png',
              fallbackIcon: Icons.beach_access_outlined,
              color: Colors.amber,
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('sticker-fallback')), findsOneWidget);
      expect(find.byIcon(Icons.beach_access_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the shipped stickers are registered (no fallback)', (
      tester,
    ) async {
      for (final asset in [
        HomeStickers.leave,
        HomeStickers.newProject,
        HomeStickers.completedProjects,
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: StickerImage(
                asset,
                fallbackIcon: Icons.image_outlined,
                color: Colors.amber,
              ),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey('sticker-fallback')),
          findsNothing,
          reason: '$asset should load',
        );
      }
    });
  });
  group('elevation tokens (AppShadows)', () {
    const lightCard = [
      BoxShadow(
        color: Color(0x3327374D),
        blurRadius: 24,
        offset: Offset(0, 10),
      ),
      BoxShadow(color: Color(0x1F27374D), blurRadius: 6, offset: Offset(0, 2)),
    ];
    const darkCard = [
      BoxShadow(
        color: Color(0x8C000000),
        blurRadius: 24,
        offset: Offset(0, 10),
      ),
      BoxShadow(color: Color(0x59000000), blurRadius: 6, offset: Offset(0, 2)),
    ];
    const lightSoft = [
      BoxShadow(color: Color(0x2627374D), blurRadius: 12, offset: Offset(0, 4)),
      BoxShadow(color: Color(0x1427374D), blurRadius: 3, offset: Offset(0, 1)),
    ];
    const darkSoft = [
      BoxShadow(color: Color(0x73000000), blurRadius: 14, offset: Offset(0, 5)),
    ];

    test('token values', () {
      expect(AppShadows.light.card, lightCard);
      expect(AppShadows.dark.card, darkCard);
      expect(AppShadows.light.soft, lightSoft);
      expect(AppShadows.dark.soft, darkSoft);
      expect(AppShadows.light.cardOutline, const Color(0x1F27374D));
      // The light page: soft warm #F6F3EE (white cards stand out on it).
      expect(AppPalette.backgroundLight, const Color(0xFFF6F3EE));
      expect(
        AppTheme.lightTheme.scaffoldBackgroundColor,
        const Color(0xFFF6F3EE),
      );
      expect(AppTheme.lightTheme.colorScheme.surface, const Color(0xFFFFFFFF));
      // Dark is unchanged.
      expect(
        AppTheme.darkTheme.scaffoldBackgroundColor,
        isNot(const Color(0xFFF6F3EE)),
      );
      expect(AppShadows.dark.cardOutline, isNull);
      expect(AppTheme.lightTheme.appShadows, AppShadows.light);
      expect(AppTheme.darkTheme.appShadows, AppShadows.dark);
    });

    for (final dark in [false, true]) {
      final mode = dark ? 'dark' : 'light';
      testWidgets('$mode: project card, toggle and chips carry the tokens on '
          'their outermost box', (tester) async {
        await _pump(
          tester,
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        );
        final cards = find.byKey(const ValueKey('project-card-shadow'));
        expect(cards, findsWidgets);
        for (final e in cards.evaluate()) {
          final d = (e.widget as DecoratedBox).decoration as BoxDecoration;
          expect(d.boxShadow, dark ? darkCard : lightCard);
          expect(d.borderRadius, const BorderRadius.all(Radius.circular(20)));
        }
        final toggle =
            tester
                    .widget<Container>(
                      find
                          .descendant(
                            of: find.byKey(const ValueKey('home-scope-toggle')),
                            matching: find.byType(Container),
                          )
                          .first,
                    )
                    .decoration!
                as BoxDecoration;
        expect(toggle.boxShadow, dark ? darkSoft : lightSoft);
        BoxDecoration chipBox(String label) =>
            tester
                    .widget<DecoratedBox>(
                      find
                          .ancestor(
                            of: find.text(label),
                            matching: find.byType(DecoratedBox),
                          )
                          .last,
                    )
                    .decoration
                as BoxDecoration;
        // Unselected chips are lifted; the selected one keeps its fill.
        for (final label in ['Active (2)', 'Overdue (1)', 'Archived (1)']) {
          expect(
            chipBox(label).boxShadow,
            dark ? darkSoft : lightSoft,
            reason: label,
          );
        }
        expect(chipBox('All (3)').boxShadow, isNull);
        // The chip row leaves room for the shadows and doesn't clip them.
        final row = tester.widget<SingleChildScrollView>(
          find.byKey(const ValueKey('project-filter-chips')),
        );
        expect(row.padding, const EdgeInsets.symmetric(vertical: 12));
        expect(row.clipBehavior, Clip.none);
      });

      testWidgets('$mode: no overflow at 320 px, text x1.3 (Admin and '
          'Member)', (tester) async {
        for (final admin in [true, false]) {
          await _pump(
            tester,
            admin: admin,
            size: const Size(320, 3200),
            textScale: 1.3,
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          );
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  group('light toggle / chips and the green "N active" chip', () {
    double ratio(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      final (hi, lo) = la > lb ? (la, lb) : (lb, la);
      return (hi + 0.05) / (lo + 0.05);
    }

    testWidgets('light: white toggle track and unselected chips with the '
        '1 px card edge; unselected toggle text #5B6B7D', (tester) async {
      await _pump(tester);
      final toggle =
          tester
                  .widget<Container>(
                    find
                        .descendant(
                          of: find.byKey(const ValueKey('home-scope-toggle')),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expect(toggle.color, const Color(0xFFFFFFFF));
      expect(toggle.border, Border.all(color: const Color(0x1F27374D)));
      expect(
        tester.widget<Text>(find.text('My Projects')).style!.color,
        const Color(0xFF5B6B7D),
      );

      Material chip(String text) => tester.widget<Material>(
        find
            .ancestor(of: find.text(text), matching: find.byType(Material))
            .first,
      );
      for (final label in ['Active (2)', 'Archived (1)']) {
        final m = chip(label);
        expect(m.color, const Color(0xFFFFFFFF), reason: label);
        expect(
          (m.shape! as RoundedRectangleBorder).side,
          const BorderSide(color: Color(0x1F27374D)),
          reason: label,
        );
      }
      // The selected chip keeps its navy fill.
      expect(chip('All (3)').color, AppPalette.primaryLight);
    });

    for (final dark in [false, true]) {
      final mode = dark ? 'dark' : 'light';
      testWidgets('$mode: "N active" chip is green with a dot and border', (
        tester,
      ) async {
        await _pump(
          tester,
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        );
        final (bg, text, dot, border) = dark
            ? (
                const Color(0xFF12362B),
                const Color(0xFF4CD6A8),
                const Color(0xFF4CD6A8),
                const Color(0x594CD6A8),
              )
            : (
                const Color(0xFFD8F5EA),
                const Color(0xFF157A5A),
                const Color(0xFF2FA37F),
                const Color(0x592FA37F),
              );
        final pill = find.byKey(const ValueKey('projects-active-count'));
        final box =
            tester
                    .widget<Container>(
                      find
                          .descendant(
                            of: pill,
                            matching: find.byType(Container),
                          )
                          .first,
                    )
                    .decoration!
                as BoxDecoration;
        expect(box.color, bg);
        expect(box.border, Border.all(color: border));
        expect(box.borderRadius, BorderRadius.circular(999));
        final label = tester.widget<Text>(
          find.descendant(of: pill, matching: find.text('2 active')),
        );
        expect(label.style!.color, text);
        expect(label.style!.fontWeight, FontWeight.w700);
        final dotBox =
            tester
                    .widget<Container>(
                      find.descendant(
                        of: pill,
                        matching: find.byKey(const ValueKey('label-pill-dot')),
                      ),
                    )
                    .decoration!
                as BoxDecoration;
        expect(dotBox.color, dot);
        expect(dotBox.shape, BoxShape.circle);
        // Same pill height as before.
        expect(tester.getSize(pill).height, 24);
        expect(ratio(text, bg), greaterThanOrEqualTo(4.5));
        // "Admin View" keeps its neutral style (no dot, no border).
        final admin = find.byKey(const ValueKey('projects-admin-view'));
        expect(
          find.descendant(
            of: admin,
            matching: find.byKey(const ValueKey('label-pill-dot')),
          ),
          findsNothing,
        );
      });
    }

    test('light text contrast on the #F6F3EE page and white surfaces', () {
      const page = Color(0xFFF6F3EE);
      for (final (name, fg) in [
        ('primary text', AppPalette.textPrimaryLight),
        ('muted text', AppPalette.textSecondaryLight),
        ('error', AppPalette.errorLight),
        ('navy', AppPalette.primaryLight),
        ('accent link', AppPalette.accentLight),
      ]) {
        expect(ratio(fg, page), greaterThanOrEqualTo(4.5), reason: name);
        expect(
          ratio(fg, AppPalette.surfaceLight),
          greaterThanOrEqualTo(4.5),
          reason: '$name on white',
        );
      }
    });
  });
  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: Completed projects cards use '
        'the same card token', (tester) async {
      await _pump(
        tester,
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('home-view-record')),
      );
      await tester.tap(find.byKey(const ValueKey('home-view-record')));
      await tester.pumpAndSettle();
      final cards = find.byKey(const ValueKey('project-card-shadow'));
      expect(cards, findsWidgets);
      for (final e in cards.evaluate()) {
        expect(
          ((e.widget as DecoratedBox).decoration as BoxDecoration).boxShadow,
          dark ? AppShadows.dark.card : AppShadows.light.card,
        );
      }
    });
  }
}

/// The Completed box's "View" button sits on the title's row, right of the
/// text, never moved under it.
void _expectViewBeside(WidgetTester tester) {
  final box = find.byKey(const ValueKey('home-completed-box'));
  expect(
    find.descendant(
      of: box,
      matching: find.byKey(const ValueKey('home-box-action-below')),
    ),
    findsNothing,
  );
  final button = tester.getRect(find.byKey(const ValueKey('home-view-record')));
  final title = tester.getRect(
    find.descendant(of: box, matching: find.text('Completed projects')),
  );
  expect(button.left, greaterThan(title.right));
  expect(button.top, lessThan(title.bottom + 24));
}
