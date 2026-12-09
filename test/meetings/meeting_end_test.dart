import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/dev_preview/fakes/fake_meeting_room_controller.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_meeting_repository.dart';
import 'package:team_project_manager/features/common/notifications_screen.dart';
import 'package:team_project_manager/features/meetings/application/live_meetings.dart';
import 'package:team_project_manager/features/meetings/application/meeting_join.dart';
import 'package:team_project_manager/features/meetings/application/meeting_timing.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_payloads.dart';
import 'package:team_project_manager/features/meetings/data/meeting_repository.dart';
import 'package:team_project_manager/features/meetings/data/meeting_room_controller.dart';
import 'package:team_project_manager/features/meetings/presentation/meeting_call_screen.dart';
import 'package:team_project_manager/features/projects/presentation/projects_overview_screen.dart';

import '../support/project_fixtures.dart';
import 'meeting_test_harness.dart';

// "Now" is Tue 17 Nov 2026, 14:30 (meeting_test_harness.dart).

DateTime _t(int h, [int m = 0]) => DateTime(2026, 11, 17, h, m);

/// Scheduled in-app meeting 14:20–15:20, started by the host at 14:25.
Meeting _scheduledLive({DateTime? endedAt}) => testMeeting(
  id: 'live',
  title: 'Daily standup',
  inApp: true,
  start: _t(14, 20),
  startedAt: _t(14, 25),
  endedAt: endedAt,
);

/// An instant meeting the host started at 12:00: its `endAt` (13:00) is
/// long gone, but instant meetings stay open 3 hours from `startedAt`.
Meeting _instant({DateTime? endedAt}) => testMeeting(
  id: 'inst',
  title: 'Instant meeting',
  inApp: true,
  instant: true,
  start: _t(12),
  startedAt: _t(12),
  endedAt: endedAt,
);

Finder get _liveCard => find.byKey(const ValueKey('home-live-meeting'));

/// The call screen of [meeting] over Home (the Live meeting card), as
/// [uid], joined unless [join] is false.
Future<(MeetingTestApp, FakeMeetingRoomController)> _inCall(
  WidgetTester tester, {
  required String uid,
  required Meeting meeting,
  bool join = true,
  Size size = const Size(390, 1400),
}) async {
  final room = FakeMeetingRoomController();
  final app = await pumpMeetings(
    tester,
    uid: uid,
    home: ProjectsOverviewScreen(adminView: uid.startsWith('admin')),
    location: '/meeting/${meeting.id}/call',
    meetings: [meeting],
    room: () => room,
    size: size,
    reduceMotion: true,
  );
  if (join) {
    await tapVisible(tester, find.byKey(const ValueKey('call-join-now')));
  }
  return (app, room);
}

Future<void> _openLeaveSheet(WidgetTester tester) async {
  await tapVisible(tester, find.byKey(const ValueKey('call-leave')));
}

void main() {
  // ------------------------------------------------ live / ended logic
  group('live / ended logic', () {
    test('scheduled: live while started, not ended and not expired', () {
      final m = _scheduledLive();
      expect(isMeetingLive(m, now: meetingTestNow), isTrue);
      expect(isMeetingEnded(m, now: meetingTestNow), isFalse);
      expect(meetingClosesAt(m), _t(15, 50));
      expect(isMeetingPast(m, now: meetingTestNow), isFalse);
      // Expired by the clock (endAt + 30 min) even without endedAt.
      expect(isMeetingLive(m, now: _t(15, 51)), isFalse);
      expect(isMeetingEnded(m, now: _t(15, 51)), isTrue);
      expect(isMeetingPast(m, now: _t(15, 51)), isTrue);
      expect(
        meetingJoinStatus(m, 'member1', now: _t(15, 51)),
        MeetingJoinStatus.ended,
      );
    });

    test('endedAt set: never live, past at once, join ended', () {
      final m = _scheduledLive(endedAt: _t(14, 28));
      expect(isMeetingLive(m, now: meetingTestNow), isFalse);
      expect(isMeetingEnded(m, now: meetingTestNow), isTrue);
      expect(isMeetingPast(m, now: meetingTestNow), isTrue);
      expect(isMeetingToday(m, now: meetingTestNow), isFalse);
      expect(isStartingSoon(m, now: meetingTestNow), isFalse);
      expect(
        meetingJoinStatus(m, 'member1', now: meetingTestNow),
        MeetingJoinStatus.ended,
      );
      expect(
        meetingJoinStatus(m, 'admin', now: meetingTestNow),
        MeetingJoinStatus.ended,
      );
      expect(
        liveMeetings([m], uid: 'member1', now: meetingTestNow),
        isEmpty,
      );
      expect(pastMeetings([m], now: meetingTestNow), [m]);
      expect(upcomingMeetings([m], now: meetingTestNow), isEmpty);
    });

    test('instant: open 3 hours from startedAt, not until endAt', () {
      final m = _instant();
      expect(instantMeetingMaxDuration, const Duration(hours: 3));
      expect(meetingClosesAt(m), _t(15));
      // 14:30: past its endAt (13:00) but still live, so not Past.
      expect(isMeetingLive(m, now: meetingTestNow), isTrue);
      expect(isMeetingPast(m, now: meetingTestNow), isFalse);
      expect(
        meetingJoinStatus(m, 'member1', now: meetingTestNow).isOpen,
        isTrue,
      );
      expect(
        liveMeetings([m], uid: 'member1', now: meetingTestNow).single.live,
        isTrue,
      );
      // 15:01: expired, even though nobody ended it.
      expect(isMeetingLive(m, now: _t(15, 1)), isFalse);
      expect(isMeetingPast(m, now: _t(15, 1)), isTrue);
      expect(liveMeetings([m], uid: 'member1', now: _t(15, 1)), isEmpty);
      // Ended for everyone: gone at once.
      final ended = _instant(endedAt: _t(14, 29));
      expect(isMeetingLive(ended, now: meetingTestNow), isFalse);
      expect(
        liveMeetings([ended], uid: 'admin', now: meetingTestNow),
        isEmpty,
      );
    });

    test('instant before the host joins: 3 hours from startAt', () {
      final m = testMeeting(
        inApp: true,
        instant: true,
        start: _t(14, 29),
      );
      expect(meetingClosesAt(m), _t(17, 29));
      expect(
        liveMeetings([m], uid: 'member1', now: meetingTestNow).single.live,
        isFalse,
      );
    });

    test('a stuck meeting from before endedAt existed is not live', () {
      // Started yesterday, never ended: expired by endAt + 30 min.
      final stuck = testMeeting(
        id: 'stuck',
        inApp: true,
        start: DateTime(2026, 11, 16, 10),
        startedAt: DateTime(2026, 11, 16, 10),
      );
      expect(isMeetingLive(stuck, now: meetingTestNow), isFalse);
      expect(
        liveMeetings([stuck], uid: 'admin', now: meetingTestNow),
        isEmpty,
      );
      expect(pastMeetings([stuck], now: meetingTestNow), [stuck]);
    });

    test('fromMap reads endedAt and instant; pending endedAt counts', () {
      Map<String, dynamic> doc([Map<String, dynamic> extra = const {}]) => {
        'title': 'x',
        'projectId': 'p',
        'organizerId': 'admin',
        'startAt': Timestamp.fromDate(_t(14)),
        'endAt': Timestamp.fromDate(_t(15)),
        'participantIds': ['admin', 'member1'],
        'status': 'scheduled',
        'inApp': true,
        ...extra,
      };
      final plain = Meeting.fromMap('a', doc());
      expect(plain.endedAt, isNull);
      expect(plain.instant, isFalse);
      final ended = Meeting.fromMap(
        'b',
        doc({'endedAt': Timestamp.fromDate(_t(14, 40)), 'instant': true}),
      );
      expect(ended.endedAt, _t(14, 40));
      expect(ended.instant, isTrue);
      // The writer's own snapshot before the server time resolves.
      expect(Meeting.fromMap('c', doc({'endedAt': null})).endedAt, isNotNull);
    });

    test('drafts write instant only on an in-app create', () {
      MeetingDraft draft({bool inApp = true, bool instant = true}) =>
          MeetingDraft(
            title: 'Instant meeting',
            projectId: 'p',
            startAt: _t(14),
            endAt: _t(15),
            participantIds: const ['member1'],
            inApp: inApp,
            instant: instant,
          );
      expect(draft().toMap(organizerUid: 'admin')['instant'], isTrue);
      expect(
        draft().toMap(organizerUid: 'admin', forUpdate: true),
        isNot(contains('instant')),
      );
      expect(
        draft(inApp: false).toMap(organizerUid: 'admin'),
        isNot(contains('instant')),
      );
      expect(
        draft(instant: false).toMap(organizerUid: 'admin'),
        isNot(contains('instant')),
      );
    });
  });

  // ------------------------------------- preview fake mirrors the rules
  group('PreviewMeetingRepository.endForEveryone (rules mirror)', () {
    PreviewMeetingRepository repo(String uid, List<Meeting> meetings) =>
        PreviewMeetingRepository(
          projectOf: (_) => testProject(),
          currentUid: () => uid,
          meetings: meetings,
          now: () => meetingTestNow,
        );

    test('the host ends it once; a second call changes nothing', () async {
      final r = repo('admin', [_scheduledLive()]);
      await r.endForEveryone('live');
      expect(r.meetings['live']!.endedAt, meetingTestNow);
      await r.endForEveryone('live');
      expect(r.meetings['live']!.endedAt, meetingTestNow);
    });

    test('a Member / participant is refused', () async {
      final r = repo('member1', [_scheduledLive()]);
      await expectLater(
        r.endForEveryone('live'),
        throwsA(isA<PreviewPermissionDenied>()),
      );
      expect(r.meetings['live']!.endedAt, isNull);
    });

    test('before the host joined (no startedAt) it is refused', () async {
      final r = repo('admin', [
        testMeeting(id: 'soon', inApp: true, start: _t(14, 35)),
      ]);
      await expectLater(
        r.endForEveryone('soon'),
        throwsA(isA<MeetingNotStartedException>()),
      );
    });

    test('a missing meeting throws MeetingClosedException', () async {
      final r = repo('admin', const []);
      await expectLater(
        r.endForEveryone('nope'),
        throwsA(isA<MeetingClosedException>()),
      );
    });

    test('an ended meeting can no longer be edited', () async {
      final ended = _scheduledLive(endedAt: _t(14, 28));
      final r = repo('admin', [ended]);
      await expectLater(
        r.update(
          'live',
          ended.draft,
          organizerName: 'Ada Admin',
          detail: 'x',
        ),
        throwsA(isA<PreviewPermissionDenied>()),
      );
    });
  });

  // ------------------------------------------------ the host ends it
  group('End meeting for everyone', () {
    testWidgets('instant meeting: saves endedAt, leaves, and the Live card '
        'disappears from Home', (tester) async {
      final (app, room) = await _inCall(
        tester,
        uid: 'admin',
        meeting: _instant(),
      );
      await _openLeaveSheet(tester);
      await tapVisible(tester, find.byKey(const ValueKey('call-end-for-all')));

      expect(app.repo.meetings['inst']!.endedAt, meetingTestNow);
      expect(app.repo.endForEveryoneCalls, 1);
      expect(room.calls, containsAllInOrder(['signal:meeting-ended', 'leave']));
      // Back on Home: no Live meeting card any more.
      expect(find.byKey(const ValueKey('call-leave')), findsNothing);
      expect(_liveCard, findsNothing);
    });

    testWidgets('the host joining and ending at once: startedAt then endedAt',
        (tester) async {
      final (app, _) = await _inCall(
        tester,
        uid: 'admin',
        meeting: testMeeting(id: 'soon', inApp: true, start: _t(14, 35)),
      );
      await _openLeaveSheet(tester);
      await tapVisible(tester, find.byKey(const ValueKey('call-end-for-all')));
      final m = app.repo.meetings['soon']!;
      expect(m.startedAt, isNotNull);
      expect(m.endedAt, isNotNull);
    });

    testWidgets('a network error keeps the host in the call, with an error',
        (tester) async {
      final (app, room) = await _inCall(
        tester,
        uid: 'admin',
        meeting: _scheduledLive(),
      );
      app.repo.endForEveryoneError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
      );
      await _openLeaveSheet(tester);
      await tapVisible(tester, find.byKey(const ValueKey('call-end-for-all')));

      expect(find.text(endMeetingFailedMessage), findsOneWidget);
      expect(find.byKey(const ValueKey('call-leave')), findsOneWidget);
      expect(room.hasLeft, isFalse);
      expect(app.repo.meetings['live']!.endedAt, isNull);

      // Retrying once the network is back works (the SnackBar, over the
      // controls, goes first).
      ScaffoldMessenger.of(
        tester.element(find.byKey(const ValueKey('call-leave'))),
      ).hideCurrentSnackBar();
      await tester.pumpAndSettle();
      app.repo.endForEveryoneError = null;
      await _openLeaveSheet(tester);
      await tapVisible(tester, find.byKey(const ValueKey('call-end-for-all')));
      expect(app.repo.meetings['live']!.endedAt, isNotNull);
      expect(room.hasLeft, isTrue);
    });

    testWidgets('double taps are ignored while it saves', (tester) async {
      final (app, _) = await _inCall(
        tester,
        uid: 'admin',
        meeting: _scheduledLive(),
      );
      final gate = Completer<void>();
      app.repo.endForEveryoneGate = gate.future;
      await _openLeaveSheet(tester);
      await tester.tap(find.byKey(const ValueKey('call-end-for-all')));
      // The sheet closes; the progress bar animates, so no pumpAndSettle.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('call-ending')), findsOneWidget);
      final leave = find.descendant(
        of: find.byKey(const ValueKey('call-leave')),
        matching: find.byType(IconButton),
      );
      expect(tester.widget<IconButton>(leave).onPressed, isNull);
      await tester.tap(leave, warnIfMissed: false);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('call-end-for-all')), findsNothing);

      gate.complete();
      await tester.pumpAndSettle();
      expect(app.repo.endForEveryoneCalls, 1);
      expect(app.repo.meetings['live']!.endedAt, isNotNull);
    });

    testWidgets('"Leave meeting" does not end it for the others', (
      tester,
    ) async {
      final (app, room) = await _inCall(
        tester,
        uid: 'admin',
        meeting: _instant(),
      );
      await _openLeaveSheet(tester);
      await tapVisible(tester, find.byKey(const ValueKey('call-leave-only')));
      expect(room.hasLeft, isTrue);
      expect(room.calls, isNot(contains('signal:meeting-ended')));
      expect(app.repo.endForEveryoneCalls, 0);
      expect(app.repo.meetings['inst']!.endedAt, isNull);
      // Still live for everyone else: the card stays (now "Rejoin").
      expect(_liveCard, findsOneWidget);
      expect(find.text('Rejoin'), findsOneWidget);
    });

    testWidgets('a Member just leaves: no End for everyone, nothing saved', (
      tester,
    ) async {
      final (app, room) = await _inCall(
        tester,
        uid: 'member1',
        meeting: _scheduledLive(),
      );
      await _openLeaveSheet(tester);
      expect(find.byKey(const ValueKey('call-end-for-all')), findsNothing);
      expect(find.text('End meeting for everyone'), findsNothing);
      expect(room.hasLeft, isTrue);
      expect(app.repo.endForEveryoneCalls, 0);
      expect(app.repo.meetings['live']!.endedAt, isNull);
    });
  });

  // ------------------------------------------- everyone else reacts
  group('participants when endedAt arrives', () {
    testWidgets('in the call: leaves, says why, back to the previous screen',
        (tester) async {
      final (app, room) = await _inCall(
        tester,
        uid: 'member1',
        meeting: _scheduledLive(),
      );
      expect(find.byKey(const ValueKey('call-leave')), findsOneWidget);
      // The host ends it on their device (no LiveKit signal needed).
      app.repo.serverWrite(_scheduledLive(endedAt: meetingTestNow));
      await tester.pumpAndSettle();

      expect(room.hasLeft, isTrue);
      expect(find.byKey(const ValueKey('call-leave')), findsNothing);
      expect(find.text(hostEndedMeetingMessage), findsOneWidget);
      expect(_liveCard, findsNothing);
    });

    testWidgets('in the lobby: same', (tester) async {
      final (app, room) = await _inCall(
        tester,
        uid: 'member1',
        meeting: _scheduledLive(),
        join: false,
      );
      app.repo.serverWrite(_scheduledLive(endedAt: meetingTestNow));
      await tester.pumpAndSettle();
      expect(room.hasLeft, isTrue);
      expect(find.byKey(const ValueKey('call-join-now')), findsNothing);
      expect(find.text(hostEndedMeetingMessage), findsOneWidget);
    });

    testWidgets('the host signal and the doc both arriving leave only once', (
      tester,
    ) async {
      final (app, room) = await _inCall(
        tester,
        uid: 'member1',
        meeting: _scheduledLive(),
      );
      room.emitSignal(
        const CallSignal(CallSignalType.meetingEnded, from: 'admin'),
      );
      app.repo.serverWrite(_scheduledLive(endedAt: meetingTestNow));
      await tester.pumpAndSettle();
      expect(room.calls.where((c) => c == 'leave'), hasLength(1));
      expect(find.text(hostEndedMeetingMessage), findsOneWidget);
    });
  });

  // ------------------------------------------- ended meetings in the UI
  group('ended meetings', () {
    final ended = _scheduledLive(endedAt: _t(14, 28));

    testWidgets('the call route says "This meeting has ended"', (
      tester,
    ) async {
      final room = FakeMeetingRoomController();
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/meeting/live/call',
        meetings: [ended],
        room: () => room,
      );
      expect(find.text('This meeting has ended'), findsOneWidget);
      expect(find.byKey(const ValueKey('call-join-now')), findsNothing);
    });

    testWidgets('detail: no Join / Start button, "Meeting ended"', (
      tester,
    ) async {
      for (final (uid, path) in [
        ('member1', '/member/meetings/live'),
        ('admin', '/leader/meetings/live'),
      ]) {
        await pumpMeetings(
          tester,
          uid: uid,
          location: path,
          meetings: [ended],
        );
        expect(
          find.byKey(const ValueKey('meeting-join-button')),
          findsNothing,
        );
        expect(find.text('Meeting ended'), findsOneWidget);
        expect(find.text('Ended'), findsOneWidget);
        expect(find.text('Live now'), findsNothing);
      }
    });

    testWidgets('Meet tab: under Past, not Upcoming, no Join', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meet',
        meetings: [ended],
      );
      expect(find.text('Upcoming (0)'), findsOneWidget);
      expect(find.text('Past (1)'), findsOneWidget);
      await tester.tap(find.text('Past (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Daily standup'), findsOneWidget);
      expect(find.byKey(const ValueKey('meeting-join-button')), findsNothing);
      expect(find.text('Live now'), findsNothing);
    });

    testWidgets('Home: no Live meeting card', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        home: const ProjectsOverviewScreen(adminView: false),
        meetings: [ended],
        reduceMotion: true,
      );
      expect(_liveCard, findsNothing);
    });

    testWidgets('a meeting_started notice of an ended meeting says "Ended" '
        'and opens the detail, not the call', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/notifications',
        meetings: [ended],
        seedNotices: {
          meetingStartedNotificationId('live', 'member1'): {
            ...meetingStartedNotices(
              ended,
              hostName: 'Ada Admin',
            )[meetingStartedNotificationId('live', 'member1')]!,
            'createdAt': _t(14, 25),
          },
        },
        extraRoutes: [
          GoRoute(
            path: '/notifications',
            builder: (_, _) => const NotificationsScreen(),
          ),
        ],
      );
      expect(find.text('Daily standup · Ended'), findsOneWidget);
      expect(find.text(meetingStartedDetail), findsNothing);
      await tapVisible(tester, find.text('Ada Admin started Daily standup'));
      expect(find.byKey(const ValueKey('call-join-now')), findsNothing);
      expect(find.text('Meeting ended'), findsOneWidget);
    });
  });

  // --------------------------------------------------------- layout
  group('no overflow at 320 px, text scale 1.3', () {
    for (final dark in [false, true]) {
      final label = dark ? 'dark' : 'light';
      testWidgets('ended call route, detail, Past and Home ($label)', (
        tester,
      ) async {
        final ended = _scheduledLive(endedAt: _t(14, 28));
        for (final location in [
          '/meeting/live/call',
          '/member/meetings/live',
          '/member/meet',
        ]) {
          await pumpMeetings(
            tester,
            uid: 'member1',
            location: location,
            home: const ProjectsOverviewScreen(adminView: false),
            meetings: [ended],
            size: const Size(320, 640),
            textScale: 1.3,
            theme: dark ? AppTheme.darkTheme : null,
            reduceMotion: true,
          );
          expect(tester.takeException(), isNull, reason: location);
        }
      });

      testWidgets('host call while ending, and after ($label)', (
        tester,
      ) async {
        final room = FakeMeetingRoomController();
        final app = await pumpMeetings(
          tester,
          uid: 'admin',
          home: const ProjectsOverviewScreen(adminView: true),
          location: '/meeting/inst/call',
          meetings: [_instant()],
          room: () => room,
          size: const Size(320, 640),
          textScale: 1.3,
          theme: dark ? AppTheme.darkTheme : null,
          reduceMotion: true,
        );
        await tapVisible(tester, find.byKey(const ValueKey('call-join-now')));
        final gate = Completer<void>();
        app.repo.endForEveryoneGate = gate.future;
        await _openLeaveSheet(tester);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('call-end-for-all')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byKey(const ValueKey('call-ending')), findsOneWidget);
        expect(tester.takeException(), isNull);
        gate.complete();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_liveCard, findsNothing);
      });
    }
  });
}
