import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_meeting_repository.dart';
import 'package:team_project_manager/features/meetings/application/meeting_call_providers.dart';
import 'package:team_project_manager/features/meetings/application/meeting_join.dart';
import 'package:team_project_manager/features/meetings/data/livekit_config.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_room_controller.dart';
import 'package:team_project_manager/features/meetings/data/meeting_token_provider.dart';

import '../support/project_fixtures.dart';
import 'meeting_test_harness.dart';

// Dummy test keys only: never real LiveKit credentials.
const _key = 'APItestkey';
const _secret = 'test-secret-that-is-long-enough-for-hs256';

void main() {
  group('join window', () {
    // Starts 15:00, ends 16:00.
    final m = testMeeting(inApp: true);
    MeetingJoinStatus at(
      int h,
      int min, {
      Meeting? meeting,
      String uid = 'member1',
    }) => meetingJoinStatus(
      meeting ?? m,
      uid,
      now: DateTime(2026, 11, 17, h, min),
    );

    test('closed until 10 minutes before the start', () {
      expect(at(14, 49), MeetingJoinStatus.tooEarly);
      expect(at(14, 49).reason, 'Opens 10 minutes before the start');
      expect(at(14, 50), MeetingJoinStatus.open);
    });

    test('open during the meeting and 30 minutes after its end', () {
      expect(at(15, 0), MeetingJoinStatus.open);
      expect(at(15, 59), MeetingJoinStatus.open);
      expect(at(16, 30), MeetingJoinStatus.open);
    });

    test('closed after end + 30 minutes', () {
      expect(at(16, 31), MeetingJoinStatus.ended);
      expect(at(16, 31).reason, 'Meeting ended');
    });

    test('old cancelled docs never open (shown as gone)', () {
      final cancelled = testMeeting(
        inApp: true,
        status: MeetingStatus.cancelled,
      );
      expect(at(15, 10, meeting: cancelled), MeetingJoinStatus.gone);
    });

    test('external meetings have no in-app call', () {
      expect(
        at(15, 10, meeting: testMeeting(link: 'https://x.example')),
        MeetingJoinStatus.notInApp,
      );
    });

    test('only the organizer and participants may join', () {
      expect(mayJoinMeeting(m, 'admin'), isTrue);
      expect(mayJoinMeeting(m, 'member1'), isTrue);
      expect(mayJoinMeeting(m, 'stranger'), isFalse);
      expect(mayJoinMeeting(m, ''), isFalse);
      expect(at(15, 10, uid: 'admin'), MeetingJoinStatus.open);
      expect(at(15, 10, uid: 'stranger'), MeetingJoinStatus.notInvited);
    });

    test('the room name is the meeting id', () {
      expect(meetingRoomName(testMeeting(id: 'abc123', inApp: true)), 'abc123');
    });
  });

  group('DevLocalTokenProvider', () {
    setUp(DevLocalTokenProvider.resetWarning);

    test('signs identity, name, room grants and a 2 hour ttl', () async {
      final issued = DateTime.utc(2026, 11, 17, 14, 30);
      final token = await DevLocalTokenProvider(
        apiKey: _key,
        apiSecret: _secret,
        clock: () => issued,
      ).tokenFor(roomName: 'mt1', identity: 'member1', displayName: 'Mo');

      // Verifies the HS256 signature with the same (dummy) secret.
      final jwt = JWT.verify(
        token,
        SecretKey(_secret),
        checkExpiresIn: false,
        checkNotBefore: false,
      );
      final claims = jwt.payload as Map<String, dynamic>;
      final iat = issued.millisecondsSinceEpoch ~/ 1000;
      expect(claims['iss'], _key);
      expect(claims['sub'], 'member1');
      expect(claims['name'], 'Mo');
      expect(claims['nbf'], iat);
      expect(claims['exp'], iat + const Duration(hours: 2).inSeconds);
      expect(claims['video'], {
        'roomJoin': true,
        'room': 'mt1',
        'canPublish': true,
        'canSubscribe': true,
        'canPublishData': true,
      });
    });

    test('a token signed with another secret does not verify', () async {
      final token = await DevLocalTokenProvider(
        apiKey: _key,
        apiSecret: _secret,
      ).tokenFor(roomName: 'mt1', identity: 'u', displayName: 'U');
      expect(
        () => JWT.verify(token, SecretKey('another-secret-another-secret')),
        throwsA(isA<JWTException>()),
      );
    });

    test('warns once that the secret is inside the app', () async {
      final provider = DevLocalTokenProvider(apiKey: _key, apiSecret: _secret);
      expect(DevLocalTokenProvider.warned, isFalse);
      await provider.tokenFor(roomName: 'a', identity: 'u', displayName: 'U');
      expect(DevLocalTokenProvider.warned, isTrue);
    });
  });

  group('config', () {
    test('missing settings mean "not configured"', () {
      expect(const LiveKitConfig().isConfigured, isFalse);
      expect(const LiveKitConfig(url: 'wss://x').isConfigured, isFalse);
      expect(
        const LiveKitConfig(apiKey: 'k', apiSecret: 's').isConfigured,
        isFalse,
      );
      expect(
        const LiveKitConfig(url: 'wss://x', apiKey: 'k').isConfigured,
        isFalse,
      );
      expect(
        const LiveKitConfig(
          url: 'wss://x',
          apiKey: 'k',
          apiSecret: 's',
        ).isConfigured,
        isTrue,
      );
      // A token server needs no key or secret in the app.
      expect(
        const LiveKitConfig(
          url: 'wss://x',
          tokenUrl: 'https://t.example/token',
        ).isConfigured,
        isTrue,
      );
    });

    test('the test build has no LiveKit defines', () {
      // `flutter test` runs without --dart-define-from-file.
      expect(const LiveKitConfig.fromEnvironment().isConfigured, isFalse);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(meetingsConfiguredProvider), isFalse);
    });

    test('toString never prints the key or secret', () {
      const config = LiveKitConfig(
        url: 'wss://x',
        apiKey: 'visible-key',
        apiSecret: 'visible-secret',
      );
      expect(config.toString(), isNot(contains('visible-key')));
      expect(config.toString(), isNot(contains('visible-secret')));
    });

    test('picks the token server when LIVEKIT_TOKEN_URL is set', () {
      ProviderContainer withConfig(LiveKitConfig c) {
        final container = ProviderContainer(
          overrides: [liveKitConfigProvider.overrideWithValue(c)],
        );
        addTearDown(container.dispose);
        return container;
      }

      expect(
        withConfig(
          const LiveKitConfig(url: 'wss://x', apiKey: 'k', apiSecret: 's'),
        ).read(meetingTokenProvider),
        isA<DevLocalTokenProvider>(),
      );
      expect(
        withConfig(
          const LiveKitConfig(url: 'wss://x', tokenUrl: 'https://t/token'),
        ).read(meetingTokenProvider),
        isA<HttpTokenProvider>(),
      );
    });
  });

  group('data model', () {
    test('inApp and startedAt are read, older meetings are external', () {
      final base = {
        'title': 'T',
        'projectId': 'p',
        'organizerId': 'a',
        'startAt': Timestamp.fromDate(DateTime(2026, 11, 17, 15)),
        'endAt': Timestamp.fromDate(DateTime(2026, 11, 17, 16)),
        'participantIds': ['a', 'b'],
        'status': 'scheduled',
      };
      final old = Meeting.fromMap('m', base);
      expect(old.inApp, isFalse);
      expect(old.startedAt, isNull);
      final started = DateTime(2026, 11, 17, 15, 2);
      final live = Meeting.fromMap('m', {
        ...base,
        'inApp': true,
        'startedAt': Timestamp.fromDate(started),
      });
      expect(live.inApp, isTrue);
      expect(live.startedAt, started);
    });

    test('create writes inApp; edits never do; in-app has no link', () {
      final draft = MeetingDraft(
        title: 'T',
        projectId: 'p',
        startAt: DateTime(2026, 11, 17, 15),
        endAt: DateTime(2026, 11, 17, 16),
        participantIds: const ['b'],
        link: 'https://meet.example.com/x',
        inApp: true,
      );
      final create = draft.toMap(organizerUid: 'a');
      expect(create['inApp'], isTrue);
      expect(create.containsKey('link'), isFalse);
      final update = draft.toMap(organizerUid: 'a', forUpdate: true);
      expect(update.containsKey('inApp'), isFalse);
      expect(update['link'], isA<FieldValue>());

      final external = MeetingDraft(
        title: 'T',
        projectId: 'p',
        startAt: DateTime(2026, 11, 17, 15),
        endAt: DateTime(2026, 11, 17, 16),
        participantIds: const ['b'],
        link: 'https://meet.example.com/x',
      ).toMap(organizerUid: 'a');
      expect(external['inApp'], isFalse);
      expect(external['link'], 'https://meet.example.com/x');
    });

    test('the fake repository sets startedAt once, organizer only', () async {
      var me = 'member1';
      final repo = PreviewMeetingRepository(
        projectOf: (_) => testProject(),
        currentUid: () => me,
        meetings: [
          testMeeting(inApp: true),
          testMeeting(id: 'ext'),
        ],
      );
      await expectLater(
        repo.markStarted('mt1', hostName: 'Ada Admin'),
        throwsA(isA<PreviewPermissionDenied>()),
      );
      me = 'admin';
      await repo.markStarted('mt1', hostName: 'Ada Admin');
      final first = repo.meetings['mt1']!.startedAt;
      expect(first, isNotNull);
      await repo.markStarted('mt1', hostName: 'Ada Admin');
      expect(repo.meetings['mt1']!.startedAt, first);
      // External meetings are never "started".
      await repo.markStarted('ext', hostName: 'Ada Admin');
      expect(repo.meetings['ext']!.startedAt, isNull);
    });
  });

  group('call signals', () {
    test('round-trip and ignore anything else', () {
      const s = CallSignal(CallSignalType.meetingEnded, from: 'admin');
      final back = CallSignal.decode(s.encode(), from: 'admin');
      expect(back?.type, CallSignalType.meetingEnded);
      expect(back?.from, 'admin');
      expect(
        CallSignal.decode('{"type":"hello"}'.codeUnits, from: 'x'),
        isNull,
      );
      expect(CallSignal.decode('not json'.codeUnits, from: 'x'), isNull);
      expect(
        CallSignal.decode('{"type":"mute-request"}'.codeUnits, from: 'x')?.type,
        CallSignalType.muteRequest,
      );
    });
  });
}
