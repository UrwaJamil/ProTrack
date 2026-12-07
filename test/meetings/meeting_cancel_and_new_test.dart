import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_meeting_repository.dart';
import 'package:team_project_manager/features/common/notifications_screen.dart';
import 'package:team_project_manager/features/meetings/application/meeting_permissions.dart';
import 'package:team_project_manager/features/meetings/application/meetings_providers.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_payloads.dart';
import 'package:team_project_manager/features/meetings/data/meeting_repository.dart';
import 'package:team_project_manager/features/notifications/data/app_notification.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';

import '../support/project_fixtures.dart';

import 'meeting_test_harness.dart';

// "Now" is Tue 17 Nov 2026, 14:30 (meeting_test_harness.dart).

/// Upcoming (17:00 today), organized by admin, member1 invited.
final _upcoming = testMeeting(
  id: 'later',
  title: 'Design review',
  start: DateTime(2026, 11, 17, 17),
);

/// Saved as cancelled by an older app version, not started.
final _oldCancelled = testMeeting(
  id: 'oldcx',
  title: 'Old sync',
  start: DateTime(2026, 11, 19, 9),
  status: MeetingStatus.cancelled,
);

/// Old cancelled and already past: hidden, but can't be deleted any more.
final _oldCancelledPast = testMeeting(
  id: 'oldcxpast',
  title: 'Old retro',
  start: DateTime(2026, 11, 10, 9),
  status: MeetingStatus.cancelled,
);

/// Someone else's old cancelled meeting (admin is invited, not organizer).
final _theirsCancelled = testMeeting(
  id: 'theirs',
  title: 'Their sync',
  start: DateTime(2026, 11, 20, 9),
  organizer: 'admin2',
  invited: const ['admin'],
  status: MeetingStatus.cancelled,
);

Future<void> _openDial(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('meet-new')));
  await tester.pumpAndSettle();
}

void main() {
  group('cancel = delete (unit)', () {
    test('visibleMeetings / visibleMeeting hide old cancelled docs', () {
      final all = [_upcoming, _oldCancelled, _oldCancelledPast];
      expect(visibleMeetings(all).map((m) => m.id), ['later']);
      expect(visibleMeeting(_oldCancelled), isNull);
      expect(visibleMeeting(_upcoming), same(_upcoming));
      expect(visibleMeeting(null), isNull);
    });

    test('the calendar never sees cancelled meetings', () async {
      // Through the real providers: the repository still returns the old
      // cancelled doc; myMeetingsProvider drops it.
      final container = ProviderContainer(
        overrides: [
          currentUidProvider.overrideWithValue('admin'),
          meetingRepositoryProvider.overrideWithValue(
            PreviewMeetingRepository(
              projectOf: (_) => testProject(),
              currentUid: () => 'admin',
              meetings: [_upcoming, _oldCancelled],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(myMeetingsProvider, (_, _) {});
      container.listen(meetingsByDayProvider, (_, _) {});
      await container.read(myMeetingsProvider.future);
      final days = container.read(meetingsByDayProvider);
      expect(days.values.expand((m) => m).map((m) => m.id), ['later']);
    });

    test('the cancel batch: delete + one self-contained notice per '
        'participant, never the organizer', () {
      final m = testMeeting(
        id: 'mt9',
        title: 'Planning',
        start: DateTime(2026, 11, 18, 10),
        invited: const ['member1', 'member2'],
      );
      final w = meetingCancelWrites(
        m,
        organizerName: 'Ada Admin',
        detail: 'Wed, 18 Nov · 10:00 AM',
      );
      expect(w.meetingPath, 'meetings/mt9');
      expect(w.notices.keys, [
        'meeting_cancelled_mt9_member1',
        'meeting_cancelled_mt9_member2',
      ]);
      final n = w.notices['meeting_cancelled_mt9_member1']!;
      expect(n['userId'], 'member1');
      expect(n['senderId'], 'admin');
      expect(n['type'], meetingCancelledType);
      expect(n['meetingId'], 'mt9');
      expect(n['projectId'], m.projectId);
      expect(n['meetingTitle'], 'Planning');
      expect(
        (n['meetingStartAt'] as Timestamp).toDate(),
        DateTime(2026, 11, 18, 10),
      );
      expect(n['message'], 'Planning was cancelled');
      expect(n['read'], isFalse);
      expect(n.containsKey('createdAt'), isFalse);
      // The notice parses on its own, without the meeting.
      final parsed = AppNotification.tryParse('x', n)!;
      expect(parsed.meetingTitle, 'Planning');
      expect(parsed.meetingStartAt, DateTime(2026, 11, 18, 10));
    });

    test('only before the start can a meeting be cancelled', () {
      final now = meetingTestNow;
      expect(canCancelMeeting(_upcoming, now: now), isTrue);
      // Ongoing (started 14:00) and past.
      final ongoing = testMeeting(start: DateTime(2026, 11, 17, 14));
      final past = testMeeting(start: DateTime(2026, 11, 16, 9));
      expect(canCancelMeeting(ongoing, now: now), isFalse);
      expect(canCancelMeeting(past, now: now), isFalse);
      // The host already joined the in-app call early.
      final hostJoined = testMeeting(
        inApp: true,
        start: DateTime(2026, 11, 17, 14, 35),
        startedAt: DateTime(2026, 11, 17, 14, 26),
      );
      expect(canCancelMeeting(hostJoined, now: now), isFalse);
      expect(MeetingPermissions(ongoing, 'admin', now: now).canCancel, isFalse);
      expect(
        MeetingPermissions(_upcoming, 'member1', now: now).canCancel,
        isFalse,
      );
      expect(
        MeetingPermissions(_upcoming, 'admin', now: now).canCancel,
        isTrue,
      );
    });
  });

  group('cancel = delete (screens)', () {
    testWidgets('cancelling deletes: gone from the list, no "Cancelled" '
        'anywhere', (tester) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meet',
        meetings: [_upcoming],
      );
      expect(find.text('Design review'), findsOneWidget);
      await tester.tap(find.text('Design review'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Cancel meeting'));
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel meeting'));
      await tester.pumpAndSettle();

      expect(app.repo.meetings, isEmpty);
      expect(app.notices.docs.keys, ['meeting_cancelled_later_member1']);
      // Back on the Meet tab; the meeting is gone.
      expect(find.text('Meetings'), findsOneWidget);
      expect(find.text('Upcoming (0)'), findsOneWidget);
      expect(find.byType(Card), findsNothing);
      expect(find.text('Cancelled'), findsNothing);
      expect(find.textContaining('Cancelled'), findsNothing);
    });

    testWidgets('a started meeting has no Cancel action', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/mt1',
        // Started at 14:00, ongoing.
        meetings: [testMeeting(start: DateTime(2026, 11, 17, 14))],
      );
      expect(find.text('Cancel meeting'), findsNothing);
    });

    testWidgets('an in-app meeting the host already joined: no Cancel', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/mt1',
        meetings: [
          testMeeting(
            inApp: true,
            start: DateTime(2026, 11, 17, 14, 35),
            startedAt: DateTime(2026, 11, 17, 14, 26),
          ),
        ],
      );
      expect(find.text('Cancel meeting'), findsNothing);
      expect(find.text('Start meeting'), findsOneWidget);
    });

    testWidgets('old cancelled docs are hidden; my own upcoming ones are '
        'deleted when the Meet tab loads', (tester) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meet',
        meetings: [
          _upcoming,
          _oldCancelled,
          _oldCancelledPast,
          _theirsCancelled,
        ],
        projects: null,
      );
      expect(find.text('Old sync'), findsNothing);
      expect(find.text('Old retro'), findsNothing);
      expect(find.text('Their sync'), findsNothing);
      expect(find.text('Upcoming (1)'), findsOneWidget);
      expect(find.text('Past (0)'), findsOneWidget);
      expect(find.text('Cancelled'), findsNothing);
      // Silent clean-up: only my own, not-started one is deleted.
      expect(app.repo.meetings.keys, isNot(contains('oldcx')));
      expect(
        app.repo.meetings.keys,
        containsAll(['later', 'oldcxpast', 'theirs']),
      );
      // No notices for the clean-up.
      expect(app.notices.docs, isEmpty);
    });

    testWidgets('a deep link to a deleted meeting says it no longer exists', (
      tester,
    ) async {
      final app = await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meetings/gone123',
      );
      expect(find.text('This meeting no longer exists'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('meeting-gone-back')));
      await tester.pumpAndSettle();
      expect(app.router.state.matchedLocation, '/');
    });

    testWidgets('opening a cancelled notice shows a message, no crash', (
      tester,
    ) async {
      final writes = meetingCancelWrites(
        _upcoming,
        organizerName: 'Ada Admin',
        detail: 'Tue, 17 Nov · 5:00 PM',
      );
      final app = await pumpMeetings(
        tester,
        uid: 'member1',
        home: const NotificationsScreen(),
        seedNotices: {
          for (final e in writes.notices.entries)
            e.key: {...e.value, 'createdAt': meetingTestNow},
        },
      );
      await tester.tap(find.text('Design review was cancelled'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('"Design review" was cancelled'), findsOneWidget);
      // Still on the notification center (nothing to open), marked read.
      expect(app.router.state.matchedLocation, '/');
      expect(
        app.notices.docs['meeting_cancelled_later_member1']!['read'],
        isTrue,
      );
    });

    testWidgets('a scheduled notice for a deleted meeting opens "no longer '
        'exists"', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        home: const NotificationsScreen(),
        seedNotices: {
          meetingScheduledNotificationId('gone', 'member1'): {
            ...meetingNotification(
              type: meetingScheduledType,
              recipient: 'member1',
              organizerUid: 'admin',
              organizerName: 'Ada Admin',
              meetingTitle: 'Gone meeting',
              projectId: 'abcd1234',
              meetingId: 'gone',
              detail: 'Tue, 17 Nov · 5:00 PM',
            ),
            'createdAt': meetingTestNow,
          },
        },
      );
      await tester.tap(find.text('Ada Admin scheduled Gone meeting'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('This meeting no longer exists'), findsOneWidget);
    });
  });

  group('New speed-dial', () {
    testWidgets('opens and closes with the x, the scrim and back', (
      tester,
    ) async {
      await pumpMeetings(tester, uid: 'admin', location: '/leader/meet');
      expect(find.text('New'), findsOneWidget);
      expect(find.text('Start instant meeting'), findsNothing);

      await _openDial(tester);
      final instant = find.byKey(const ValueKey('meet-start-instant'));
      final schedule = find.byKey(const ValueKey('meet-schedule'));
      expect(instant, findsOneWidget);
      expect(schedule, findsOneWidget);
      // Top to bottom: Start instant meeting, Schedule meeting, then the x.
      final close = find.byKey(const ValueKey('speed-dial-close'));
      expect(
        tester.getCenter(instant).dy,
        lessThan(tester.getCenter(schedule).dy),
      );
      expect(
        tester.getCenter(schedule).dy,
        lessThan(tester.getCenter(close).dy),
      );
      expect(find.byTooltip('Close'), findsWidgets);
      expect(find.bySemanticsLabel('Start instant meeting'), findsOneWidget);
      expect(find.bySemanticsLabel('Schedule meeting'), findsOneWidget);

      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(instant, findsNothing);

      // The scrim.
      await _openDial(tester);
      await tester.tapAt(const Offset(20, 200));
      await tester.pumpAndSettle();
      expect(instant, findsNothing);

      // System back.
      await _openDial(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(instant, findsNothing);
      // Still on the Meet tab.
      expect(find.text('Meetings'), findsOneWidget);
    });

    testWidgets('Start instant meeting opens the instant flow', (tester) async {
      await pumpMeetings(tester, uid: 'admin', location: '/leader/meet');
      await _openDial(tester);
      await tester.tap(find.byKey(const ValueKey('meet-start-instant')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Start instant meeting'), findsOne);
      expect(find.text('Start now'), findsOneWidget);
    });

    testWidgets('Schedule meeting opens the form', (tester) async {
      await pumpMeetings(tester, uid: 'admin', location: '/leader/meet');
      await _openDial(tester);
      await tester.tap(find.byKey(const ValueKey('meet-schedule')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Schedule meeting'), findsOne);
      expect(find.byKey(const ValueKey('meet-schedule')), findsNothing);
    });

    testWidgets('Members have no New button', (tester) async {
      await pumpMeetings(tester, uid: 'member1', location: '/member/meet');
      expect(find.byKey(const ValueKey('meet-new')), findsNothing);
      expect(find.text('New'), findsNothing);
    });

    for (final dark in [false, true]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets(
          'no overflow at 320 px, text ×$scale, ${dark ? 'dark' : 'light'}',
          (tester) async {
            await pumpMeetings(
              tester,
              uid: 'admin',
              location: '/leader/meet',
              meetings: [_upcoming],
              size: const Size(320, 640),
              textScale: scale,
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            );
            expect(tester.takeException(), isNull);
            await _openDial(tester);
            expect(tester.takeException(), isNull);
            final instant = find.byKey(const ValueKey('meet-start-instant'));
            // Inside the screen.
            expect(tester.getRect(instant).left, greaterThanOrEqualTo(0));
            expect(tester.getRect(instant).right, lessThanOrEqualTo(320));
            await tester.tap(find.byKey(const ValueKey('speed-dial-close')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });
}
