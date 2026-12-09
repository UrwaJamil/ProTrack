import '../../features/meetings/data/meeting.dart';
import 'mock_people.dart';
import 'mock_projects.dart';

/// Meetings around the preview's `mockToday` (Mon, 9 Nov 2026, 10:00):
/// one starting soon, one later today, upcoming and past ones, one saved
/// as cancelled by an older app (hidden everywhere; the Meet tab deletes
/// it for Tariq), plus one Tariq is only invited to (Hamza organizes it).
abstract final class MockMeetings {
  static const standup = 'mtg1standup';
  static const sprintReview = 'mtg2review';
  static const rulesWalkthrough = 'mtg3rules';
  static const phoenixKickoff = 'mtg4phoenix';
  static const designSync = 'mtg5design';
  static const retro = 'mtg6retro';

  /// In-app (LiveKit) meeting going on at `mockToday` (9:55 to 10:55): the
  /// Join / Start meeting button is open, and the call previews use it.
  static const huddle = 'mtg7huddle';

  /// In-app meeting the host (Tariq) already started at 9:46: "Live now"
  /// on Home's Live meeting card and the Meet tab, with a
  /// `meeting_started` notice for Ayesha.
  static const clientDemo = 'mtg8demo';

  /// Instant meeting Tariq started at 9:00 and ended for everyone at 9:20
  /// (`endedAt`): under Past, no Join, no Live card; the call route says
  /// "This meeting has ended".
  static const endedInstant = 'mtg9ended';

  static Meeting byId(String id) => all.firstWhere((m) => m.id == id);

  static final all = [
    _meeting(
      standup,
      'Daily stand-up',
      MockProjects.mobileApp,
      DateTime(2026, 11, 9, 10, 30),
      minutes: 15,
      participants: [MockPeople.ayesha, MockPeople.hamza, MockPeople.sara],
      rsvp: {MockPeople.ayesha: Rsvp.yes, MockPeople.sara: Rsvp.yes},
      link: 'https://meet.protrack.io/standup',
    ),
    _meeting(
      sprintReview,
      'Sprint review',
      MockProjects.mobileApp,
      DateTime(2026, 11, 9, 15),
      participants: [MockPeople.ayesha, MockPeople.bilal, MockPeople.zain],
      rsvp: {MockPeople.bilal: Rsvp.no},
      agenda:
          'Demo the new login flow, review open bugs, agree on the next '
          'sprint goal.',
      location: 'Room 2B',
      link: 'https://meet.protrack.io/sprint-review',
    ),
    _meeting(
      rulesWalkthrough,
      'Security rules walkthrough',
      MockProjects.cloudMigration,
      DateTime(2026, 11, 12, 11),
      participants: [MockPeople.sara, MockPeople.bilal, MockPeople.zain],
      rsvp: {MockPeople.sara: Rsvp.yes, MockPeople.bilal: Rsvp.no},
      agenda: 'Walk through the meetings and leave rules before deploying.',
      // In-app, Thursday: Join shows "Opens 10 minutes before the start".
      inApp: true,
    ),
    _meeting(
      phoenixKickoff,
      'Phoenix kickoff',
      MockProjects.phoenix,
      DateTime(2026, 11, 16, 14),
      organizer: MockPeople.hamza,
      participants: [MockPeople.tariq, MockPeople.ayesha],
      rsvp: {MockPeople.tariq: Rsvp.yes},
      location: 'Main conference room',
    ),
    _meeting(
      designSync,
      'Design sync',
      MockProjects.designSystem,
      DateTime(2026, 11, 11, 9, 30),
      // Old data (before cancel = delete): never shown.
      participants: [MockPeople.ayesha, MockPeople.hamza],
      status: MeetingStatus.cancelled,
    ),
    _meeting(
      retro,
      'Sprint retro',
      MockProjects.mobileApp,
      DateTime(2026, 11, 5, 16),
      participants: [MockPeople.ayesha, MockPeople.sara],
      rsvp: {MockPeople.ayesha: Rsvp.yes, MockPeople.sara: Rsvp.yes},
      agenda: 'What went well, what to change.',
    ),
    _meeting(
      huddle,
      'Design huddle',
      MockProjects.mobileApp,
      DateTime(2026, 11, 9, 9, 55),
      participants: [MockPeople.ayesha, MockPeople.sara, MockPeople.bilal],
      rsvp: {MockPeople.ayesha: Rsvp.yes},
      inApp: true,
    ),
    _meeting(
      clientDemo,
      'Client demo',
      MockProjects.mobileApp,
      DateTime(2026, 11, 9, 9, 45),
      participants: [MockPeople.ayesha, MockPeople.hamza],
      rsvp: {MockPeople.ayesha: Rsvp.yes, MockPeople.hamza: Rsvp.yes},
      inApp: true,
      startedAt: DateTime(2026, 11, 9, 9, 46),
      agenda: 'Walk the client through the new login flow.',
    ),
    _meeting(
      endedInstant,
      'Instant meeting',
      MockProjects.mobileApp,
      DateTime(2026, 11, 9, 9),
      participants: [MockPeople.ayesha, MockPeople.sara],
      inApp: true,
      instant: true,
      startedAt: DateTime(2026, 11, 9, 9),
      endedAt: DateTime(2026, 11, 9, 9, 20),
    ),
  ];

  static Meeting _meeting(
    String id,
    String title,
    String projectId,
    DateTime start, {
    int minutes = 60,
    String organizer = MockPeople.tariq,
    List<String> participants = const [],
    Map<String, Rsvp> rsvp = const {},
    MeetingStatus status = MeetingStatus.scheduled,
    String agenda = '',
    String? link,
    String? location,
    bool inApp = false,
    bool instant = false,
    DateTime? startedAt,
    DateTime? endedAt,
  }) => Meeting(
    id: id,
    title: title,
    agenda: agenda,
    projectId: projectId,
    organizerId: organizer,
    startAt: start,
    endAt: start.add(Duration(minutes: minutes)),
    link: link,
    location: location,
    participantIds: [organizer, ...participants],
    rsvp: rsvp,
    status: status,
    scheduleVersion: 0,
    createdAt: DateTime(2026, 11, 1),
    inApp: inApp,
    instant: instant,
    startedAt: startedAt,
    endedAt: endedAt,
  );
}
