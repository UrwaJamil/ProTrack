import '../../features/meetings/data/meeting_record.dart';
import 'mock_meetings.dart';
import 'mock_people.dart';

/// Tariq hosts the mock meetings; the past "Sprint retro" has a pasted
/// transcript. His other hosted meetings (upcoming ones, and the
/// cancelled "Design sync") have none yet.
abstract final class MockMeetingRecords {
  static final all = [
    MeetingRecord(
      meetingId: MockMeetings.retro,
      organizerId: MockPeople.tariq,
      transcript:
          'Tariq: Thanks everyone, quick retro on the last sprint.\n'
          'Ayesha: The login screen shipped on time; the review loop was '
          'fast.\n'
          'Sara: Firestore rules tests caught two issues before deploy.\n'
          'Tariq: Next sprint we keep the rules tests in CI and pair on '
          'the calendar.',
      notes: 'Keep rules tests in CI. Pair on calendar next sprint.',
      createdAt: DateTime(2026, 11, 5, 17, 10),
      updatedAt: DateTime(2026, 11, 5, 17, 10),
    ),
  ];
}
