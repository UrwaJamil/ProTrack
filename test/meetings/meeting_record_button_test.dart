import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/dev_preview/fakes/fake_meeting_room_controller.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_recorder_server.dart';
import 'package:team_project_manager/dev_preview/preview_catalog.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/meetings/data/livekit_config.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_recording.dart';
import 'package:team_project_manager/features/meetings/data/meeting_room_controller.dart';
import 'package:team_project_manager/features/profile/presentation/settings_paths.dart';

import '../support/project_fixtures.dart';
import 'meeting_test_harness.dart';

// "Now" is Tue 17 Nov 2026, 14:30 (meeting_test_harness.dart).

/// In-app, 14:35–15:35, organized by `admin`; `admin2` (another Admin)
/// and `member1` are participants.
Meeting _live() => testMeeting(
  inApp: true,
  start: DateTime(2026, 11, 17, 14, 35),
  organizer: 'admin',
  invited: const ['member1', 'admin2'],
);

final _project = testProject(
  members: {
    'admin': UserRole.leader,
    'member1': UserRole.member,
    'admin2': UserRole.leader,
  },
);

CallParticipant _remote(String id) =>
    CallParticipant(identity: id, name: 'Person $id', micOn: true);

final _record = find.byKey(const ValueKey('call-record'));
final _chip = find.byKey(const ValueKey('call-recording-chip'));
final _confirm = find.byKey(const ValueKey('recording-confirm'));
final _notice = find.byKey(const ValueKey('recording-notice'));

typedef _Call = ({FakeMeetingRoomController room, MeetingTestApp app});

Future<_Call> _inCall(
  WidgetTester tester, {
  required String uid,
  Size size = const Size(390, 800),
  double textScale = 1,
  ThemeData? theme,
  bool canScreenShare = false,
  LiveKitConfig liveKit = testLiveKitConfig,
  void Function(PreviewRecorderServer)? setUpRecorder,
}) async {
  final room = FakeMeetingRoomController(
    others: [
      for (final id in ['a', 'b', 'c']) _remote(id),
    ],
    canScreenShare: canScreenShare,
  );
  final app = await pumpMeetings(
    tester,
    uid: uid,
    location: '/meeting/mt1/call',
    meetings: [_live()],
    projects: [_project],
    room: () => room,
    size: size,
    textScale: textScale,
    theme: theme,
    liveKit: liveKit,
    setUpRecorder: setUpRecorder,
    extraRoutes: [
      GoRoute(
        path: '$meetingRecordsPath/:id',
        builder: (_, s) =>
            Scaffold(body: Text('record page ${s.pathParameters['id']}')),
      ),
    ],
  );
  await tapVisible(tester, find.byKey(const ValueKey('call-join-now')));
  return (room: room, app: app);
}

/// Host: Record, then "Start recording" in the confirmation.
Future<void> _startRecording(WidgetTester tester) async {
  await tapVisible(tester, _record);
  expect(_confirm, findsOneWidget);
  await tapVisible(
    tester,
    find.byKey(const ValueKey('recording-confirm-start')),
  );
}

List<CallSignalType> _sent(FakeMeetingRoomController room) => [
  for (final s in room.sentSignals) s.type,
];

void main() {
  group('Record button (host only)', () {
    testWidgets('the host (organizer) sees it', (tester) async {
      await _inCall(tester, uid: 'admin');
      expect(_record, findsOneWidget);
      expect(find.byTooltip('Record'), findsOneWidget);
      expect(_chip, findsNothing);
      // Nothing of the removed transcription is left.
      expect(find.byKey(const ValueKey('call-transcribe')), findsNothing);
      expect(find.textContaining('Transcri'), findsNothing);
    });

    testWidgets('a Member participant does not', (tester) async {
      await _inCall(tester, uid: 'member1');
      expect(find.byKey(const ValueKey('call-mic')), findsOneWidget);
      expect(_record, findsNothing);
    });

    testWidgets('another Admin (a participant, not the host) does not', (
      tester,
    ) async {
      await _inCall(tester, uid: 'admin2');
      expect(find.byKey(const ValueKey('call-mic')), findsOneWidget);
      expect(_record, findsNothing);
    });
  });

  group('host starts / stops', () {
    testWidgets('asks first; Cancel records nothing', (tester) async {
      final (:room, :app) = await _inCall(tester, uid: 'admin');
      await tapVisible(tester, _record);
      expect(_confirm, findsOneWidget);
      expect(find.text('Start recording this meeting?'), findsOneWidget);
      expect(
        find.textContaining('Everyone in the call will be notified.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(_confirm, findsNothing);
      expect(app.recorder.calls, isEmpty);
      expect(room.sentSignals, isEmpty);
      expect(_chip, findsNothing);
    });

    testWidgets('start calls POST /recording/start with the ID token, shows '
        'the chip + banner and tells everyone', (tester) async {
      final (:room, :app) = await _inCall(tester, uid: 'admin');
      await _startRecording(tester);

      expect(app.recorder.calls, ['POST /recording/start mt1']);
      final doc = app.recordings.all.single;
      expect(doc.status, MeetingRecordingStatus.recording);
      expect(doc.organizerId, 'admin');
      expect(_chip, findsOneWidget);
      expect(find.text('Recording'), findsOneWidget);
      expect(find.text('0:00'), findsOneWidget);
      expect(
        find.text('Recording started. Everyone in the call was notified.'),
        findsOneWidget,
      );
      expect(find.byTooltip('Stop recording'), findsOneWidget);

      final signal = room.sentSignals.single;
      expect(signal.type, CallSignalType.recordingStarted);
      expect(signal.type.topic, 'recording');
      expect(signal.to, isNull);
      expect(signal.data['elapsedSec'], 0);
      expect(signal.data['by'], isA<String>());
      expect((signal.data['by']! as String).isNotEmpty, isTrue);
    });

    testWidgets('stop calls POST /recording/stop, tells everyone and offers '
        'Open in Meeting records', (tester) async {
      final (:room, :app) = await _inCall(tester, uid: 'admin');
      await _startRecording(tester);
      await tapVisible(tester, _record);

      expect(app.recorder.calls, [
        'POST /recording/start mt1',
        'POST /recording/stop mt1',
      ]);
      expect(app.recordings.all.single.status, MeetingRecordingStatus.ready);
      expect(_chip, findsNothing);
      expect(_sent(room), [
        CallSignalType.recordingStarted,
        CallSignalType.recordingStopped,
      ]);
      expect(find.text('Recording saved to Meeting records'), findsOneWidget);
      expect(find.byTooltip('Record'), findsOneWidget);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('record page mt1'), findsOneWidget);
    });

    testWidgets('people who join later get the signal too', (tester) async {
      final (:room, app: _) = await _inCall(tester, uid: 'admin');
      await _startRecording(tester);
      room.addRemote(_remote('late'));
      await tester.pumpAndSettle();
      final last = room.sentSignals.last;
      expect(last.type, CallSignalType.recordingStarted);
      expect(last.to, ['late']);
      // Not again on the next change.
      room.setConnectionState(CallConnectionState.connected);
      await tester.pumpAndSettle();
      expect(
        room.sentSignals.where(
          (s) => s.type == CallSignalType.recordingStarted,
        ),
        hasLength(2),
      );
    });

    for (final (status, message) in [
      (429, 'Too many recordings running'),
      (403, 'Not allowed'),
    ]) {
      testWidgets('start error $status -> "$message" with Retry', (
        tester,
      ) async {
        final (room: _, :app) = await _inCall(
          tester,
          uid: 'admin',
          setUpRecorder: (r) => r.failNextStartWith = status,
        );
        await _startRecording(tester);
        expect(find.text(message), findsOneWidget);
        expect(_chip, findsNothing);
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        expect(_chip, findsOneWidget);
        expect(app.recorder.calls, hasLength(2));
      });
    }

    testWidgets('an unreachable recorder -> "Recorder service is not '
        'reachable"', (tester) async {
      await _inCall(
        tester,
        uid: 'admin',
        setUpRecorder: (r) => r.reachable = false,
      );
      await _startRecording(tester);
      expect(find.text('Recorder service is not reachable'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(_chip, findsNothing);
    });

    testWidgets('without RECORDER_URL: "Recording service is not set up" '
        'with the setup steps, no call', (tester) async {
      final (room: _, :app) = await _inCall(
        tester,
        uid: 'admin',
        liveKit: const LiveKitConfig(
          url: 'wss://test.invalid',
          apiKey: 'test-key',
          apiSecret: 'test-secret-test-secret-test-secret',
        ),
      );
      await tapVisible(tester, _record);
      expect(find.byKey(const ValueKey('recording-not-setup')), findsOneWidget);
      expect(find.text('Recording service is not set up'), findsOneWidget);
      expect(_confirm, findsNothing);
      await tester.tap(find.byKey(const ValueKey('recording-setup-steps')));
      await tester.pumpAndSettle();
      expect(find.textContaining('npm start'), findsOneWidget);
      expect(find.textContaining('RECORDER_URL'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('recording-not-setup-ok')));
      await tester.pumpAndSettle();
      expect(app.recorder.calls, isEmpty);
    });
  });

  group('host leaves while recording', () {
    testWidgets('Leave asks "Stop recording and leave?"; Cancel stays', (
      tester,
    ) async {
      final (:room, :app) = await _inCall(tester, uid: 'admin');
      await _startRecording(tester);
      await tapVisible(tester, find.byKey(const ValueKey('call-leave')));
      await tapVisible(tester, find.byKey(const ValueKey('call-leave-only')));
      expect(find.text('Stop recording and leave?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(room.hasLeft, isFalse);
      expect(_chip, findsOneWidget);
      expect(app.recorder.calls, ['POST /recording/start mt1']);

      await tapVisible(tester, find.byKey(const ValueKey('call-leave')));
      await tapVisible(tester, find.byKey(const ValueKey('call-leave-only')));
      await tapVisible(
        tester,
        find.byKey(const ValueKey('recording-stop-leave')),
      );
      expect(app.recorder.calls.last, 'POST /recording/stop mt1');
      expect(room.hasLeft, isTrue);
      expect(find.text('Recording saved to Meeting records'), findsOneWidget);
    });

    testWidgets('End for everyone stops the recording without asking', (
      tester,
    ) async {
      final (:room, :app) = await _inCall(tester, uid: 'admin');
      await _startRecording(tester);
      await tapVisible(tester, find.byKey(const ValueKey('call-leave')));
      await tapVisible(tester, find.byKey(const ValueKey('call-end-for-all')));
      expect(find.text('Stop recording and leave?'), findsNothing);
      expect(app.recorder.calls.last, 'POST /recording/stop mt1');
      expect(_sent(room), [
        CallSignalType.recordingStarted,
        CallSignalType.recordingStopped,
        CallSignalType.meetingEnded,
      ]);
      expect(room.hasLeft, isTrue);
      expect(app.recordings.all.single.status, MeetingRecordingStatus.ready);
    });
  });

  group('participants', () {
    CallSignal started({String from = 'admin', int elapsed = 65}) => CallSignal(
      CallSignalType.recordingStarted,
      from: from,
      data: {'by': 'Ada Admin', 'elapsedSec': elapsed},
    );

    testWidgets('see the chip + timer and a notice after the data message', (
      tester,
    ) async {
      final (:room, app: _) = await _inCall(tester, uid: 'member1');
      room.emitSignal(started());
      await tester.pumpAndSettle();
      expect(_notice, findsOneWidget);
      expect(
        find.text("Ada Admin started recording this meeting's audio."),
        findsOneWidget,
      );
      expect(find.text('Leave meeting'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('recording-notice-ok')));
      await tester.pumpAndSettle();
      expect(_notice, findsNothing);
      expect(_chip, findsOneWidget);
      expect(find.text('1:05'), findsOneWidget);
      expect(room.hasLeft, isFalse);
      // No Record button for them.
      expect(_record, findsNothing);

      // A repeat (e.g. re-sent) doesn't open a second notice.
      room.emitSignal(started(elapsed: 70));
      await tester.pumpAndSettle();
      expect(_notice, findsNothing);

      room.emitSignal(
        const CallSignal(CallSignalType.recordingStopped, from: 'admin'),
      );
      await tester.pumpAndSettle();
      expect(_chip, findsNothing);
      expect(find.text('The host stopped recording.'), findsOneWidget);
    });

    testWidgets('"Leave meeting" in the notice leaves the call', (
      tester,
    ) async {
      final (:room, app: _) = await _inCall(tester, uid: 'member1');
      room.emitSignal(started());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('recording-notice-leave')));
      await tester.pumpAndSettle();
      expect(room.hasLeft, isTrue);
      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('another Admin sees it too; signals from non-organizers are '
        'ignored', (tester) async {
      final (:room, app: _) = await _inCall(tester, uid: 'admin2');
      room.emitSignal(started(from: 'member1'));
      await tester.pumpAndSettle();
      expect(_notice, findsNothing);
      expect(_chip, findsNothing);
      room.emitSignal(started());
      await tester.pumpAndSettle();
      expect(_notice, findsOneWidget);
    });
  });

  group('no overflow at 320 px, text scale 1.3', () {
    for (final dark in [false, true]) {
      testWidgets('host recording, every control${dark ? ' (dark)' : ''}', (
        tester,
      ) async {
        await _inCall(
          tester,
          uid: 'admin',
          size: const Size(320, 640),
          textScale: 1.3,
          theme: dark ? AppTheme.darkTheme : null,
          canScreenShare: true,
        );
        expect(tester.takeException(), isNull);
        final rect = tester.getRect(_record);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
        await _startRecording(tester);
        expect(tester.takeException(), isNull);
        expect(_chip, findsOneWidget);
        expect(find.byKey(const ValueKey('call-banner')), findsOneWidget);
      });

      testWidgets('participant notice + chip${dark ? ' (dark)' : ''}', (
        tester,
      ) async {
        final (:room, app: _) = await _inCall(
          tester,
          uid: 'member1',
          size: const Size(320, 640),
          textScale: 1.3,
          theme: dark ? AppTheme.darkTheme : null,
        );
        room.emitSignal(
          const CallSignal(
            CallSignalType.recordingStarted,
            from: 'admin',
            data: {'by': 'Ada Admin with a rather long name', 'elapsedSec': 3},
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_notice, findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('recording-notice-ok')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_chip, findsOneWidget);
      });
    }
  });

  test('the dev preview catalog has the recording entries and no '
      'transcription ones', () {
    final titles = [for (final e in previewEntries) e.title];
    expect(
      titles,
      containsAll([
        'Call: recording (host)',
        'Call: Record not set up',
        'Call: recorder offline',
        'Call: host is recording (Member)',
        'Meeting record',
        'Meeting record: recorder offline',
      ]),
    );
    for (final e in previewEntries) {
      final text = '${e.title} ${e.path} ${e.note ?? ''}'.toLowerCase();
      expect(text, isNot(contains('transcrib')), reason: e.title);
      expect(text, isNot(contains('transcription')), reason: e.title);
    }
  });
}
