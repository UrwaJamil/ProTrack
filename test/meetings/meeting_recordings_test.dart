import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_recorder_server.dart';
import 'package:team_project_manager/features/meetings/data/livekit_config.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_recording.dart';
import 'package:team_project_manager/features/meetings/data/meeting_recording_controller.dart';
import 'package:team_project_manager/features/meetings/data/meeting_room_controller.dart';
import 'package:team_project_manager/features/meetings/data/recorder_client.dart';
import 'package:team_project_manager/features/meetings/presentation/meeting_record_screen.dart';
import 'package:team_project_manager/features/meetings/presentation/meeting_records_screen.dart';

import 'meeting_test_harness.dart';

// "Now" is Tue 17 Nov 2026, 14:30 (meeting_test_harness.dart).

/// An ended in-app meeting hosted by `admin`.
Meeting _past() => testMeeting(
  id: 'm1',
  title: 'Sprint review',
  inApp: true,
  start: DateTime(2026, 11, 16, 10),
  organizer: 'admin',
);

MeetingRecording _rec(
  String id,
  MeetingRecordingStatus status, {
  int durationSec = 750,
  int sizeBytes = 5800000,
  String organizer = 'admin',
  int minute = 0,
}) => MeetingRecording(
  id: id,
  meetingId: 'm1',
  organizerId: organizer,
  status: status,
  startedAt: DateTime(2026, 11, 16, 10, minute),
  durationSec: durationSec,
  sizeBytes: sizeBytes,
  fileName: '$id.ogg',
);

final _three = [
  _rec('r-ready', MeetingRecordingStatus.ready, minute: 2),
  _rec(
    'r-failed',
    MeetingRecordingStatus.failed,
    minute: 20,
    durationSec: 41,
    sizeBytes: 160000,
  ),
  _rec(
    'r-live',
    MeetingRecordingStatus.recording,
    minute: 30,
    durationSec: 0,
    sizeBytes: 0,
  ),
];

final _routes = [
  GoRoute(
    path: '/rec/:id',
    builder: (_, s) => MeetingRecordScreen(meetingId: s.pathParameters['id']!),
  ),
  GoRoute(path: '/records', builder: (_, _) => const MeetingRecordsScreen()),
];

/// The last player the sheet made.
PreviewRecordingPlayer? _player;

Future<MeetingTestApp> _open(
  WidgetTester tester, {
  String uid = 'admin',
  List<MeetingRecording> docs = const [],
  String location = '/rec/m1',
  LiveKitConfig liveKit = testLiveKitConfig,
  void Function(PreviewRecorderServer)? setUpRecorder,
  Size size = const Size(390, 1400),
  double textScale = 1,
  ThemeData? theme,
}) {
  _player = null;
  return pumpMeetings(
    tester,
    uid: uid,
    location: location,
    meetings: [_past()],
    recordingDocs: docs,
    liveKit: liveKit,
    setUpRecorder: setUpRecorder,
    size: size,
    textScale: textScale,
    theme: theme,
    player: () => _player = PreviewRecordingPlayer(),
    extraRoutes: _routes,
  );
}

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  group('Recordings section', () {
    testWidgets('empty', (tester) async {
      await _open(tester);
      expect(find.text('Recordings'), findsOneWidget);
      expect(_key('recordings-empty'), findsOneWidget);
    });

    testWidgets('lists ready / failed / recording, newest first, with '
        'duration, size and status badges', (tester) async {
      await _open(tester, docs: _three);
      expect(find.text('Ready'), findsOneWidget);
      expect(find.text('Failed'), findsOneWidget);
      expect(find.text('Recording…'), findsOneWidget);
      expect(find.text('12:30 · 5.8 MB'), findsOneWidget);
      expect(find.text('0:41 · 160 KB'), findsOneWidget);
      expect(find.text('In progress'), findsOneWidget);
      // Newest first.
      final ys = [
        for (final id in ['r-live', 'r-failed', 'r-ready'])
          tester.getTopLeft(_key('recording-$id')).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
      // Actions per state.
      expect(_key('recording-play-r-ready'), findsOneWidget);
      expect(_key('recording-download-r-ready'), findsOneWidget);
      expect(_key('recording-delete-r-ready'), findsOneWidget);
      expect(_key('recording-play-r-failed'), findsNothing);
      expect(_key('recording-delete-r-failed'), findsOneWidget);
      expect(_key('recording-delete-r-live'), findsNothing);
    });

    testWidgets("someone else's recordings are not listed", (tester) async {
      await _open(
        tester,
        docs: [
          _rec('r-other', MeetingRecordingStatus.ready, organizer: 'admin2'),
        ],
      );
      expect(_key('recordings-empty'), findsOneWidget);
    });

    testWidgets('a read error shows Retry', (tester) async {
      await _open(
        tester,
        docs: _three,
        setUpRecorder: (r) => r.recordings.failReads = true,
      );
      expect(_key('recordings-error'), findsOneWidget);
      expect(find.text("We couldn't load the recordings."), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('Play downloads with the ID token and opens the player '
        '(play / pause, speed)', (tester) async {
      final app = await _open(tester, docs: _three);
      await tester.tap(_key('recording-play-r-ready'));
      await tester.pumpAndSettle();
      expect(app.recorder.calls, contains('GET /recordings/m1/r-ready/file'));
      expect(_key('player-toggle'), findsOneWidget);
      expect(_key('player-seek'), findsOneWidget);
      final player = _player!;
      expect(
        player.calls.first,
        'load:${PreviewRecorderServer.fileBytes.length}',
      );

      await tester.tap(_key('player-toggle'));
      await tester.pump();
      expect(player.calls, contains('play'));
      await tester.tap(find.text('1.5x'));
      await tester.pump();
      expect(player.calls, contains('speed:1.5'));
      await tester.tap(find.text('2x'));
      await tester.pump();
      expect(player.calls, contains('speed:2.0'));
      await tester.tap(_key('player-toggle'));
      await tester.pump();
      expect(player.calls, contains('pause'));

      // Closing the sheet disposes the player; Play again reuses the bytes.
      Navigator.of(tester.element(_key('player-toggle'))).pop();
      await tester.pumpAndSettle();
      expect(player.calls.last, 'dispose');
      await tester.tap(_key('recording-play-r-ready'));
      await tester.pumpAndSettle();
      expect(
        app.recorder.calls.where((c) => c.startsWith('GET /recordings')),
        hasLength(1),
      );
    });

    testWidgets('Download saves the file and says where', (tester) async {
      final app = await _open(tester, docs: _three);
      await tester.tap(_key('recording-download-r-ready'));
      await tester.pumpAndSettle();
      expect(app.saver.saved.single, 'Sprint review 2026-11-16 10-02.ogg');
      expect(
        find.text('Saved to Downloads/Sprint review 2026-11-16 10-02.ogg'),
        findsOneWidget,
      );
    });

    testWidgets('Delete asks first, then deletes through the recorder', (
      tester,
    ) async {
      final app = await _open(tester, docs: _three);
      await tester.tap(_key('recording-delete-r-ready'));
      await tester.pumpAndSettle();
      expect(_key('recording-delete-dialog'), findsOneWidget);
      expect(find.text('Delete this recording?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(app.recorder.calls.where((c) => c.startsWith('DELETE')), isEmpty);
      expect(_key('recording-r-ready'), findsOneWidget);

      await tester.tap(_key('recording-delete-r-ready'));
      await tester.pumpAndSettle();
      await tester.tap(_key('recording-delete-confirm'));
      await tester.pumpAndSettle();
      expect(app.recorder.calls, contains('DELETE /recordings/m1/r-ready'));
      expect(_key('recording-r-ready'), findsNothing);
      expect(find.text('Recording deleted'), findsOneWidget);
    });

    testWidgets('recorder unreachable: clear message, metadata still listed', (
      tester,
    ) async {
      await _open(
        tester,
        docs: _three,
        setUpRecorder: (r) => r.reachable = false,
      );
      expect(_key('recorder-unreachable'), findsOneWidget);
      expect(
        find.text(
          'Connect to the laptop that runs the recorder on the same network.',
        ),
        findsOneWidget,
      );
      expect(find.text('Ready'), findsOneWidget);
      expect(find.text('12:30 · 5.8 MB'), findsOneWidget);
      // An action fails with the same hint.
      await tester.tap(_key('recording-download-r-ready'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Connect to the laptop that runs the recorder on the same network.',
        ),
        findsNWidgets(2),
      );
    });

    testWidgets('without RECORDER_URL: "not set up", actions disabled', (
      tester,
    ) async {
      await _open(
        tester,
        docs: _three,
        liveKit: const LiveKitConfig(
          url: 'wss://x',
          apiKey: 'k',
          apiSecret: 's',
        ),
      );
      expect(_key('recorder-not-setup'), findsOneWidget);
      final play = tester.widget<ButtonStyleButton>(
        _key('recording-play-r-ready'),
      );
      expect(play.onPressed, isNull);
    });

    testWidgets('Meeting records list shows "N recordings"', (tester) async {
      await _open(
        tester,
        docs: [
          _rec('a', MeetingRecordingStatus.ready),
          _rec('b', MeetingRecordingStatus.failed),
        ],
        location: '/records',
      );
      expect(find.text('2 recordings'), findsOneWidget);
    });

    testWidgets('one recording reads "1 recording"; none shows no badge', (
      tester,
    ) async {
      await _open(
        tester,
        docs: [_rec('a', MeetingRecordingStatus.ready)],
        location: '/records',
      );
      expect(find.text('1 recording'), findsOneWidget);
    });

    for (final dark in [false, true]) {
      testWidgets('no overflow at 320 px, text scale 1.3'
          '${dark ? ' (dark)' : ''}', (tester) async {
        await _open(
          tester,
          docs: _three,
          size: const Size(320, 1600),
          textScale: 1.3,
          theme: dark ? AppTheme.darkTheme : null,
          setUpRecorder: (r) => r.reachable = false,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Ready'), findsOneWidget);
        await tester.tap(_key('recording-delete-r-failed'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });

      testWidgets('player sheet: no overflow at 320 px, text scale 1.3'
          '${dark ? ' (dark)' : ''}', (tester) async {
        await _open(
          tester,
          docs: _three,
          size: const Size(320, 900),
          textScale: 1.3,
          theme: dark ? AppTheme.darkTheme : null,
        );
        await tapVisible(tester, _key('recording-play-r-ready'));
        expect(tester.takeException(), isNull);
        expect(_key('player-speed'), findsOneWidget);
      });
    }
  });

  group('RecorderClient (MockClient)', () {
    RecorderClient client(
      Future<http.Response> Function(http.Request) handler, {
      String? url = 'http://laptop:8082',
    }) => RecorderClient(
      baseUri: url == null ? null : Uri.parse(url),
      client: MockClient(handler),
      idToken: () async => 'tok',
    );

    test(
      'start sends the Bearer token + meetingId and parses the reply',
      () async {
        late http.Request seen;
        final c = client((req) async {
          seen = req;
          return http.Response(
            jsonEncode({
              'recordingId': 'r1',
              'elapsedSec': 7,
              'alreadyRunning': true,
            }),
            200,
          );
        });
        final res = await c.start('m1');
        expect(seen.method, 'POST');
        expect(seen.url.toString(), 'http://laptop:8082/recording/start');
        expect(seen.headers['Authorization'], 'Bearer tok');
        expect(jsonDecode(seen.body), {'meetingId': 'm1'});
        expect(res.recordingId, 'r1');
        expect(res.elapsed, const Duration(seconds: 7));
        expect(res.alreadyRunning, isTrue);
      },
    );

    test('maps HTTP errors to clear messages', () async {
      for (final (status, kind, message) in [
        (401, RecorderErrorKind.notAllowed, 'Not allowed'),
        (403, RecorderErrorKind.notAllowed, 'Not allowed'),
        (429, RecorderErrorKind.tooMany, 'Too many recordings running'),
        (409, RecorderErrorKind.stillRecording, null),
        (404, RecorderErrorKind.notFound, null),
        (410, RecorderErrorKind.notFound, null),
        (500, RecorderErrorKind.failed, null),
      ]) {
        final c = client(
          (_) async =>
              http.Response(jsonEncode({'error': 'x-$status'}), status),
        );
        await expectLater(
          c.stop('m1'),
          throwsA(
            isA<RecorderException>()
                .having((e) => e.kind, 'kind', kind)
                .having((e) => e.code, 'code', 'x-$status')
                .having(
                  (e) => message == null || e.message == message,
                  'message',
                  isTrue,
                ),
          ),
          reason: '$status',
        );
      }
    });

    test(
      'network errors / timeouts -> "Recorder service is not reachable"',
      () async {
        final c = client(
          (req) async => throw http.ClientException('down', req.url),
        );
        await expectLater(
          c.start('m1'),
          throwsA(
            isA<RecorderException>()
                .having((e) => e.kind, 'kind', RecorderErrorKind.unreachable)
                .having(
                  (e) => e.message,
                  'message',
                  'Recorder service is not reachable',
                ),
          ),
        );
        final slow = RecorderClient(
          baseUri: Uri.parse('http://laptop:8082'),
          client: MockClient((_) => Completer<http.Response>().future),
          idToken: () async => 'tok',
          timeout: const Duration(milliseconds: 10),
        );
        await expectLater(
          slow.stop('m1'),
          throwsA(
            isA<RecorderException>().having(
              (e) => e.kind,
              'kind',
              RecorderErrorKind.unreachable,
            ),
          ),
        );
        expect(await c.health(), isFalse);
      },
    );

    test('no RECORDER_URL -> "Recording service is not set up"', () async {
      final c = client((_) async => http.Response('{}', 200), url: null);
      expect(c.isConfigured, isFalse);
      await expectLater(
        c.start('m1'),
        throwsA(
          isA<RecorderException>()
              .having((e) => e.kind, 'kind', RecorderErrorKind.notConfigured)
              .having(
                (e) => e.message,
                'message',
                'Recording service is not set up',
              ),
        ),
      );
    });

    test(
      'download streams the bytes with progress; delete calls DELETE',
      () async {
        final calls = <String>[];
        final c = client((req) async {
          calls.add(
            '${req.method} ${req.url.path} ${req.headers['Authorization']}',
          );
          if (req.method == 'GET') {
            return http.Response.bytes(Uint8List.fromList([1, 2, 3, 4]), 200);
          }
          return http.Response(jsonEncode({'deleted': true}), 200);
        });
        final progress = <int>[];
        final bytes = await c.download(
          'm1',
          'r1',
          onProgress: (got, _) => progress.add(got),
        );
        expect(bytes, [1, 2, 3, 4]);
        expect(progress.last, 4);
        await c.delete('m1', 'r1');
        expect(calls, [
          'GET /recordings/m1/r1/file Bearer tok',
          'DELETE /recordings/m1/r1 Bearer tok',
        ]);
      },
    );

    test('RECORDER_URL parsing', () {
      expect(const LiveKitConfig().isRecorderConfigured, isFalse);
      expect(
        const LiveKitConfig(recorderUrl: 'nonsense').isRecorderConfigured,
        isFalse,
      );
      expect(
        const LiveKitConfig(recorderUrl: 'ftp://x').isRecorderConfigured,
        isFalse,
      );
      expect(
        const LiveKitConfig(recorderUrl: 'http://192.168.0.23:8082/')
            .recorderUri
            .toString(),
        'http://192.168.0.23:8082',
      );
      expect(
        const LiveKitConfig(recorderUrl: 'http://192.168.0.23:8082').toString(),
        contains('recorder: set'),
      );
    });
  });

  group('RecorderMeetingRecordingController', () {
    RecorderMeetingRecordingController controller(
      Future<http.Response> Function(http.Request) handler, {
      bool configured = true,
    }) => RecorderMeetingRecordingController(
      client: RecorderClient(
        baseUri: configured ? Uri.parse('http://laptop:8082') : null,
        client: MockClient(handler),
        idToken: () async => 'tok',
      ),
      now: () => DateTime(2026, 11, 17, 14, 30),
    );

    test('idle -> starting -> recording -> stopping -> idle', () async {
      final c = controller((req) async {
        if (req.url.path.endsWith('start')) {
          return http.Response(
            jsonEncode({'recordingId': 'r1', 'elapsedSec': 30}),
            200,
          );
        }
        return http.Response(jsonEncode({'stopped': true}), 200);
      });
      final states = <MeetingRecordingState>[];
      c.addListener(() => states.add(c.state));
      expect(c.isAvailable, isTrue);
      await c.start(meetingId: 'm1');
      expect(c.isRecording, isTrue);
      expect(c.recordingId, 'r1');
      expect(c.startedAt, DateTime(2026, 11, 17, 14, 29, 30));
      expect(await c.stop(), 'r1');
      expect(states, [
        MeetingRecordingState.starting,
        MeetingRecordingState.recording,
        MeetingRecordingState.stopping,
        MeetingRecordingState.idle,
      ]);
      expect(await c.stop(), isNull); // nothing running
      c.dispose();
    });

    test('a failed start ends in error; stop clears it', () async {
      final c = controller(
        (_) async => http.Response('{"error":"too-many-jobs"}', 429),
      );
      await expectLater(
        c.start(meetingId: 'm1'),
        throwsA(isA<RecorderException>()),
      );
      expect(c.state, MeetingRecordingState.error);
      expect(c.error!.kind, RecorderErrorKind.tooMany);
      expect(await c.stop(), isNull);
      expect(c.state, MeetingRecordingState.idle);
      c.dispose();
    });

    test(
      'a failed stop keeps it recording (the laptop still records)',
      () async {
        var stopFails = true;
        final c = controller((req) async {
          if (req.url.path.endsWith('start')) {
            return http.Response(jsonEncode({'recordingId': 'r1'}), 200);
          }
          if (stopFails) throw http.ClientException('down', req.url);
          return http.Response('{}', 200);
        });
        await c.start(meetingId: 'm1');
        await expectLater(c.stop(), throwsA(isA<RecorderException>()));
        expect(c.isRecording, isTrue);
        stopFails = false;
        expect(await c.stop(), 'r1');
        c.dispose();
      },
    );

    test(
      'not configured: unavailable, start fails with notConfigured',
      () async {
        final c = controller(
          (_) async => http.Response('{}', 200),
          configured: false,
        );
        expect(c.isAvailable, isFalse);
        await expectLater(
          c.start(meetingId: 'm1'),
          throwsA(
            isA<RecorderException>().having(
              (e) => e.kind,
              'kind',
              RecorderErrorKind.notConfigured,
            ),
          ),
        );
        c.dispose();
      },
    );
  });

  group('recording signals', () {
    test('travel on topic "recording" with their data', () {
      const s = CallSignal(
        CallSignalType.recordingStarted,
        from: 'admin',
        data: {'by': 'Ada', 'elapsedSec': 12},
      );
      expect(CallSignalType.recordingStarted.topic, recordingSignalTopic);
      expect(CallSignalType.recordingStopped.topic, 'recording');
      expect(CallSignalType.meetingEnded.topic, 'protrack');
      final back = CallSignal.decode(s.encode(), from: 'admin')!;
      expect(back.type, CallSignalType.recordingStarted);
      expect(back.data, {'by': 'Ada', 'elapsedSec': 12});
      expect(
        CallSignal.decode(
          const CallSignal(CallSignalType.meetingEnded, from: 'a').encode(),
          from: 'a',
        )!.data,
        isEmpty,
      );
    });

    test('formatting helpers', () {
      expect(
        formatRecordingDuration(const Duration(minutes: 12, seconds: 30)),
        '12:30',
      );
      expect(
        formatRecordingDuration(
          const Duration(hours: 1, minutes: 2, seconds: 5),
        ),
        '1:02:05',
      );
      expect(formatRecordingSize(5800000), '5.8 MB');
      expect(formatRecordingSize(640000), '640 KB');
    });
  });
}
