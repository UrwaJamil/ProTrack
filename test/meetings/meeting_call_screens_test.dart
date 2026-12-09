import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/dev_preview/fakes/fake_meeting_room_controller.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/meetings/data/livekit_config.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_room_controller.dart';
import 'package:team_project_manager/features/meetings/presentation/widgets/call_grid.dart';

import '../support/project_fixtures.dart';
import 'meeting_test_harness.dart';

// "Now" is Tue 17 Nov 2026, 14:30 (meeting_test_harness.dart).

/// In-app, 14:35–15:35: the join window is open.
Meeting _live({
  String organizer = 'admin',
  List<String> invited = const ['member1'],
}) => testMeeting(
  inApp: true,
  start: DateTime(2026, 11, 17, 14, 35),
  organizer: organizer,
  invited: invited,
);

/// Three or more people so grids and the participants sheet have content.
final _project = testProject(
  members: {
    'admin': UserRole.leader,
    'member1': UserRole.member,
    'member2': UserRole.member,
    'admin2': UserRole.leader,
  },
);

CallParticipant _remote(String id, {bool mic = true, bool camera = false}) =>
    CallParticipant(
      identity: id,
      name: 'Person $id',
      micOn: mic,
      cameraOn: camera,
      video: camera ? 'v' : null,
    );

Future<void> _joinNow(WidgetTester tester) async {
  await tapVisible(tester, find.byKey(const ValueKey('call-join-now')));
}

void main() {
  group('Join / Start buttons', () {
    testWidgets('a participant sees Join on detail and it opens the lobby', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meetings/mt1',
        meetings: [_live()],
      );
      final join = find.byKey(const ValueKey('meeting-join-button'));
      expect(
        find.descendant(of: join, matching: find.text('Join')),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(join).onPressed, isNotNull);
      // In-app meetings: no link to copy.
      expect(find.text('Copy link'), findsNothing);
      expect(find.text('Video call in ProTrack'), findsOneWidget);
      await tapVisible(tester, join);
      expect(find.text('Ready to join?'), findsOneWidget);
    });

    testWidgets('the organizer sees Start meeting', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/mt1',
        meetings: [_live()],
      );
      final join = find.byKey(const ValueKey('meeting-join-button'));
      expect(
        find.descendant(of: join, matching: find.text('Start meeting')),
        findsOneWidget,
      );
      await tapVisible(tester, join);
      expect(find.text('Ready to start?'), findsOneWidget);
    });

    testWidgets('too early: disabled with the reason', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meetings/mt1',
        // 15:00: opens at 14:50.
        meetings: [testMeeting(inApp: true)],
      );
      final join = find.byKey(const ValueKey('meeting-join-button'));
      expect(tester.widget<FilledButton>(join).onPressed, isNull);
      expect(find.text('Opens 10 minutes before the start'), findsOneWidget);
    });

    testWidgets('ended (after end + 30 min): no button, "Meeting ended"', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meetings/mt1',
        // 12:00–13:00; closed since 13:30.
        meetings: [testMeeting(inApp: true, start: DateTime(2026, 11, 17, 12))],
      );
      expect(find.byKey(const ValueKey('meeting-join-button')), findsNothing);
      expect(find.text('Meeting ended'), findsOneWidget);
    });

    testWidgets(
      'an old cancelled in-app meeting is hidden like a deleted one',
      (tester) async {
        await pumpMeetings(
          tester,
          uid: 'member1',
          location: '/member/meetings/mt1',
          meetings: [
            testMeeting(
              inApp: true,
              start: DateTime(2026, 11, 17, 14, 35),
              status: MeetingStatus.cancelled,
            ),
          ],
        );
        expect(find.text('This meeting no longer exists'), findsOneWidget);
        expect(find.byKey(const ValueKey('meeting-join-button')), findsNothing);
        // No Cancelled badge or join hint.
        expect(find.text('Cancelled'), findsNothing);
        expect(find.text('Meeting cancelled'), findsNothing);
      },
    );

    testWidgets('external meetings keep Copy link and have no Join', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meetings/mt1',
        meetings: [
          testMeeting(
            start: DateTime(2026, 11, 17, 14, 35),
            link: 'https://meet.example.com/x',
          ),
        ],
      );
      expect(find.byKey(const ValueKey('meeting-join-button')), findsNothing);
      expect(find.text('Copy link'), findsOneWidget);
    });

    testWidgets('not configured: disabled with a clear message', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meetings/mt1',
        meetings: [_live()],
        liveKit: const LiveKitConfig(),
      );
      final join = find.byKey(const ValueKey('meeting-join-button'));
      expect(tester.widget<FilledButton>(join).onPressed, isNull);
      expect(find.text(meetingsNotConfiguredMessage), findsOneWidget);
    });

    testWidgets('not configured: the call route says so too', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/meeting/mt1/call',
        meetings: [_live()],
        liveKit: const LiveKitConfig(),
      );
      expect(find.text(meetingsNotConfiguredMessage), findsOneWidget);
      expect(find.text('Ready to join?'), findsNothing);
    });

    testWidgets('the Meet list: Join on in-app cards only', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meet',
        meetings: [
          _live(),
          testMeeting(
            id: 'ext',
            title: 'External sync',
            start: DateTime(2026, 11, 17, 16),
            link: 'https://meet.example.com/x',
          ),
        ],
      );
      expect(find.text('External sync'), findsOneWidget);
      expect(find.byKey(const ValueKey('meeting-join-button')), findsOneWidget);
      expect(find.text('In ProTrack'), findsOneWidget);
      final join = find.byKey(const ValueKey('meeting-join-button'));
      await tapVisible(tester, join);
      expect(find.text('Ready to join?'), findsOneWidget);
    });

    testWidgets(
      'the Meet list: Start meeting for the host, disabled when early',
      (tester) async {
        await pumpMeetings(
          tester,
          uid: 'admin',
          location: '/leader/meet',
          meetings: [testMeeting(inApp: true)],
        );
        final join = find.byKey(const ValueKey('meeting-join-button'));
        expect(
          find.descendant(of: join, matching: find.text('Start meeting')),
          findsOneWidget,
        );
        expect(tester.widget<FilledButton>(join).onPressed, isNull);
        expect(find.text('Opens 10 minutes before the start'), findsOneWidget);
      },
    );

    testWidgets('a call link for someone not invited is refused', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'member2',
        location: '/meeting/mt1/call',
        meetings: [_live()],
        projects: [_project],
      );
      // The (fake) rules refuse the read, like Firestore would.
      expect(find.text('Ready to join?'), findsNothing);
      expect(find.textContaining("couldn't load this meeting"), findsOneWidget);
    });
  });

  group('Start instant meeting', () {
    testWidgets('creates an in-app meeting, notifies, opens the call as host', (
      tester,
    ) async {
      final room = FakeMeetingRoomController();
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meet',
        room: () => room,
      );
      await tapVisible(tester, find.byKey(const ValueKey('meet-new')));
      await tapVisible(
        tester,
        find.byKey(const ValueKey('meet-start-instant')),
      );
      expect(find.text('Start instant meeting'), findsOneWidget);

      // At least one participant.
      await tapVisible(tester, find.text('Start now'));
      expect(find.text('Select at least one participant'), findsOneWidget);
      expect(app.repo.meetings, isEmpty);

      await tapVisible(tester, find.text('Mo Member'));
      await tapVisible(tester, find.text('Start now'));

      final m = app.repo.meetings.values.single;
      expect(m.inApp, isTrue);
      expect(m.title, 'Instant meeting');
      expect(m.link, isNull);
      expect(m.participantIds, ['admin', 'member1']);
      expect(m.startAt, DateTime(2026, 11, 17, 14, 30));
      expect(m.endAt, DateTime(2026, 11, 17, 15, 30));
      expect(
        app.notices.docs.keys,
        contains('meeting_scheduled_${m.id}_member1'),
      );
      // Straight into the call screen, as host.
      expect(find.text('Ready to start?'), findsOneWidget);
      expect(app.router.state.matchedLocation, '/meeting/${m.id}/call');
    });

    testWidgets('a custom title is kept', (tester) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/instant',
      );
      await tester.enterText(
        find.byKey(const ValueKey('instant-title')),
        'Quick sync',
      );
      await tapVisible(tester, find.text('Mo Member'));
      await tapVisible(tester, find.text('Start now'));
      expect(app.repo.meetings.values.single.title, 'Quick sync');
    });

    testWidgets('not configured: a message instead of the form', (
      tester,
    ) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meet',
        liveKit: const LiveKitConfig(),
      );
      await tapVisible(tester, find.byKey(const ValueKey('meet-new')));
      await tapVisible(
        tester,
        find.byKey(const ValueKey('meet-start-instant')),
      );
      expect(find.text(meetingsNotConfiguredMessage), findsOneWidget);
      expect(find.text('Start now'), findsNothing);
      expect(app.repo.meetings, isEmpty);
    });

    testWidgets('Members have no instant meeting button', (tester) async {
      await pumpMeetings(tester, uid: 'member1', location: '/member/meet');
      expect(find.byKey(const ValueKey('meet-new')), findsNothing);
    });
  });

  group('Schedule form: meeting type', () {
    testWidgets('In ProTrack by default (no link); External shows the link', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/new',
      );
      expect(find.text('Meeting type'), findsOneWidget);
      expect(find.text('Meeting link (optional)'), findsNothing);
      await tapVisible(tester, find.text('External link'));
      expect(find.text('Meeting link (optional)'), findsOneWidget);
      await tapVisible(tester, find.text('In ProTrack'));
      expect(find.text('Meeting link (optional)'), findsNothing);
    });

    testWidgets('editing: the type is fixed', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/mt1/edit',
        meetings: [_live()],
      );
      expect(
        find.text("The meeting type can't change once scheduled."),
        findsOneWidget,
      );
      await tapVisible(tester, find.text('External link'));
      // Still in-app: no link field appears.
      expect(find.text('Meeting link (optional)'), findsNothing);
    });
  });

  group('Lobby', () {
    testWidgets('camera preview, mic and camera toggles, Cancel', (
      tester,
    ) async {
      final room = FakeMeetingRoomController();
      final app = await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/meeting/mt1/call',
        meetings: [_live()],
        room: () => room,
      );
      // The camera preview starts on.
      expect(room.calls, contains('preview-camera:true'));
      expect(find.byKey(const ValueKey('fake-preview-video')), findsOneWidget);

      await tapVisible(tester, find.byKey(const ValueKey('lobby-camera')));
      expect(room.cameraEnabled, isFalse);
      expect(find.byKey(const ValueKey('fake-preview-video')), findsNothing);

      await tapVisible(tester, find.byKey(const ValueKey('lobby-mic')));
      expect(room.micEnabled, isFalse);
      expect(
        room.calls,
        containsAll(['preview-camera:false', 'preview-mic:false']),
      );

      await tapVisible(tester, find.byKey(const ValueKey('call-cancel')));
      expect(app.router.state.matchedLocation, '/');
      expect(room.hasLeft, isTrue);
    });

    testWidgets('a refused camera shows a friendly message', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/meeting/mt1/call',
        meetings: [_live()],
        room: () => FakeMeetingRoomController(denyCamera: true),
      );
      expect(
        find.textContaining('Camera or microphone access was denied'),
        findsOneWidget,
      );
      // Joining is still possible (audio only).
      await _joinNow(tester);
      expect(find.byKey(const ValueKey('call-leave')), findsOneWidget);
    });

    testWidgets('Join now connects with the token for this room and person', (
      tester,
    ) async {
      final room = FakeMeetingRoomController();
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/meeting/mt1/call',
        meetings: [_live()],
        room: () => room,
      );
      await tester.enterText(
        find.byKey(const ValueKey('call-display-name')),
        'Mo M.',
      );
      await _joinNow(tester);
      expect(room.connectedUrl, testLiveKitConfig.url);
      expect(room.connectedToken, 'token:mt1:member1');
      expect(room.participants.first.name, 'Mo M.');
      // Alone: your own tile fills the grid.
      expect(find.byKey(const ValueKey('call-grid-1')), findsOneWidget);
      // A participant in before the host: the call waits for the host.
      expect(find.text('Waiting for the host to start'), findsOneWidget);
    });

    testWidgets('a failed connection shows the error with Retry', (
      tester,
    ) async {
      final room = FakeMeetingRoomController(failConnect: true);
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/meeting/mt1/call',
        meetings: [_live()],
        room: () => room,
      );
      await _joinNow(tester);
      expect(find.textContaining("couldn't connect"), findsOneWidget);
      room.failConnect = false;
      await tapVisible(tester, find.text('Retry'));
      expect(find.byKey(const ValueKey('call-leave')), findsOneWidget);
    });
  });

  group('In the call', () {
    testWidgets('recording was removed: the host gets no Record button, '
        'chip or notice', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/meeting/mt1/call',
        meetings: [_live()],
      );
      expect(find.textContaining('Record'), findsNothing);
      await _joinNow(tester);
      expect(find.byKey(const ValueKey('call-leave')), findsOneWidget);
      expect(find.byKey(const ValueKey('call-record')), findsNothing);
      expect(find.byTooltip('Record'), findsNothing);
      expect(find.byTooltip('Stop recording'), findsNothing);
      expect(find.textContaining('Record'), findsNothing);
      expect(find.textContaining('recording'), findsNothing);
    });

    Future<FakeMeetingRoomController> joined(
      WidgetTester tester, {
      required String uid,
      List<CallParticipant> others = const [],
      Size size = const Size(390, 800),
      Meeting? meeting,
    }) async {
      final room = FakeMeetingRoomController(others: others);
      await pumpMeetings(
        tester,
        uid: uid,
        location: '/meeting/mt1/call',
        meetings: [
          meeting ?? _live(invited: const ['member1', 'member2']),
        ],
        projects: [_project],
        room: () => room,
        size: size,
      );
      await _joinNow(tester);
      return room;
    }

    testWidgets('grid sizes: 1, 2, 2×2, scrolling', (tester) async {
      final room = await joined(tester, uid: 'member1', others: [_remote('a')]);
      // One other person: their tile fills the grid, me in the self-view.
      expect(find.byKey(const ValueKey('call-grid-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('call-self-view')), findsOneWidget);

      room.addRemote(_remote('b'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('call-grid-2')), findsOneWidget);

      room.addRemote(_remote('c'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('call-grid-4')), findsOneWidget);
      room.addRemote(_remote('d'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('call-grid-4')), findsOneWidget);

      room.addRemote(_remote('e'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('call-grid-scroll')), findsOneWidget);
    });

    testWidgets('tiles: video or avatar, muted icon, speaking border', (
      tester,
    ) async {
      await joined(
        tester,
        uid: 'member1',
        others: [
          _remote('a', camera: true),
          const CallParticipant(identity: 'b', name: 'Bea', speaking: true),
        ],
      );
      expect(find.byKey(const ValueKey('fake-video-a')), findsOneWidget);
      final bea = find.byKey(const ValueKey('call-tile-b'));
      expect(
        find.descendant(
          of: bea,
          matching: find.byKey(const ValueKey('call-tile-muted')),
        ),
        findsOneWidget,
      );
      final box = tester.widget<Container>(bea).decoration! as BoxDecoration;
      expect((box.border! as Border).top.width, 3);
      expect(find.byType(ParticipantTile), findsNWidgets(3));
    });

    testWidgets('controls: mic, camera, switch camera, no screen share here', (
      tester,
    ) async {
      final room = await joined(tester, uid: 'member1');
      await tapVisible(tester, find.byKey(const ValueKey('call-mic')));
      await tapVisible(tester, find.byKey(const ValueKey('call-camera')));
      await tapVisible(
        tester,
        find.byKey(const ValueKey('call-switch-camera')),
      );
      expect(room.calls, containsAllInOrder(['mic:false', 'camera:false']));
      // Camera off now: switching is disabled, so no call.
      expect(room.calls, isNot(contains('switch-camera')));
      await tapVisible(tester, find.byKey(const ValueKey('call-camera')));
      await tapVisible(
        tester,
        find.byKey(const ValueKey('call-switch-camera')),
      );
      expect(room.calls, contains('switch-camera'));
      expect(find.byKey(const ValueKey('call-screen-share')), findsNothing);
    });

    testWidgets('the host sees End meeting for everyone; it ends the call', (
      tester,
    ) async {
      final room = await joined(
        tester,
        uid: 'admin',
        others: [_remote('member1')],
      );
      await tapVisible(tester, find.byKey(const ValueKey('call-leave')));
      expect(find.text('End meeting for everyone'), findsOneWidget);
      await tapVisible(tester, find.text('End meeting for everyone'));
      expect(room.calls, containsAllInOrder(['signal:meeting-ended', 'leave']));
      expect(find.byKey(const ValueKey('call-leave')), findsNothing);
    });

    testWidgets('the host joining stamps startedAt once', (tester) async {
      final room = FakeMeetingRoomController();
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/meeting/mt1/call',
        meetings: [_live()],
        room: () => room,
      );
      expect(app.repo.meetings['mt1']!.startedAt, isNull);
      await _joinNow(tester);
      expect(app.repo.meetings['mt1']!.startedAt, isNotNull);
    });

    testWidgets('a Member just leaves: no End meeting for everyone', (
      tester,
    ) async {
      final room = await joined(
        tester,
        uid: 'member1',
        others: [_remote('admin')],
      );
      await tapVisible(tester, find.byKey(const ValueKey('call-leave')));
      expect(find.text('End meeting for everyone'), findsNothing);
      expect(room.calls, contains('leave'));
      expect(room.calls, isNot(contains('signal:meeting-ended')));
    });

    testWidgets(
      'meeting-ended from the host ends the call; others are ignored',
      (tester) async {
        final room = await joined(
          tester,
          uid: 'member1',
          others: [_remote('admin')],
        );
        room.emitSignal(
          const CallSignal(CallSignalType.meetingEnded, from: 'member2'),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('call-leave')), findsOneWidget);

        room.emitSignal(
          const CallSignal(CallSignalType.meetingEnded, from: 'admin'),
        );
        await tester.pumpAndSettle();
        expect(room.hasLeft, isTrue);
        // Back on the screen underneath, saying why.
        expect(find.byKey(const ValueKey('call-leave')), findsNothing);
        expect(find.text('The host ended this meeting'), findsOneWidget);
        expect(find.text('Home'), findsOneWidget);
      },
    );

    testWidgets('a mute request from the host mutes me', (tester) async {
      final room = await joined(
        tester,
        uid: 'member1',
        others: [_remote('admin')],
      );
      expect(room.micEnabled, isTrue);
      room.emitSignal(
        const CallSignal(CallSignalType.muteRequest, from: 'admin'),
      );
      await tester.pumpAndSettle();
      expect(room.micEnabled, isFalse);
      expect(find.text('The host asked you to mute'), findsOneWidget);
    });

    testWidgets(
      'participants sheet: roles, Host, and Ask to mute (host only)',
      (tester) async {
        final room = await joined(
          tester,
          uid: 'admin',
          others: [_remote('member1'), _remote('member2', mic: false)],
        );
        await tapVisible(
          tester,
          find.byKey(const ValueKey('call-participants')),
        );
        expect(
          find.byKey(const ValueKey('call-participants-sheet')),
          findsOneWidget,
        );
        expect(find.text('Participants (3)'), findsOneWidget);
        expect(find.text('Host'), findsOneWidget);
        expect(find.text('Admin'), findsOneWidget);
        expect(find.text('Member'), findsNWidgets(2));
        // Only people with the mic on can be asked to mute.
        expect(
          find.byKey(const ValueKey('call-mute-request-member2')),
          findsNothing,
        );
        await tapVisible(
          tester,
          find.byKey(const ValueKey('call-mute-request-member1')),
        );
        expect(room.calls, contains('signal:mute-request:member1'));
      },
    );

    testWidgets('participants sheet: a Member cannot ask anyone to mute', (
      tester,
    ) async {
      await joined(tester, uid: 'member1', others: [_remote('admin')]);
      await tapVisible(tester, find.byKey(const ValueKey('call-participants')));
      expect(find.byTooltip('Ask to mute'), findsNothing);
    });

    testWidgets('reconnecting shows a banner', (tester) async {
      final room = await joined(tester, uid: 'member1');
      room.setConnectionState(CallConnectionState.reconnecting);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('call-reconnecting')), findsOneWidget);
      room.setConnectionState(CallConnectionState.connected);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('call-reconnecting')), findsNothing);
    });
  });

  group('no overflow', () {
    for (final size in const [Size(320, 640), Size(800, 600), Size(640, 320)]) {
      for (final dark in [false, true]) {
        testWidgets(
          'lobby and call at ${size.width.toInt()}×${size.height.toInt()}'
          '${dark ? ' (dark app theme)' : ''}',
          (tester) async {
            final room = FakeMeetingRoomController(
              others: [
                for (final id in ['a', 'b', 'c', 'd', 'e']) _remote(id),
              ],
            );
            await pumpMeetings(
              tester,
              uid: 'admin',
              location: '/meeting/mt1/call',
              meetings: [_live()],
              room: () => room,
              size: size,
              theme: dark ? AppTheme.darkTheme : null,
            );
            expect(tester.takeException(), isNull);
            await _joinNow(tester);
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const ValueKey('call-grid-scroll')),
              findsOneWidget,
            );
            await tapVisible(
              tester,
              find.byKey(const ValueKey('call-participants')),
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });
}
