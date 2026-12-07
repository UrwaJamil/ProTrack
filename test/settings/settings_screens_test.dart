import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/app/theme_mode_controller.dart';
import 'package:team_project_manager/core/widgets/on_leave_badge.dart';
import 'package:team_project_manager/core/widgets/role_pill.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_chat_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_leave_repository.dart';
import 'package:team_project_manager/features/auth/application/session_role_provider.dart';
import 'package:team_project_manager/features/chat/data/user_directory_repository.dart';
import 'package:team_project_manager/features/leave/data/leave_repository.dart';
import 'package:team_project_manager/features/leave/data/leave_request.dart';
import 'package:team_project_manager/features/leave/data/leave_type.dart';
import 'package:team_project_manager/features/profile/presentation/settings_paths.dart';
import 'package:team_project_manager/features/profile/presentation/settings_routes.dart';
import 'package:team_project_manager/features/profile/presentation/widgets/settings_list.dart';
import 'package:team_project_manager/features/profile/presentation/widgets/settings_row.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';

import '../support/fake_auth.dart';
import '../support/fake_chat.dart';

final _today = DateTime(2026, 11, 9, 10); // Monday

LeaveRequest _leave(
  String id,
  String userId,
  DateTime from,
  DateTime to, {
  LeaveStatus status = LeaveStatus.approved,
}) => LeaveRequest(
  id: id,
  userId: userId,
  type: LeaveType.casual,
  fromDate: from,
  toDate: to,
  halfDay: false,
  reason: 'Family',
  workingDays: 1,
  status: status,
  approverIds: const ['admin'],
  createdAt: DateTime(2026, 10, 1),
  decidedBy: status == LeaveStatus.pending ? null : 'admin',
);

/// Mia (member2) is on leave today (Mon 9 – Tue 10 Nov); Mo (member1)
/// has approved leave Mon 2 – Wed 4 Nov, a pending day and a rejected
/// one; Mia also has a December request.
final _requests = [
  _leave('mia-now', 'member2', DateTime(2026, 11, 9), DateTime(2026, 11, 10)),
  _leave('mo-early', 'member1', DateTime(2026, 11, 2), DateTime(2026, 11, 4)),
  _leave(
    'mo-pending',
    'member1',
    DateTime(2026, 11, 16),
    DateTime(2026, 11, 16),
    status: LeaveStatus.pending,
  ),
  _leave(
    'mo-rejected',
    'member1',
    DateTime(2026, 11, 18),
    DateTime(2026, 11, 18),
    status: LeaveStatus.rejected,
  ),
  _leave('mia-dec', 'member2', DateTime(2026, 12, 7), DateTime(2026, 12, 8)),
];

typedef _Fakes = ({FakeAuthRepository auth});

Future<_Fakes> _pump(
  WidgetTester tester, {
  String uid = 'admin',
  bool admin = true,
  String location = '/',
  ThemeData? theme,
  void Function(FakeAuthRepository auth)? setupAuth,
  double height = 1000,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = Size(390, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final auth = FakeAuthRepository();
  final users = FakeUserRepository();
  for (final u in directoryPeople()) {
    users.docs[u.uid] = u.toMap();
  }
  setupAuth?.call(auth);
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: SingleChildScrollView(child: SettingsList(isAdmin: admin)),
        ),
      ),
      GoRoute(
        path: '/leader/team/:uid',
        builder: (_, s) =>
            Scaffold(body: Text('Member profile ${s.pathParameters['uid']}')),
      ),
      GoRoute(
        path: '/leader/analytics',
        builder: (_, _) => const Scaffold(body: Text('Analytics screen')),
      ),
      ...settingsRoutes(),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...fakeAuthOverrides(auth: auth, users: users),
        currentUidProvider.overrideWithValue(uid),
        isAdminSessionProvider.overrideWithValue(admin),
        todayProvider.overrideWithValue(_today),
        leaveRepositoryProvider.overrideWithValue(
          PreviewLeaveRepository(requests: _requests),
        ),
        userDirectoryRepositoryProvider.overrideWithValue(
          PreviewUserDirectory(directoryPeople()),
        ),
      ],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  auth.restoreSession(uid);
  await tester.pumpAndSettle();
  return (auth: auth);
}

List<String> _rowTitles(WidgetTester tester) => [
  for (final r in tester.widgetList<SettingsRow>(find.byType(SettingsRow)))
    r.title,
];

ThemeData _plain(Brightness b) {
  final base = b == Brightness.light ? ThemeData.light() : ThemeData.dark();
  final app = b == Brightness.light ? AppTheme.lightTheme : AppTheme.darkTheme;
  return base.copyWith(extensions: app.extensions.values);
}

void main() {
  group('settings list', () {
    testWidgets('Admin: every section and row, Sign out last', (tester) async {
      await _pump(tester);
      expect(_rowTitles(tester), [
        'Appearance',
        'Team members',
        'Meeting records',
        'Analytics & reports',
        'Monthly leave',
        'Change password',
        'Sign out',
      ]);
      for (final h in [
        'How you use ProTrack',
        'Your team',
        'Insights',
        'Login and security',
      ]) {
        expect(find.text(h), findsOneWidget);
      }
    });

    testWidgets(
      'Member: Appearance, Monthly leave, Change password, Sign out',
      (tester) async {
        await _pump(tester, uid: 'member1', admin: false);
        expect(_rowTitles(tester), [
          'Appearance',
          'Monthly leave',
          'Change password',
          'Sign out',
        ]);
        expect(find.text('Your team'), findsNothing);
        expect(find.text('Team members'), findsNothing);
        expect(find.text('Meeting records'), findsNothing);
        expect(find.text('Analytics & reports'), findsNothing);
      },
    );

    testWidgets('flat rows: no Card; dividers only between sections', (
      tester,
    ) async {
      await _pump(tester);
      expect(find.byType(Card), findsNothing);
      // 4 sections → 3 between them + 1 above Sign out.
      expect(find.byType(SettingsSectionDivider), findsNWidgets(4));
      final row = tester.getSize(find.byType(SettingsRow).first);
      expect(row.height, greaterThanOrEqualTo(56));
      expect(row.width, 390);
      expect(find.byIcon(Icons.chevron_right), findsNWidgets(6));
    });

    for (final b in Brightness.values) {
      testWidgets('divider color comes from the theme (${b.name})', (
        tester,
      ) async {
        final theme = _plain(b);
        await _pump(tester, theme: theme);
        final divider = tester.widget<Divider>(
          find.descendant(
            of: find.byType(SettingsSectionDivider).first,
            matching: find.byType(Divider),
          ),
        );
        expect(
          divider.color,
          theme.colorScheme.onSurface.withValues(alpha: 0.12),
        );
        final lum = divider.color!.withValues(alpha: 1).computeLuminance();
        expect(lum, b == Brightness.light ? lessThan(0.5) : greaterThan(0.5));
      });
    }

    testWidgets('Sign out: red, at the bottom, asks first', (tester) async {
      await _pump(tester);
      final signOut = find.byKey(const ValueKey('settings-sign-out'));
      final last = tester.getTopLeft(signOut).dy;
      expect(
        last,
        greaterThan(tester.getTopLeft(find.text('Change password')).dy),
      );
      final text = tester.widget<Text>(
        find.descendant(of: signOut, matching: find.text('Sign out')),
      );
      expect(text.style!.color, AppTheme.lightTheme.colorScheme.error);
      await tester.tap(signOut);
      await tester.pumpAndSettle();
      expect(find.text('Sign out?'), findsOneWidget);
    });

    testWidgets('Google-only account: Change password disabled, with why', (
      tester,
    ) async {
      await _pump(tester, setupAuth: (a) => a.googleUids.add('admin'));
      final row = tester.widget<SettingsRow>(
        find.widgetWithText(SettingsRow, 'Change password'),
      );
      expect(row.onTap, isNull);
      expect(
        find.text("You sign in with Google, so there's no password to change"),
        findsOneWidget,
      );
    });
  });

  testWidgets('Appearance: choosing Dark saves the theme mode', (tester) async {
    await _pump(tester);
    expect(find.text('System'), findsOneWidget); // the row's subtitle
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('appearance-dark')));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).last),
    );
    expect(container.read(themeModeProvider), ThemeMode.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');
  });

  group('Team members (all users)', () {
    testWidgets('everyone but me, stored-role pills, On leave, search, open', (
      tester,
    ) async {
      await _pump(tester, location: allMembersPath);
      expect(find.text('Ada Admin'), findsNothing); // me
      for (final name in ['Abe Admin', 'Mo Member', 'Mia Member']) {
        expect(find.text(name), findsOneWidget);
      }
      String pillOf(String uid) => tester
          .widget<RolePill>(
            find.descendant(
              of: find.byKey(ValueKey('member-$uid')),
              matching: find.byType(RolePill),
            ),
          )
          .role
          .label;
      expect(pillOf('admin2'), 'Admin');
      expect(pillOf('member1'), 'Member');
      // Mia is on approved leave today; Mo isn't.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('member-member2')),
          matching: find.byType(OnLeaveBadge),
        ),
        findsOneWidget,
      );
      expect(find.byType(OnLeaveBadge), findsOneWidget);
      // Sorted by name.
      expect(
        tester.getTopLeft(find.text('Abe Admin')).dy,
        lessThan(tester.getTopLeft(find.text('Mia Member')).dy),
      );

      await tester.enterText(find.byType(TextField), 'mo');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Mo Member'), findsOneWidget);
      expect(find.text('Mia Member'), findsNothing);

      await tester.tap(find.text('Mo Member'));
      await tester.pumpAndSettle();
      expect(find.text('Member profile member1'), findsOneWidget);
    });
  });

  group('Monthly leave', () {
    testWidgets('Admin: the month summary, per person, switch months', (
      tester,
    ) async {
      await _pump(tester, location: monthlyLeavePath);
      expect(find.text('November 2026'), findsOneWidget);
      String tile(String key) => tester
          .widget<Text>(
            find
                .descendant(
                  of: find.byKey(ValueKey(key)),
                  matching: find.byType(Text),
                )
                .first,
          )
          .data!;
      expect(tile('leave-total'), '4');
      expect(tile('leave-approved'), '2');
      expect(tile('leave-pending'), '1');
      expect(tile('leave-rejected'), '1');
      // Mo 3 working days (2–4 Nov) + Mia 2 (9–10 Nov).
      expect(tile('leave-days'), '5');
      expect(find.text('Mo Member'), findsOneWidget);
      expect(find.text('Mia Member'), findsOneWidget);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('leave-person-days-member1')),
            )
            .data,
        '3 d',
      );

      await tester.tap(find.text('Mo Member'));
      await tester.pumpAndSettle();
      expect(find.text('Mo Member · November 2026'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('leave-entry-mo-early')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('leave-entry-mo-pending')),
        findsOneWidget,
      );
      expect(find.textContaining('3 working days this month'), findsOneWidget);
      await tester.tapAt(const Offset(195, 40));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(find.text('December 2026'), findsOneWidget);
      expect(tile('leave-total'), '1');
      expect(tile('leave-days'), '2');
      expect(find.text('Mo Member'), findsNothing);

      await tester.tap(find.byTooltip('Previous month'));
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      expect(find.text('October 2026'), findsOneWidget);
      expect(find.text('No leave this month'), findsOneWidget);
    });

    testWidgets('Member: only my own leave', (tester) async {
      await _pump(
        tester,
        uid: 'member1',
        admin: false,
        location: monthlyLeavePath,
      );
      String tile(String key) => tester
          .widget<Text>(
            find
                .descendant(
                  of: find.byKey(ValueKey(key)),
                  matching: find.byType(Text),
                )
                .first,
          )
          .data!;
      // Mo's three November requests only (not Mia's).
      expect(tile('leave-total'), '3');
      expect(tile('leave-days'), '3');
      expect(find.text('Your leave this month'), findsOneWidget);
      expect(find.byKey(const ValueKey('leave-entry-mia-now')), findsNothing);
      expect(
        find.byKey(const ValueKey('leave-entry-mo-early')),
        findsOneWidget,
      );
      expect(find.text('Mia Member'), findsNothing);
    });
  });

  group('Change password', () {
    Future<_Fakes> open(WidgetTester tester) async {
      // Tall enough for the whole form (fields + strength checklist).
      final fakes = await _pump(tester, height: 1600);
      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();
      return fakes;
    }

    Future<void> fill(
      WidgetTester tester, {
      String current = 'Secret123!',
      String next = 'Brand-new9',
      String? confirm,
    }) async {
      await tester.enterText(
        find.byKey(const ValueKey('current-password')),
        current,
      );
      await tester.enterText(find.byKey(const ValueKey('new-password')), next);
      await tester.enterText(
        find.byKey(const ValueKey('confirm-password')),
        confirm ?? next,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Change password'));
      await tester.pumpAndSettle();
    }

    testWidgets('validation: required, the register rules, match, different', (
      tester,
    ) async {
      final fakes = await open(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Change password'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your current password'), findsOneWidget);
      expect(find.text('Enter a new password'), findsOneWidget);

      await fill(tester, next: 'weakpass');
      expect(
        find.text('The new password must meet every rule below'),
        findsOneWidget,
      );
      await fill(tester, confirm: 'Brand-new8');
      expect(find.text("The passwords don't match"), findsOneWidget);
      await fill(tester, next: 'Secret123!');
      expect(
        find.text('Choose a password different from the current one'),
        findsOneWidget,
      );
      expect(fakes.auth.calls, isNot(contains('changePassword')));
    });

    testWidgets('a wrong current password shows under that field', (
      tester,
    ) async {
      final fakes = await open(tester);
      await fill(tester, current: 'Nope123!');
      expect(find.text('Your current password is incorrect.'), findsOneWidget);
      expect(fakes.auth.currentPassword, 'Secret123!');
    });

    testWidgets('network / recent-login errors show for the form', (
      tester,
    ) async {
      final fakes = await open(tester);
      fakes.auth.changePasswordErrorCode = 'network-request-failed';
      await fill(tester);
      expect(find.text('No connection. Try again.'), findsOneWidget);
      fakes.auth.changePasswordErrorCode = 'requires-recent-login';
      await fill(tester);
      expect(
        find.text('For security, sign in again and retry.'),
        findsOneWidget,
      );
    });

    testWidgets('success: SnackBar, back to settings, still signed in', (
      tester,
    ) async {
      final fakes = await open(tester);
      await fill(tester);
      expect(fakes.auth.calls, contains('changePassword'));
      expect(fakes.auth.currentPassword, 'Brand-new9');
      expect(find.text('Password changed'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget); // back on settings
      expect(fakes.auth.currentUser, isNotNull);
    });
  });
}
