import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../projects/application/projects_providers.dart';
import '../data/meeting.dart';
import '../data/meeting_record.dart';
import '../data/meeting_record_repository.dart';
import '../data/meeting_recording.dart';
import '../data/meeting_recording_repository.dart';
import '../data/recorder_client.dart';
import '../data/recording_file_saver.dart';
import '../data/recording_player.dart';
import 'meeting_call_providers.dart';
import 'meeting_timing.dart';
import 'meetings_providers.dart';

/// No automatic retry (a rules error shows the error state at once).
Duration? _noRetry(int retryCount, Object error) => null;

/// My records, by meeting id.
final myMeetingRecordsProvider = StreamProvider<Map<String, MeetingRecord>>((
  ref,
) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const {});
  return ref
      .watch(meetingRecordRepositoryProvider)
      .watchMine(uid)
      .map((list) => {for (final r in list) r.meetingId: r});
}, retry: _noRetry);

/// One record, live; `null` until the first save.
final meetingRecordProvider = StreamProvider.autoDispose
    .family<MeetingRecord?, String>(
      (ref, meetingId) =>
          ref.watch(meetingRecordRepositoryProvider).watch(meetingId),
      retry: _noRetry,
    );

/// One meeting's audio recordings (metadata only; the files stay on the
/// recorder laptop), newest first.
final meetingRecordingsProvider = StreamProvider.autoDispose
    .family<List<MeetingRecording>, String>((ref, meetingId) {
      final uid = ref.watch(currentUidProvider);
      if (uid == null) return Stream.value(const []);
      return ref
          .watch(meetingRecordingRepositoryProvider)
          .watch(meetingId, uid);
    }, retry: _noRetry);

/// Whether the recorder laptop answers right now: null = no
/// `RECORDER_URL` in this build.
final recorderReachableProvider = FutureProvider.autoDispose<bool?>((
  ref,
) async {
  final client = ref.watch(recorderClientProvider);
  if (!client.isConfigured) return null;
  return client.health();
});

/// Message for a recorder failure on the Meeting records screens.
String recorderErrorMessage(RecorderException e) =>
    e.kind == RecorderErrorKind.unreachable
    ? recorderUnreachableHint
    : e.message;

/// Shown when the recorder laptop can't be reached from this device.
const recorderUnreachableHint =
    'Connect to the laptop that runs the recorder on the same network.';

/// Plays a downloaded recording (audioplayers; a fake in tests).
final recordingPlayerFactoryProvider = Provider<RecordingPlayer Function()>(
  (ref) => AudioplayersRecordingPlayer.new,
);

/// Saves a downloaded recording (Downloads folder / browser download).
final recordingFileSaverProvider = Provider<RecordingFileSaver>(
  (ref) => const PlatformRecordingFileSaver(),
);

/// The meetings I host (from the already-loaded meetings list), newest
/// first.
final hostedMeetingsProvider = Provider<AsyncValue<List<Meeting>>>((ref) {
  final me = ref.watch(currentUidProvider);
  return ref
      .watch(myMeetingsProvider)
      .whenData(
        (all) => [
          for (final m in all)
            if (m.organizerId == me) m,
        ]..sort((a, b) => b.startAt.compareTo(a.startAt)),
      );
});

/// A record can be added once the meeting has ended (the rules check the
/// same on create). Cancelled meetings are deleted, so they get none.
bool canAddRecord(Meeting m, {required DateTime now}) =>
    isMeetingPast(m, now: now);

/// [meetings] whose title contains [query] (case-insensitive).
List<Meeting> searchMeetings(List<Meeting> meetings, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return meetings;
  return [
    for (final m in meetings)
      if (m.title.toLowerCase().contains(q)) m,
  ];
}
