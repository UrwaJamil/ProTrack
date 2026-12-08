import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/core/widgets/role_pill.dart';
import 'package:team_project_manager/dev_preview/fakes/fake_meeting_room_controller.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_meeting_repository.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/chat/application/chat_providers.dart';
import 'package:team_project_manager/features/common/notifications_screen.dart';
import 'package:team_project_manager/features/meetings/application/live_meetings.dart';
import 'package:team_project_manager/features/meetings/application/meeting_join.dart';
import 'package:team_project_manager/features/meetings/application/meetings_providers.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_payloads.dart';
import 'package:team_project_manager/features/meetings/data/meeting_repository.dart';
import 'package:team_project_manager/features/meetings/data/meeting_room_controller.dart';
import 'package:team_project_manager/features/notifications/application/notification_center_providers.dart';
import 'package:team_project_manager/features/notifications/data/app_notification.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/projects/presentation/projects_overview_screen.dart';
import 'package:team_project_manager/navigation/nav_dots.dart';

import '../support/project_fixtures.dart';
import 'meeting_test_harness.dart';

// The Member side of meetings (and the Admin host where it mirrors it):
// Home's Live meeting card, the Meet tab dot, the Meet tab (no New FAB,
// RSVP quick actions, Join window), the Member detail and call, and the
// meeting notices including meeting_started. Now: Tue 17 Nov 2026 14:30.

/// In-app, starts in 5 minutes, host not in yet.
Meeting _soon({String id = 'soon', String organizer = 'admin'}) => testMeeting(
  id: id,
  title: 'Design huddle',
  inApp: true,
  organizer: organizer,
  start: DateTime(2026, 11, 17, 14, 35),
);

/// In-app, started by the host at 14:25.
Meeting _started({String id = 'live', String title = 'Daily standup'}) =>
    testMeeting(
      id: id,
      title: title,
      inApp: true,
      start: DateTime(2026, 11, 17, 14, 20),
      startedAt: DateTime(2026, 11, 17, 14, 25),
    );

/// In-app, 16:00 (outside the 10-minute window).
Meeting _later() => testMeeting(
  id: 'later',
  title: 'Planning',
  inApp: true,
  start: DateTime(2026, 11, 17, 16),
);

/// In-app, 12:00–13:00 (closed at 13:30).
Meeting _ended() => testMeeting(
  id: 'ended',
  title: 'Morning sync',
  inApp: true,
  start: DateTime(2026, 11, 17, 12),
);

Future<MeetingTestApp> _home(
  WidgetTester tester, {
  String uid = 'member1',
  List<Meeting> meetings = const [],
  Size size = const Size(390, 1600),
  double textScale = 1,
  ThemeData? theme,
}) => pumpMeetings(
  tester,
  uid: uid,
  home: ProjectsOverviewScreen(adminView: uid.startsWith('admin')),
  meetings: meetings,
  size: size,
  textScale: textScale,
  theme: theme,
  reduceMotion: true,
);

Finder _inCard(String meetingId, Finder f) =>
    find.descendant(of: find.byKey(ValueKey(meetingId)), matching: f);

bool _enabled(WidgetTester tester, Finder f) =>
    tester.widget<ButtonStyleButton>(f).onPressed != null;

Map<String, dynamic> _notice(
  String type,
  Meeting m, {
  required DateTime createdAt,
}) => {
  ...meetingNotification(
    type: type,
    recipient: 'member1',
    organizerUid: m.organizerId,
    organizerName: 'Ada Admin',
    meetingTitle: m.title,
    projectId: m.projectId,
    meetingId: m.id,
    detail: type == meetingStartedType
        ? meetingStartedDetail
        : 'Tue, 17 Nov · 2:35 PM',
    meetingStartAt: m.startAt,
  ),
  'createdAt': createdAt,
};

void main() {
  // --------------------------------------------------------- logic
  group('liveMeetings', () {
    final now = meetingTestNow;

    test('live once the host started, until endAt + 30 min', () {
      final m = _started();
      expect(liveMeetings([m], uid: 'member1', now: now).single.live, isTrue);
      expect(
        liveMeetings([m], uid: 'member1', now: now).single.label,
        'Live now',
      );
      // 15:20 end + 30 min = 15:50.
      expect(
        liveMeetings([m], uid: 'member1', now: DateTime(2026, 11, 17, 15, 50)),
        hasLength(1),
      );
      expect(
        liveMeetings([m], uid: 'member1', now: DateTime(2026, 11, 17, 15, 51)),
        isEmpty,
      );
    });

    test('"Starts in N min" from 10 minutes before the start', () {
      final m = _soon();
      final e = liveMeetings([m], uid: 'member1', now: now).single;
      expect(e.live, isFalse);
      expect(e.label, 'Starts in 5 min');
      expect(
        liveMeetings([m], uid: 'member1', now: DateTime(2026, 11, 17, 14, 24)),
        isEmpty,
      );
      expect(
        liveMeetings(
          [m],
          uid: 'member1',
          now: DateTime(2026, 11, 17, 14, 36),
        ).single.label,
        'Starting now',
      );
    });

    test('only in-app meetings I am invited to; not later ones', () {
      final external = testMeeting(
        id: 'ext',
        start: DateTime(2026, 11, 17, 14, 35),
      );
      expect(
        liveMeetings([external, _later()], uid: 'member1', now: now),
        isEmpty,
      );
      expect(liveMeetings([_soon()], uid: 'member2', now: now), isEmpty);
      // The organizer sees their own meeting too.
      expect(liveMeetings([_soon()], uid: 'admin', now: now), hasLength(1));
    });

    test('live ones first, then by start', () {
      final list = liveMeetings(
        [_soon(), _started()],
        uid: 'member1',
        now: now,
      );
      expect(list.map((e) => e.meeting.id), ['live', 'soon']);
    });
  });

  group('meeting_started payload', () {
    test('one notice per participant, never the organizer, fixed ids', () {
      final m = testMeeting(inApp: true, invited: ['member1', 'member2']);
      final notices = meetingStartedNotices(m, hostName: 'Ada Admin');
      expect(notices.keys, [
        'meeting_started_mt1_member1',
        'meeting_started_mt1_member2',
      ]);
      final n = notices['meeting_started_mt1_member1']!;
      expect(n['type'], 'meeting_started');
      expect(n['userId'], 'member1');
      expect(n['senderId'], 'admin');
      expect(n['message'], 'Ada Admin started Sprint review');
      expect(n['detail'], 'Tap to join now');
      expect(n['meetingTitle'], 'Sprint review');
      expect(n['meetingStartAt'], Timestamp.fromDate(m.startAt.toUtc()));
      expect(n['read'], isFalse);
      expect(
        meetingStartedNotices(m, hostName: ' ')['meeting_started_mt1_member1']
            ?['message'],
        'The host started Sprint review',
      );
    });

    test('markStarted writes them with startedAt, once, in-app only', () async {
      final repo = PreviewMeetingRepository(
        projectOf: (_) => testProject(),
        currentUid: () => 'admin',
        meetings: [
          testMeeting(inApp: true, invited: ['member1', 'member2']),
          testMeeting(id: 'ext', invited: ['member1']),
        ],
        now: () => meetingTestNow,
      );
      await repo.markStarted('mt1', hostName: 'Ada Admin');
      expect(repo.meetings['mt1']!.startedAt, meetingTestNow);
      expect(repo.notifications.keys, {
        'meeting_started_mt1_member1',
        'meeting_started_mt1_member2',
      });
      // Already started: nothing more (a fixed id can't be written twice).
      await repo.markStarted('mt1', hostName: 'Ada Admin');
      expect(repo.notifications, hasLength(2));
      await repo.markStarted('ext', hostName: 'Ada Admin');
      expect(repo.notifications, hasLength(2));
    });

    test('a participant cannot start it (rules: organizer only)', () async {
      final repo = PreviewMeetingRepository(
        projectOf: (_) => testProject(),
        currentUid: () => 'member1',
        meetings: [testMeeting(inApp: true)],
      );
      await expectLater(
        repo.markStarted('mt1', hostName: 'Mo'),
        throwsA(isA<PreviewPermissionDenied>()),
      );
      expect(repo.notifications, isEmpty);
    });

    test('tapping it opens the call in the window, else the detail', () {
      final n = AppNotification.tryParse(
        'meeting_started_live_member1',
        _notice(meetingStartedType, _started(), createdAt: meetingTestNow),
      )!;
      expect(n.type, NotificationType.meetingStarted);
      String? target(Meeting? m, DateTime now) => meetingStartedTarget(
        n,
        UserRole.member,
        meeting: m,
        uid: 'member1',
        now: now,
      );
      expect(target(_started(), meetingTestNow), '/meeting/live/call');
      expect(
        target(_started(), DateTime(2026, 11, 17, 16)),
        '/member/meetings/live',
      );
      expect(target(null, meetingTestNow), '/member/meetings/live');
      // Without the meeting at hand: its detail.
      expect(notificationTarget(n, UserRole.member), '/member/meetings/live');
    });
  });

  group('nav dots (both shells)', () {
    Future<Set<int>> dots(List<Meeting> meetings, {bool chats = false}) async {
      final container = ProviderContainer(
        overrides: [
          hasUnreadChatsProvider.overrideWithValue(chats),
          meetingRepositoryProvider.overrideWithValue(
            PreviewMeetingRepository(
              projectOf: (_) => testProject(),
              currentUid: () => 'member1',
              meetings: meetings,
            ),
          ),
          currentUidProvider.overrideWithValue('member1'),
          todayProvider.overrideWithValue(meetingTestNow),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(navDotIndexesProvider, (_, _) {});
      await container.read(myMeetingsProvider.future);
      return sub.read();
    }

    test('Meet (3) while a meeting is live or starts within 10 min', () async {
      expect(await dots([_started()]), {meetTabIndex});
      expect(await dots([_soon()]), {meetTabIndex});
      expect(await dots([_later()]), isEmpty);
      expect(await dots([_later()], chats: true), {chatTabIndex});
      expect(chatTabIndex, 2);
      expect(meetTabIndex, 3);
    });
  });

  // ---------------------------------------------------------- Home
  group('Home: Live meeting card', () {
    testWidgets('Member: at the very top with "Live now", host, Join', (
      tester,
    ) async {
      await _home(tester, meetings: [_started()]);
      final card = find.byKey(const ValueKey('home-live-meeting'));
      expect(card, findsOneWidget);
      expect(find.text('Live now'), findsOneWidget);
      expect(find.text('Daily standup'), findsOneWidget);
      expect(find.text('Hosted by Ada Admin'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-live-meeting-dot')), findsOneWidget);
      expect(
        tester.getTopLeft(card).dy,
        lessThan(
          tester
              .getTopLeft(find.byKey(const ValueKey('home-leave-banner')))
              .dy,
        ),
      );
      // Member Home: no Create box.
      expect(find.byKey(const ValueKey('home-create-box')), findsNothing);
      final join = find.byKey(const ValueKey('home-live-meeting-join'));
      expect(find.descendant(of: join, matching: find.text('Join')),
          findsOneWidget);
      await tapVisible(tester, join);
      // The call lobby.
      expect(find.byKey(const ValueKey('call-join-now')), findsOneWidget);
    });

    testWidgets('"Starts in 5 min" before the start; gone when none', (
      tester,
    ) async {
      await _home(tester, meetings: [_soon()]);
      expect(find.text('Starts in 5 min'), findsOneWidget);
      expect(
        _enabled(tester, find.byKey(const ValueKey('home-live-meeting-join'))),
        isTrue,
      );
    });

    testWidgets('no card for a meeting more than 10 minutes away', (
      tester,
    ) async {
      await _home(tester, meetings: [_later(), _ended()]);
      expect(find.byKey(const ValueKey('home-live-meeting')), findsNothing);
      expect(find.byKey(const ValueKey('home-leave-banner')), findsOneWidget);
    });

    testWidgets('appears and disappears with the meeting', (tester) async {
      // As the organizer, who may cancel (= delete) it before the start.
      final app = await _home(tester, uid: 'admin', meetings: [_soon()]);
      expect(find.byKey(const ValueKey('home-live-meeting')), findsOneWidget);
      await app.repo.delete('soon');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-live-meeting')), findsNothing);
    });

    testWidgets('several: the nearest plus "+1 more" to the Meet tab', (
      tester,
    ) async {
      await _home(tester, meetings: [_soon(), _started()]);
      expect(find.text('Live now'), findsOneWidget);
      expect(find.text('Daily standup'), findsOneWidget);
      await tapVisible(tester, find.text('+1 more'));
      expect(find.text('Meetings'), findsOneWidget);
    });

    testWidgets('Admin host: "Start meeting", then "Rejoin"', (tester) async {
      await _home(tester, uid: 'admin', meetings: [_soon()]);
      expect(find.text('Start meeting'), findsOneWidget);
      expect(find.text('Hosted by You'), findsOneWidget);
    });

    testWidgets('Admin host of a started meeting: "Rejoin"', (tester) async {
      await _home(tester, uid: 'admin', meetings: [_started()]);
      expect(find.text('Rejoin'), findsOneWidget);
    });

    for (final dark in [false, true]) {
      testWidgets('no overflow at 320 px, text x1.3 '
          '(${dark ? 'dark' : 'light'})', (tester) async {
        await _home(
          tester,
          meetings: [_soon(), _started()],
          size: const Size(320, 1800),
          textScale: 1.3,
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('home-live-meeting')), findsOneWidget);
      });
    }
  });

  // ------------------------------------------------------ Meet tab
  group('Member Meet tab', () {
    testWidgets('no New FAB; pills; Join by window with the reason', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meet',
        meetings: [_soon(), _started(), _later()],
        size: const Size(390, 2000),
      );
      expect(find.byKey(const ValueKey('meet-new')), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(_inCard('live', find.text('Live now')), findsOneWidget);
      expect(_inCard('soon', find.text('Starting soon')), findsOneWidget);
      expect(_inCard('soon', find.text('In ProTrack')), findsOneWidget);
      // Organizer pill only for the organizer.
      expect(find.text('Organizer'), findsNothing);
      final soonJoin = _inCard(
        'soon',
        find.byKey(const ValueKey('meeting-join-button')),
      );
      final laterJoin = _inCard(
        'later',
        find.byKey(const ValueKey('meeting-join-button')),
      );
      expect(_enabled(tester, soonJoin), isTrue);
      expect(_enabled(tester, laterJoin), isFalse);
      expect(
        _inCard('later', find.text('Opens 10 minutes before the start')),
        findsOneWidget,
      );
      // Waiting for the host: joining still opens the lobby.
      await tapVisible(tester, soonJoin);
      expect(
        find.byKey(const ValueKey('call-lobby-host-waiting')),
        findsOneWidget,
      );
    });

    testWidgets('past in-app meetings: "Meeting ended", no RSVP', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meet',
        meetings: [_ended()],
      );
      await tapVisible(tester, find.text('Past (1)'));
      expect(_inCard('ended', find.text('Meeting ended')), findsOneWidget);
      expect(find.byKey(const ValueKey('meeting-rsvp-yes-ended')), findsNothing);
    });

    testWidgets('Accept / Decline on the card save my reply', (tester) async {
      final app = await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meet',
        meetings: [_later()],
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey('meeting-rsvp-yes-later')),
      );
      expect(app.repo.meetings['later']!.rsvpOf('member1'), Rsvp.yes);
      expect(_inCard('later', find.text('Accepted')), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('meeting-rsvp-no-later')),
      );
      expect(app.repo.meetings['later']!.rsvpOf('member1'), Rsvp.no);
      expect(_inCard('later', find.text('Declined')), findsOneWidget);
    });

    testWidgets('the organizer gets no RSVP buttons, and the Organizer pill', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meet',
        meetings: [_later()],
        projects: [testProject()],
      );
      expect(find.text('Organizer'), findsOneWidget);
      expect(find.byKey(const ValueKey('meeting-rsvp-yes-later')), findsNothing);
    });

    for (final dark in [false, true]) {
      testWidgets('no overflow at 320 px, text x1.3 '
          '(${dark ? 'dark' : 'light'})', (tester) async {
        await pumpMeetings(
          tester,
          uid: 'member1',
          location: '/member/meet',
          meetings: [_soon(), _started(), _later()],
          size: const Size(320, 2400),
          textScale: 1.3,
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  // ---------------------------------------------------- detail
  group('Member meeting detail', () {
    testWidgets('organizer avatar, role pills, agenda, RSVP; no organizer '
        'actions', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meetings/mt1',
        meetings: [
          testMeeting(
            inApp: true,
            agenda: 'Demo the new build',
            start: DateTime(2026, 11, 17, 14, 35),
          ),
        ],
      );
      expect(find.byKey(const ValueKey('meeting-organizer-row')), findsOneWidget);
      expect(find.text('Organized by Ada Admin'), findsOneWidget);
      expect(find.byKey(const ValueKey('meeting-agenda')), findsOneWidget);
      expect(find.byType(RolePill), findsNWidgets(2));
      expect(find.text('Your response'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Cancel meeting'), findsNothing);
      expect(find.byTooltip('Meeting record'), findsNothing);
      expect(
        _enabled(tester, find.byKey(const ValueKey('meeting-join-button'))),
        isTrue,
      );
    });
  });

  // ------------------------------------------------------ call
  group('Member call', () {
    testWidgets('waits for the host, without host controls; the host '
        'joining clears it', (tester) async {
      final room = FakeMeetingRoomController();
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/meeting/soon/call',
        meetings: [_soon()],
        room: () => room,
      );
      expect(
        find.byKey(const ValueKey('call-lobby-host-waiting')),
        findsOneWidget,
      );
      await tapVisible(tester, find.byKey(const ValueKey('call-join-now')));
      expect(find.byKey(const ValueKey('call-waiting-host')), findsOneWidget);
      expect(find.byKey(const ValueKey('call-record')), findsNothing);
      room.addRemote(
        const CallParticipant(identity: 'admin', name: 'Ada Admin'),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('call-waiting-host')), findsNothing);
      // Leave: no "End meeting for everyone" sheet for a participant.
      await tapVisible(tester, find.byKey(const ValueKey('call-leave')));
      expect(find.byKey(const ValueKey('call-end-for-all')), findsNothing);
      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('"The host ended the meeting" closes the call cleanly', (
      tester,
    ) async {
      final room = FakeMeetingRoomController();
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/meeting/live/call',
        meetings: [_started()],
        room: () => room,
      );
      await tapVisible(tester, find.byKey(const ValueKey('call-join-now')));
      room.emitSignal(
        const CallSignal(CallSignalType.meetingEnded, from: 'admin'),
      );
      await tester.pumpAndSettle();
      expect(find.text('The host ended the meeting'), findsOneWidget);
      expect(room.hasLeft, isTrue);
      await tapVisible(tester, find.byKey(const ValueKey('call-close')));
      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('the host starting the call notifies the participants', (
      tester,
    ) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/meeting/soon/call',
        meetings: [_soon()],
      );
      expect(
        find.byKey(const ValueKey('call-lobby-host-waiting')),
        findsNothing,
      );
      await tapVisible(tester, find.byKey(const ValueKey('call-join-now')));
      expect(app.repo.meetings['soon']!.startedAt, isNotNull);
      expect(app.repo.notifications.keys, ['meeting_started_soon_member1']);
      final n = app.repo.notifications['meeting_started_soon_member1']!;
      expect(n['message'], endsWith('started Design huddle'));
      expect(n['detail'], 'Tap to join now');
    });
  });

  // ------------------------------------------------- notifications
  group('Member notification center: meeting notices', () {
    Future<MeetingTestApp> center(
      WidgetTester tester,
      List<Meeting> meetings,
      Map<String, Map<String, dynamic>> seed,
    ) => pumpMeetings(
      tester,
      uid: 'member1',
      location: '/notifications',
      meetings: meetings,
      seedNotices: seed,
      extraRoutes: [
        GoRoute(
          path: '/notifications',
          builder: (_, _) => const NotificationsScreen(),
        ),
      ],
    );

    final live = _started();
    final soon = _soon();
    Map<String, Map<String, dynamic>> all() => {
      'meeting_scheduled_soon_member1': _notice(
        meetingScheduledType,
        soon,
        createdAt: DateTime(2026, 11, 17, 9),
      ),
      'meeting_updated_soon_1_member1': _notice(
        meetingUpdatedType,
        soon,
        createdAt: DateTime(2026, 11, 17, 10),
      ),
      'meeting_cancelled_gone_member1': _notice(
        meetingCancelledType,
        testMeeting(id: 'gone', title: 'Old review'),
        createdAt: DateTime(2026, 11, 17, 11),
      ),
      'meeting_started_live_member1': _notice(
        meetingStartedType,
        live,
        createdAt: DateTime(2026, 11, 17, 14, 25),
      ),
    };

    testWidgets('icons, titles, subtitles, relative time, unread dots', (
      tester,
    ) async {
      await center(tester, [live, soon], all());
      expect(find.text('Ada Admin started Daily standup'), findsOneWidget);
      expect(find.text('Tap to join now'), findsOneWidget);
      expect(find.byIcon(Icons.video_call), findsOneWidget);
      expect(find.text('Ada Admin scheduled Design huddle'), findsOneWidget);
      expect(
        find.text('Design huddle · Tue, 17 Nov · 2:35 PM'),
        findsNWidgets(2),
      );
      expect(find.text('Design huddle was rescheduled'), findsOneWidget);
      expect(find.text('Old review was cancelled'), findsOneWidget);
      expect(find.byIcon(Icons.event_outlined), findsOneWidget);
      expect(find.byIcon(Icons.update), findsOneWidget);
      expect(find.byIcon(Icons.event_busy), findsOneWidget);
      expect(find.byKey(const ValueKey('unread-dot')), findsNWidgets(4));
      expect(find.text('4 new'), findsOneWidget);
      expect(find.text('5m ago'), findsOneWidget);
    });

    testWidgets('meeting_started opens the call lobby while it is open', (
      tester,
    ) async {
      final app = await center(tester, [live], all());
      await tapVisible(tester, find.text('Ada Admin started Daily standup'));
      // The notice looks the meeting up first.
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('call-join-now')), findsOneWidget);
      expect(
        app.notices.docs['meeting_started_live_member1']?['read'],
        isTrue,
      );
    });

    testWidgets('meeting_started of an ended meeting opens the detail', (
      tester,
    ) async {
      final over = testMeeting(
        id: 'live',
        title: 'Daily standup',
        inApp: true,
        start: DateTime(2026, 11, 17, 12),
        startedAt: DateTime(2026, 11, 17, 12),
      );
      await center(tester, [over], all());
      await tapVisible(tester, find.text('Ada Admin started Daily standup'));
      // The notice looks the meeting up first.
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('call-join-now')), findsNothing);
      expect(find.text('Meeting ended'), findsOneWidget);
    });

    testWidgets('scheduled and updated open the detail with Join', (
      tester,
    ) async {
      await center(tester, [soon], all());
      await tapVisible(tester, find.text('Ada Admin scheduled Design huddle'));
      expect(find.widgetWithText(AppBar, 'Meeting'), findsOneWidget);
      expect(find.byKey(const ValueKey('meeting-join-button')), findsOneWidget);
      Navigator.of(tester.element(find.byType(AppBar).last)).pop();
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Design huddle was rescheduled'));
      expect(find.byKey(const ValueKey('meeting-join-button')), findsOneWidget);
    });

    testWidgets('cancelled shows the friendly message', (tester) async {
      await center(tester, [soon], all());
      await tapVisible(tester, find.text('Old review was cancelled'));
      expect(find.text('"Old review" was cancelled'), findsOneWidget);
      expect(find.widgetWithText(AppBar, 'Notifications'), findsOneWidget);
    });
  });

  test('meeting join helpers: isMeetingLive', () {
    expect(isMeetingLive(_started(), now: meetingTestNow), isTrue);
    expect(isMeetingLive(_soon(), now: meetingTestNow), isFalse);
  });
}
