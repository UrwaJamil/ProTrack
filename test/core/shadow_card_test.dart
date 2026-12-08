import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/core/widgets/shadow_card.dart';
import 'package:team_project_manager/features/chat/presentation/widgets/conversation_tile.dart';
import 'package:team_project_manager/features/meetings/presentation/widgets/meeting_card.dart';
import 'package:team_project_manager/features/notifications/data/app_notification.dart';
import 'package:team_project_manager/features/notifications/presentation/widgets/notification_tile.dart';
import 'package:team_project_manager/features/profile/presentation/widgets/settings_row.dart';

import 'package:team_project_manager/features/projects/presentation/widgets/project_summary_card.dart';
import 'package:team_project_manager/features/tasks/presentation/widgets/task_card.dart';

import '../meetings/meeting_test_harness.dart';
import '../support/project_fixtures.dart';
import '../support/task_fixtures.dart';

// ShadowCard (the lifted card used by meeting / task / summary / team /
// notification cards) and the flat rows that must stay flat.

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool dark = false,
  Size size = const Size(390, 800),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [child],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Every box shadow painted under [root].
List<BoxShadow> _shadowsUnder(WidgetTester tester, Finder root) => [
  for (final e in find
      .descendant(of: root, matching: find.byType(Container))
      .evaluate())
    ...switch ((e.widget as Container).decoration) {
      final BoxDecoration d => d.boxShadow ?? const <BoxShadow>[],
      final ShapeDecoration d => d.shadows ?? const <BoxShadow>[],
      _ => const <BoxShadow>[],
    },
  for (final e in find
      .descendant(of: root, matching: find.byType(DecoratedBox))
      .evaluate())
    ...switch ((e.widget as DecoratedBox).decoration) {
      final BoxDecoration d => d.boxShadow ?? const <BoxShadow>[],
      final ShapeDecoration d => d.shadows ?? const <BoxShadow>[],
      _ => const <BoxShadow>[],
    },
];

Container _outer(WidgetTester tester) => tester.widget<Container>(
  find
      .descendant(
        of: find.byType(ShadowCard),
        matching: find.byType(Container),
      )
      .first,
);

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    testWidgets('$mode: ShadowCard paints the card token on its outer box, '
        'with the edge on top', (tester) async {
      await _pump(
        tester,
        const ShadowCard(child: SizedBox(height: 80, child: Text('Hi'))),
        dark: dark,
      );
      final outer = _outer(tester);
      final d = outer.decoration! as ShapeDecoration;
      expect(d.shadows, dark ? AppShadows.dark.card : AppShadows.light.card);
      expect(d.shadows, isNotEmpty);
      final edge =
          ((outer.foregroundDecoration! as ShapeDecoration).shape
                  as RoundedRectangleBorder)
              .side;
      if (dark) {
        // Dark keeps the theme's hairline.
        expect(edge.color, AppTheme.darkTheme.colorScheme.outline);
      } else {
        expect(edge, const BorderSide(color: Color(0x1F27374D)));
      }
      // Nothing above the shadow clips: the clip is the inner Material's.
      expect(
        find.ancestor(
          of: find.byType(ShadowCard),
          matching: find.byType(ClipRRect),
        ),
        findsNothing,
      );
    });

    testWidgets('$mode: meeting cards and notification tiles are lifted', (
      tester,
    ) async {
      await _pump(
        tester,
        Column(
          children: [
            MeetingCard(
              meeting: testMeeting(),
              uid: 'member1',
              now: meetingTestNow,
              projectName: 'Mobile App Redesign',
              onOpen: () {},
            ),
            NotificationTile(
              notification: AppNotification.tryParse('n1', {
                'userId': 'member1',
                'type': 'comment_added',
                'message': 'Ada commented',
                'createdAt': meetingTestNow,
              })!,
              now: meetingTestNow,
              onTap: () {},
            ),
          ],
        ),
        dark: dark,
      );
      expect(find.byType(ShadowCard), findsNWidgets(2));
      final card = dark ? AppShadows.dark.card : AppShadows.light.card;
      for (final e in find.byType(ShadowCard).evaluate()) {
        expect(
          _shadowsUnder(tester, find.byWidget(e.widget)),
          containsAll(card),
        );
      }
    });

    testWidgets('$mode: chat list rows and Settings rows stay flat', (
      tester,
    ) async {
      await _pump(
        tester,
        Column(
          key: const ValueKey('flat'),
          children: [
            ConversationTile(
              leading: const CircleAvatar(),
              name: 'Mo Member',
              preview: 'See you at 3',
              time: '2:30 PM',
              unread: 2,
              onTap: () {},
            ),
            const SettingsRow(icon: Icons.palette_outlined, title: 'Appearance'),
          ],
        ),
        dark: dark,
      );
      final flat = find.byKey(const ValueKey('flat'));
      expect(_shadowsUnder(tester, flat), isEmpty);
      expect(
        find.descendant(of: flat, matching: find.byType(ShadowCard)),
        findsNothing,
      );
      expect(
        find.descendant(of: flat, matching: find.byType(Card)),
        findsNothing,
      );
    });

    testWidgets('$mode: no overflow at 320 px, text x1.3', (tester) async {
      await _pump(
        tester,
        Column(
          children: [
            MeetingCard(
              meeting: testMeeting(
                title: 'A long weekly planning meeting title',
              ),
              uid: 'member1',
              now: meetingTestNow,
              projectName: 'Mobile App Redesign',
              onOpen: () {},
            ),
            TaskCard(
              task: testTask(),
              overdue: true,
              assignees: const [],
              onOpen: () {},
              projectName: 'Mobile App Redesign',
            ),
          ],
        ),
        dark: dark,
        size: const Size(320, 800),
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
    });
  }
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('$mode: task cards (My Tasks / project detail) and the '
        'project summary card use the same card token', (tester) async {
      await _pump(
        tester,
        Column(
          children: [
            TaskCard(
              task: testTask(),
              overdue: false,
              assignees: const [],
              onOpen: () {},
              projectName: 'Mobile App Redesign',
            ),
            ProjectSummaryCard(
              project: testProject(),
              progress: 40,
              today: DateTime(2026, 10, 15),
            ),
          ],
        ),
        dark: dark,
      );
      expect(find.byType(ShadowCard), findsNWidgets(2));
      for (final e in find.byType(ShadowCard).evaluate()) {
        final outer = tester.widget<Container>(
          find
              .descendant(
                of: find.byWidget(e.widget),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          (outer.decoration! as ShapeDecoration).shadows,
          dark ? AppShadows.dark.card : AppShadows.light.card,
        );
      }
    });
  }
}
