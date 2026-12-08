import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/core/widgets/shadow_card.dart';
import 'package:team_project_manager/core/widgets/sticker_image.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_leave_repository.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/features/home/presentation/home_paths.dart';
import 'package:team_project_manager/features/leave/data/leave_repository.dart';
import 'package:team_project_manager/features/leave/data/leave_request.dart';
import 'package:team_project_manager/features/leave/data/leave_type.dart';
import 'package:team_project_manager/features/leave/presentation/leave_management_body.dart';
import 'package:team_project_manager/features/leave/presentation/leave_overview_body.dart';
import 'package:team_project_manager/features/leave/presentation/widgets/leave_badges.dart';
import 'package:team_project_manager/features/meetings/data/meeting_repository.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/projects/data/project_repository.dart';
import 'package:team_project_manager/features/tasks/data/task_repository.dart';

import '../support/fake_meetings.dart';
import '../support/fake_projects.dart';
import '../support/fake_tasks.dart';
import '../support/people.dart';
import '../support/project_fixtures.dart';

/// Monday, Nov 9 2026.
final _today = DateTime(2026, 11, 9, 10);

LeaveRequest _request({
  String id = 'l1',
  String userId = 'member1',
  LeaveStatus status = LeaveStatus.pending,
  num workingDays = 2,
  bool halfDay = false,
  String reason = 'Family event',
  DateTime? from,
  DateTime? to,
}) => LeaveRequest(
  id: id,
  userId: userId,
  type: LeaveType.casual,
  fromDate: from ?? DateTime(2026, 11, 12),
  toDate: to ?? DateTime(2026, 11, 13),
  halfDay: halfDay,
  reason: reason,
  workingDays: workingDays,
  status: status,
  approverIds: const ['admin'],
  createdAt: DateTime(2026, 11, 2),
  decidedBy: status == LeaveStatus.pending ? null : 'admin',
  decidedVia: status == LeaveStatus.pending ? null : 'abcd1234',
  decidedAt: status == LeaveStatus.pending ? null : DateTime(2026, 11, 3),
);

/// One of each status (+ a half day) for member1.
final _mixed = [
  _request(
    id: 'p',
    workingDays: 0.5,
    halfDay: true,
    to: DateTime(2026, 11, 12),
  ),
  _request(
    id: 'a',
    status: LeaveStatus.approved,
    from: DateTime(2026, 10, 22),
    to: DateTime(2026, 10, 23),
  ),
  _request(
    id: 'r',
    status: LeaveStatus.rejected,
    reason:
        'A very long reason that keeps going and going so it never fits '
        'on one line of a phone screen at all',
    from: DateTime(2026, 10, 1),
    to: DateTime(2026, 10, 2),
  ),
];

Future<void> _pump(
  WidgetTester tester, {
  Widget body = const LeaveOverviewBody(),
  String uid = 'member1',
  List<LeaveRequest> requests = const [],
  bool dark = false,
  Size size = const Size(800, 1600),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        projectRepositoryProvider.overrideWithValue(
          FakeProjectRepository([
            testProject(
              members: {
                'admin': UserRole.leader,
                'member1': UserRole.member,
                'member2': UserRole.member,
              },
            ),
          ]),
        ),
        taskRepositoryProvider.overrideWithValue(FakeTaskRepository([])),
        userRepositoryProvider.overrideWithValue(testUsers()),
        leaveRepositoryProvider.overrideWithValue(
          PreviewLeaveRepository(requests: requests),
        ),
        meetingRepositoryProvider.overrideWithValue(fakeMeetings()),
        currentUidProvider.overrideWithValue(uid),
        todayProvider.overrideWithValue(_today),
      ],
      child: MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: Scaffold(body: body),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _cards = {
  'leave-stat-used': 'Used',
  'leave-stat-remaining': 'Remaining',
  'leave-stat-pending': 'Pending',
};

BoxDecoration _cardBox(WidgetTester tester, String key) =>
    tester
            .widget<Container>(
              find.descendant(
                of: find.byKey(ValueKey(key)),
                matching: find.byType(Container),
              ),
            )
            .decoration!
        as BoxDecoration;

void main() {
  group('My leaves stat cards', () {
    testWidgets('all three are built the same way: one outer box, no top '
        'accent line', (tester) async {
      await _pump(tester, requests: _mixed);
      final structures = <List<Type>>[];
      for (final key in _cards.keys) {
        final card = find.byKey(ValueKey(key));
        // Exactly one Container (the outer box): no stripe / indicator.
        expect(
          find.descendant(of: card, matching: find.byType(Container)),
          findsOneWidget,
          reason: key,
        );
        final d = _cardBox(tester, key);
        expect(d.border, isA<Border>(), reason: key);
        final b = d.border! as Border;
        expect(b.isUniform, isTrue, reason: key);
        expect(b.top.width, 1.2, reason: key);
        expect(d.borderRadius, BorderRadius.circular(20), reason: key);
        structures.add([
          for (final e
              in find
                  .descendant(
                    of: card,
                    matching: find.byWidgetPredicate((_) => true),
                  )
                  .evaluate())
            e.widget.runtimeType,
        ]);
      }
      expect(structures[1], structures[0]);
      expect(structures[2], structures[0]);
      // Equal widths and heights, 12 px gaps.
      final rects = [
        for (final k in _cards.keys) tester.getRect(find.byKey(ValueKey(k))),
      ];
      expect(rects[1].width, closeTo(rects[0].width, 0.01));
      expect(rects[2].width, closeTo(rects[0].width, 0.01));
      expect(rects[1].height, rects[0].height);
      expect(rects[2].height, rects[0].height);
      expect(rects[1].left - rects[0].right, closeTo(12, 0.01));
      expect(rects[2].left - rects[1].right, closeTo(12, 0.01));
    });

    for (final dark in [false, true]) {
      final mode = dark ? 'dark' : 'light';
      testWidgets('$mode: Used green, Remaining blue, Pending yellow, with '
          'the card shadow', (tester) async {
        await _pump(tester, requests: _mixed, dark: dark);
        final c = dark ? LeaveColors.dark : LeaveColors.light;
        final expected = {
          'leave-stat-used': dark
              ? (0xFF11271F, 0x994CD6A8, 0xFF4CD6A8, 0xFF9FD9C2)
              : (0xFFD8F5EA, 0xFF2FA37F, 0xFF157A5A, 0xFF157A5A),
          'leave-stat-remaining': dark
              ? (0xFF12243A, 0x995BB8F0, 0xFF5BB8F0, 0xFF9CC3E6)
              : (0xFFDCEFFC, 0xFF3B8FC4, 0xFF1F5F8F, 0xFF1F5F8F),
          'leave-stat-pending': dark
              ? (0xFF2B2112, 0x99FFC93C, 0xFFFFC93C, 0xFFD9C79A)
              : (0xFFFFF3C4, 0xFFD9A81E, 0xFF8A6A00, 0xFF8A6A00),
        };
        for (final MapEntry(key: key, value: (bg, border, value, label))
            in expected.entries) {
          final d = _cardBox(tester, key);
          expect(d.color, Color(bg), reason: key);
          expect((d.border! as Border).top.color, Color(border), reason: key);
          expect(
            d.boxShadow,
            dark ? AppShadows.dark.card : AppShadows.light.card,
            reason: key,
          );
          final card = find.byKey(ValueKey(key));
          final labelText = tester.widget<Text>(
            find.descendant(of: card, matching: find.text(_cards[key]!)),
          );
          expect(labelText.style!.color, Color(label), reason: key);
          final texts = tester
              .widgetList<Text>(
                find.descendant(of: card, matching: find.byType(Text)),
              )
              .toList();
          // [label, number, caption]: the number in the value color, bold.
          expect(texts[1].style!.color, Color(value), reason: key);
          expect(texts[1].style!.fontWeight, FontWeight.w800, reason: key);
          final icon = tester.widget<Icon>(
            find.descendant(of: card, matching: find.byType(Icon)),
          );
          expect(icon.color, Color(value), reason: key);
        }
        expect(c.used.background, Color(expected['leave-stat-used']!.$1));
      });
    }

    testWidgets('numbers, labels and half days (0.5); "of N days" under '
        'Remaining', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, requests: _mixed);
      // Used 2 (approved) · Remaining (10-2)+8+3 = 19 · Pending 0.5.
      expect(find.bySemanticsLabel('Used: 2 days'), findsOneWidget);
      expect(find.bySemanticsLabel('Remaining: 19 days'), findsOneWidget);
      expect(find.bySemanticsLabel('Pending: 0.5 days'), findsOneWidget);
      for (final MapEntry(key: key, value: label) in _cards.entries) {
        expect(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }
      final pending = find.byKey(const ValueKey('leave-stat-pending'));
      expect(
        find.descendant(of: pending, matching: find.text('0.5')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('leave-stat-remaining')),
          matching: find.text('of 21 days'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  group('My leaves screen', () {
    testWidgets('request cards: shadow card, type icon, colored status '
        'pills, one-line reason; "N total" pill', (tester) async {
      await _pump(tester, requests: _mixed);
      expect(find.text('3 total'), findsOneWidget);
      expect(find.byType(ShadowCard), findsNWidgets(3));
      final c = AppColors.light;
      Color pillColor(String label) => tester
          .widget<Text>(
            find.descendant(
              of: find.byType(LeaveStatusPill),
              matching: find.text(label),
            ),
          )
          .style!
          .color!;
      expect(pillColor('Approved'), c.statusCompletedText);
      expect(pillColor('Pending'), c.statusBlockedText);
      expect(pillColor('Rejected'), AppTheme.lightTheme.colorScheme.error);
      expect(find.byIcon(Icons.wb_sunny_outlined), findsNWidgets(3));
      final reasons = tester.widgetList<Text>(
        find.byKey(const ValueKey('leave-request-reason')),
      );
      expect(reasons, hasLength(3));
      for (final r in reasons) {
        expect(r.maxLines, 1);
        expect(r.overflow, TextOverflow.ellipsis);
      }
    });

    testWidgets('Request Leave: full width, primary, 14 px radius', (
      tester,
    ) async {
      await _pump(tester);
      final button = find.byKey(const ValueKey('leave-request-button'));
      final list = tester.getRect(find.byType(ListView));
      // 720 max content width, 16 px gutters.
      expect(tester.getSize(button).width, list.width - 32);
      final style = tester.widget<ButtonStyleButton>(button).style!;
      expect(
        style.shape!.resolve({}),
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      );
      expect(find.text('Request Leave'), findsOneWidget);
    });

    testWidgets('wide screens: content centered at 720 px', (tester) async {
      await _pump(tester, size: const Size(1200, 1600));
      final list = tester.getRect(find.byType(ListView));
      expect(list.width, 720);
      expect(list.center.dx, 600);
    });

    testWidgets('empty state: the leave sticker with title and subtitle', (
      tester,
    ) async {
      await _pump(tester);
      final sticker = tester.widget<StickerImage>(find.byType(StickerImage));
      expect(sticker.asset, HomeStickers.leave);
      expect(find.text('No leave requests yet'), findsOneWidget);
      expect(
        find.text('Requests you send show up here with their status.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.beach_access_outlined), findsNothing);
    });

    testWidgets('empty state sticker falls back when the asset is missing', (
      tester,
    ) async {
      await _pump(tester);
      final s = tester.widget<StickerImage>(find.byType(StickerImage));
      await tester.pumpWidget(
        MaterialApp(
          home: StickerImage(
            'assets/missing-leave.png',
            fallbackIcon: s.fallbackIcon,
            color: s.color,
            size: s.size,
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('sticker-fallback')), findsOneWidget);
      expect(find.byIcon(Icons.beach_access_outlined), findsOneWidget);
    });

    for (final dark in [false, true]) {
      final mode = dark ? 'dark' : 'light';
      testWidgets('$mode: no overflow at 320 px, text x1.3', (tester) async {
        for (final requests in [_mixed, const <LeaveRequest>[]]) {
          await _pump(
            tester,
            requests: requests,
            dark: dark,
            size: const Size(320, 2400),
            textScale: 1.3,
          );
          expect(tester.takeException(), isNull);
        }
        // Equal cards even at 320 px.
        final h = [
          for (final k in _cards.keys)
            tester.getSize(find.byKey(ValueKey(k))).height,
        ];
        expect(h.toSet(), hasLength(1));
      });
    }
  });

  group('Leave management (Admin)', () {
    for (final dark in [false, true]) {
      final mode = dark ? 'dark' : 'light';
      testWidgets('$mode: shadow cards, amber pending count, no overflow at '
          '320 px x1.3', (tester) async {
        await _pump(
          tester,
          body: const LeaveManagementBody(),
          uid: 'admin',
          requests: [
            _request(),
            _request(id: 'l2', userId: 'member2'),
          ],
          dark: dark,
          size: const Size(320, 2400),
          textScale: 1.3,
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(ShadowCard), findsNWidgets(2));
        final colors = dark ? AppColors.dark : AppColors.light;
        final chip =
            tester
                    .widget<Container>(
                      find.byKey(const ValueKey('leave-pending-count')),
                    )
                    .decoration!
                as BoxDecoration;
        expect(chip.color, colors.statusBlockedBackground);
      });
    }
  });
}
