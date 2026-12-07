import '../../features/meetings/data/meeting_record.dart';
import '../../features/meetings/data/meeting_recording.dart';
import 'mock_meetings.dart';
import 'mock_people.dart';

/// Tariq hosts the mock meetings; the past "Sprint retro" has a pasted
/// transcript. His other hosted meetings (the in-app "Design huddle"
/// going on now, upcoming ones, and the cancelled "Design sync") have
/// none yet.
abstract final class MockMeetingRecords {
  /// Audio recordings of the "Sprint retro" (all three states, so the
  /// Recordings section shows each): one ready (12:30, 5.8 MB), one failed,
  /// one still recording.
  static final recordings = [
    MeetingRecording(
      id: 'rec-retro-ready',
      meetingId: MockMeetings.retro,
      organizerId: MockPeople.tariq,
      status: MeetingRecordingStatus.ready,
      startedAt: DateTime(2026, 11, 5, 16, 2),
      endedAt: DateTime(2026, 11, 5, 16, 14, 30),
      durationSec: 750,
      sizeBytes: 5800000,
      fileName: 'rec-retro-ready.ogg',
    ),
    MeetingRecording(
      id: 'rec-retro-failed',
      meetingId: MockMeetings.retro,
      organizerId: MockPeople.tariq,
      status: MeetingRecordingStatus.failed,
      startedAt: DateTime(2026, 11, 5, 16, 20),
      endedAt: DateTime(2026, 11, 5, 16, 21),
      durationSec: 41,
      sizeBytes: 160000,
      fileName: 'rec-retro-failed.ogg',
      errorCode: 'interrupted',
    ),
    MeetingRecording(
      id: 'rec-retro-live',
      meetingId: MockMeetings.retro,
      organizerId: MockPeople.tariq,
      status: MeetingRecordingStatus.recording,
      startedAt: DateTime(2026, 11, 5, 16, 30),
      fileName: 'rec-retro-live.ogg',
    ),
  ];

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
