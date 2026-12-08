import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/presentation/widgets/meeting_card.dart';

import '../support/finders.dart';
import 'meeting_test_harness.dart';

// Now = Tue, 17 Nov 2026, 14:30.
final _meetings = [
  testMeeting(
    id: 'later',
    title: 'Design review',
    start: DateTime(2026, 11, 17, 17),
    rsvp: const {'member1': Rsvp.yes},
  ),
  testMeeting(id: 'soon', title: 'Stand-up', start: DateTime(2026, 11, 17, 15)),
  testMeeting(
    id: 'tomorrow',
    title: 'Planning',
    start: DateTime(2026, 11, 18, 10),
    rsvp: const {'member1': Rsvp.no},
  ),
  testMeeting(
    id: 'cx',
    title: 'Design sync',
    start: DateTime(2026, 11, 19, 9),
    status: MeetingStatus.cancelled,
  ),
  testMeeting(id: 'retro', title: 'Retro', start: DateTime(2026, 11, 10, 16)),
  // member1 isn't invited to this one.
  testMeeting(
    id: 'private',
    title: 'Admins only',
    start: DateTime(2026, 11, 18, 9),
    invited: const ['admin2'],
  ),
];

List<String> _cardTitles(WidgetTester tester) => [
  for (final c in tester.widgetList<MeetingCard>(find.byType(MeetingCard)))
    c.meeting.title,
];

Future<void> _pickTime(
  WidgetTester tester,
  String fieldLabel, {
  required int hour,
  required int minute,
  required bool pm,
}) async {
  final field = find.descendant(
    of: find
        .ancestor(of: find.text(fieldLabel), matching: find.byType(Column))
        .first,
    matching: find.byType(TextFormField),
  );
  await tapVisible(tester, field);
  await tester.tap(find.byTooltip('Switch to text input mode'));
  await tester.pumpAndSettle();
  final inputs = find.descendant(
    of: find.byType(Dialog),
    matching: find.byType(TextField),
  );
  await tester.enterText(inputs.at(0), '$hour');
  await tester.enterText(inputs.at(1), minute.toString().padLeft(2, '0'));
  await tester.tap(find.text(pm ? 'PM' : 'AM'));
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> _pickDay(WidgetTester tester, int day) async {
  await tapVisible(tester, fieldWithHint('Select a date'));
  await tester.tap(find.text('$day').last);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

void main() {
  group('Meetings list', () {
    testWidgets('Upcoming: soonest first, with Today / Starting soon pills '
        'and my RSVP; old cancelled docs are hidden', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meetings',
        meetings: _meetings,
      );
      // "Design sync" was saved as cancelled: never shown.
      expect(_cardTitles(tester), ['Stand-up', 'Design review', 'Planning']);
      expect(find.text('Upcoming (3)'), findsOneWidget);
      expect(find.text('Starting soon'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.textContaining('ancelled'), findsNothing);
      expect(find.text('Design sync'), findsNothing);
      expect(find.text('Accepted'), findsOneWidget);
      expect(find.text('Declined'), findsOneWidget);
      expect(find.text('No reply'), findsOneWidget);
      // Start time only.
      expect(find.text('Tue, 17 Nov · 3:00 PM'), findsOneWidget);
      expect(find.text('2 participants'), findsWidgets);
      expect(find.text('Mobile App Redesign'), findsWidgets);
      // Members can't schedule.
      expect(find.text('Schedule meeting'), findsNothing);
    });

    testWidgets('Past tab, and the organizer sees "Organizer"', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings',
        meetings: _meetings,
      );
      await tester.tap(find.text('Past (1)'));
      await tester.pumpAndSettle();
      expect(_cardTitles(tester), ['Retro']);
      expect(find.text('Organizer'), findsOneWidget);
      // An Admin who leads an active project can schedule.
      expect(find.text('Schedule meeting'), findsOneWidget);
    });

    testWidgets('empty states for both tabs', (tester) async {
      await pumpMeetings(tester, uid: 'member1', location: '/member/meetings');
      expect(find.text('No upcoming meetings'), findsOneWidget);
      await tester.tap(find.text('Past (0)'));
      await tester.pumpAndSettle();
      expect(find.text('No past meetings'), findsOneWidget);
    });

    testWidgets('tapping a card opens the meeting', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meetings',
        meetings: _meetings,
      );
      await tester.tap(find.text('Stand-up'));
      await tester.pumpAndSettle();
      expect(find.text('Meeting'), findsOneWidget);
      expect(find.text('Your response'), findsOneWidget);
    });
  });

  group('Schedule form', () {
    testWidgets('required fields', (tester) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/new',
      );
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Schedule meeting'),
      );
      expect(find.text('Enter a title'), findsOneWidget);
      expect(find.text('Pick a date'), findsOneWidget);
      expect(find.text('Pick a meeting time'), findsOneWidget);
      // No End time, Agenda or Location fields any more.
      expect(find.text('End time'), findsNothing);
      expect(find.text('Agenda (optional)'), findsNothing);
      expect(find.text('Location (optional)'), findsNothing);
      expect(find.text('Select at least one participant'), findsOneWidget);
      expect(find.text('Start time'), findsNothing);
      expect(app.repo.meetings, isEmpty);
    });

    testWidgets('field order: participants last, error under the chips', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/new',
      );
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Schedule meeting'),
      );
      double top(Finder f) => tester.getTopLeft(f).dy;
      final order = [
        find.text('Title'),
        find.text('Project'),
        find.text('Date'),
        find.text('Meeting time'),
        // New meetings default to "In ProTrack": no link field.
        find.text('Meeting type'),
        find.text('Participants'),
        find.text('You (organizer)'),
        find.text('Select at least one participant'),
        find.widgetWithText(FilledButton, 'Schedule meeting'),
      ];
      for (var i = 1; i < order.length; i++) {
        expect(
          top(order[i]),
          greaterThan(top(order[i - 1])),
          reason: '${order[i]} should be below ${order[i - 1]}',
        );
      }
    });

    testWidgets('participants: organizer chip, no summary or Select all', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/new',
      );
      expect(find.text('You (organizer)'), findsOneWidget);
      expect(find.text('Mo Member'), findsOneWidget);
      expect(find.text('Select all'), findsNothing);
      expect(find.textContaining('selected ·'), findsNothing);
      expect(find.textContaining('added as organizer'), findsNothing);
    });

    testWidgets('at least one participant besides the organizer', (
      tester,
    ) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/new',
      );
      await tester.enterText(fieldWithHint('e.g. Sprint review'), 'Demo');
      await _pickDay(tester, 20);
      await _pickTime(tester, 'Meeting time', hour: 3, minute: 0, pm: true);
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Schedule meeting'),
      );
      // Everything else is valid; only the participants block it.
      expect(find.text('Select at least one participant'), findsOneWidget);
      expect(app.repo.meetings, isEmpty);
      expect(app.notices.docs, isEmpty);

      await tapVisible(tester, find.text('Mo Member'));
      expect(find.text('Select at least one participant'), findsNothing);
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Schedule meeting'),
      );
      expect(app.repo.meetings.values.single.participantIds, [
        'admin',
        'member1',
      ]);
    });

    testWidgets('link format', (tester) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/new',
      );
      await tester.enterText(fieldWithHint('e.g. Sprint review'), 'Demo');
      await _pickDay(tester, 20);
      await _pickTime(tester, 'Meeting time', hour: 3, minute: 0, pm: true);
      await tapVisible(tester, find.text('Mo Member'));
      // The link field only shows for "External link".
      await tapVisible(tester, find.text('External link'));
      await tester.enterText(
        fieldWithHint('https://meet.example.com/abc'),
        'meet.example.com',
      );
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Schedule meeting'),
      );
      expect(find.text('Links start with http:// or https://'), findsOneWidget);
      expect(app.repo.meetings, isEmpty);
    });

    testWidgets('schedules, notifies the invitees, warns about leave', (
      tester,
    ) async {
      final now = DateTime.now();
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/new',
        leave: [approvedLeave('member1', DateTime(now.year, now.month, 20))],
      );
      await tester.enterText(fieldWithHint('e.g. Sprint review'), 'Demo day');
      await _pickDay(tester, 20);
      await _pickTime(tester, 'Meeting time', hour: 3, minute: 0, pm: true);
      await tapVisible(tester, find.text('Mo Member'));
      expect(find.text('Mo Member is on leave on this day'), findsOneWidget);
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Schedule meeting'),
      );

      final m = app.repo.meetings.values.single;
      expect(m.title, 'Demo day');
      expect(m.organizerId, 'admin');
      expect(m.participantIds, ['admin', 'member1']);
      expect(m.startAt, DateTime(now.year, now.month, 20, 15));
      // endAt = start + 60 minutes (meetingDuration).
      expect(m.endAt, DateTime(now.year, now.month, 20, 16));
      expect(app.notices.docs.keys, ['meeting_scheduled_${m.id}_member1']);
      // Opens the new meeting.
      expect(find.text('Cancel meeting'), findsOneWidget);
    });

    testWidgets('edit prefills; a title change notifies no one', (
      tester,
    ) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/soon/edit',
        meetings: _meetings,
      );
      expect(find.text('Edit meeting'), findsOneWidget);
      expect(find.text('Stand-up'), findsOneWidget);
      await tester.enterText(fieldWithHint('e.g. Sprint review'), 'Daily');
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Save changes'),
      );
      expect(app.repo.meetings['soon']!.title, 'Daily');
      expect(app.repo.meetings['soon']!.scheduleVersion, 0);
      expect(app.notices.docs, isEmpty);
      expect(find.text('Changes saved'), findsOneWidget);
    });

    testWidgets('an edit that keeps the start keeps the end and the hidden '
        'agenda / location', (tester) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/short/edit',
        meetings: [
          testMeeting(
            id: 'short',
            minutes: 15,
            agenda: 'Old agenda',
            location: 'Room 2B',
          ),
        ],
      );
      expect(find.text('Old agenda'), findsNothing);
      expect(find.text('Room 2B'), findsNothing);
      await tester.enterText(fieldWithHint('e.g. Sprint review'), 'Renamed');
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Save changes'),
      );
      final m = app.repo.meetings['short']!;
      expect(m.title, 'Renamed');
      expect(m.endAt, DateTime(2026, 11, 17, 15, 15));
      expect(m.agenda, 'Old agenda');
      expect(m.location, 'Room 2B');
      expect(m.scheduleVersion, 0);
    });

    testWidgets('moving the start moves the end to start + 60 minutes', (
      tester,
    ) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/short/edit',
        meetings: [
          testMeeting(
            id: 'short',
            minutes: 15,
            agenda: 'Old agenda',
            location: 'Room 2B',
          ),
        ],
      );
      await _pickTime(tester, 'Meeting time', hour: 5, minute: 0, pm: true);
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Save changes'),
      );
      final m = app.repo.meetings['short']!;
      expect(m.startAt, DateTime(2026, 11, 17, 17));
      expect(m.endAt, DateTime(2026, 11, 17, 18));
      expect(m.scheduleVersion, 1);
      expect(m.agenda, 'Old agenda');
      expect(m.location, 'Room 2B');
      expect(app.notices.docs.keys, ['meeting_updated_short_1_member1']);
    });

    testWidgets('edit: removing the only participant is blocked', (
      tester,
    ) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/soon/edit',
        meetings: _meetings,
      );
      await tapVisible(tester, find.text('Mo Member'));
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Save changes'),
      );
      expect(find.text('Select at least one participant'), findsOneWidget);
      expect(app.repo.meetings['soon']!.participantIds, ['admin', 'member1']);
    });

    testWidgets('edit: an older organizer-only meeting can still be saved', (
      tester,
    ) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/solo/edit',
        meetings: [testMeeting(id: 'solo', invited: const [])],
      );
      await tester.enterText(fieldWithHint('e.g. Sprint review'), 'Renamed');
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Save changes'),
      );
      expect(find.text('Select at least one participant'), findsNothing);
      expect(app.repo.meetings['solo']!.title, 'Renamed');
      expect(app.repo.meetings['solo']!.participantIds, ['admin']);
    });

    testWidgets("a participant can't open the edit form", (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/leader/meetings/soon/edit',
        meetings: _meetings,
      );
      expect(find.text("Can't edit this meeting"), findsOneWidget);
    });
  });

  group('Meeting detail', () {
    testWidgets('organizer: Edit and Cancel meeting (confirmed = deleted)', (
      tester,
    ) async {
      final app = await pumpMeetings(
        tester,
        uid: 'admin',
        location: '/leader/meetings/later',
        meetings: _meetings,
      );
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Organizer'), findsOneWidget);
      expect(find.text('Accepted'), findsOneWidget);
      expect(find.text('Your response'), findsNothing);

      await tapVisible(tester, find.text('Cancel meeting'));
      expect(find.text('Cancel "Design review"?'), findsOneWidget);
      await tester.tap(find.text('Keep meeting'));
      await tester.pumpAndSettle();
      expect(app.repo.meetings['later']!.isCancelled, isFalse);

      await tapVisible(tester, find.text('Cancel meeting'));
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel meeting'));
      await tester.pumpAndSettle();
      // Deleted (not kept as cancelled), participants notified with a
      // self-contained notice; the detail screen closed.
      expect(app.repo.meetings.containsKey('later'), isFalse);
      expect(app.notices.docs.keys, ['meeting_cancelled_later_member1']);
      final notice = app.notices.docs['meeting_cancelled_later_member1']!;
      expect(notice['meetingTitle'], 'Design review');
      expect(notice['meetingStartAt'], isNotNull);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Cancelled'), findsNothing);
      expect(find.text('Edit'), findsNothing);
    });

    testWidgets('participant: Accept / Decline only, no Edit', (tester) async {
      final app = await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meetings/soon',
        meetings: _meetings,
      );
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Cancel meeting'), findsNothing);
      expect(find.text('Starting soon'), findsOneWidget);
      await tapVisible(tester, find.text('Accept'));
      expect(app.repo.meetings['soon']!.rsvpOf('member1'), Rsvp.yes);
      expect(find.text('Accepted'), findsOneWidget);
      await tapVisible(tester, find.text('Decline'));
      expect(app.repo.meetings['soon']!.rsvpOf('member1'), Rsvp.no);
    });

    testWidgets('link row offers Copy link (no Join without url_launcher)', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meetings/linked',
        meetings: [
          testMeeting(id: 'linked', link: 'https://meet.example.com/x'),
        ],
      );
      expect(find.text('https://meet.example.com/x'), findsOneWidget);
      expect(find.text('Copy link'), findsOneWidget);
      expect(find.text('Join'), findsNothing);
    });

    testWidgets('cancelled and past meetings are read-only', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meetings/retro',
        meetings: _meetings,
      );
      expect(find.text('Your response'), findsNothing);
      expect(find.text('This meeting has ended.'), findsOneWidget);
    });

    testWidgets('not invited: the read is refused', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        location: '/member/meetings/private',
        meetings: _meetings,
      );
      expect(find.textContaining('You may not be invited'), findsOneWidget);
    });
  });

  // The Meet tab replaced the old next-meeting card on Calendar / My Tasks.
  group('Meet tab', () {
    testWidgets('Member: the Meetings list, no Schedule; a meeting opens', (
      tester,
    ) async {
      await pumpMeetings(
        tester,
        uid: 'member1',
        meetings: _meetings,
        location: '/member/meet',
      );
      expect(find.text('Meetings'), findsOneWidget);
      expect(find.text('Upcoming (3)'), findsOneWidget);
      expect(find.byKey(const ValueKey('meet-new')), findsNothing);
      expect(find.text('Schedule meeting'), findsNothing);
      await tester.tap(find.text('Stand-up'));
      await tester.pumpAndSettle();
      expect(find.text('Meeting'), findsOneWidget);
    });

    testWidgets('Admin: "Schedule meeting" opens the form', (tester) async {
      await pumpMeetings(
        tester,
        uid: 'admin',
        meetings: _meetings,
        location: '/leader/meet',
      );
      // The Admin also organizes "Admins only" (member1 isn't invited).
      expect(find.text('Upcoming (4)'), findsOneWidget);
      // One "New" button; Schedule meeting is in its speed-dial.
      expect(find.text('Schedule meeting'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('meet-new')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('meet-schedule')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Schedule meeting'), findsOneWidget);
      expect(find.text('Meeting time'), findsOneWidget);
      // No "When" heading above Title; "Participants" keeps its heading.
      expect(find.text('When'), findsNothing);
      expect(find.text('Participants'), findsOneWidget);
    });

    testWidgets('Admin leading no active project: New still shows', (
      tester,
    ) async {
      // admin2 leads nothing in these fixtures; the button is role-based.
      await pumpMeetings(tester, uid: 'admin2', location: '/leader/meet');
      expect(find.text('Upcoming (0)'), findsOneWidget);
      expect(find.byKey(const ValueKey('meet-new')), findsOneWidget);
    });
  });
}
