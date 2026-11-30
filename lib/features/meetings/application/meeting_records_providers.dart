import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../projects/application/projects_providers.dart';
import '../data/meeting.dart';
import '../data/meeting_record.dart';
import '../data/meeting_record_repository.dart';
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

/// The meetings I host (from the already-loaded meetings list), newest
/// first.
final hostedMeetingsProvider = Provider<AsyncValue<List<Meeting>>>((ref) {
  final me = ref.watch(currentUidProvider);
  return ref
      .watch(myMeetingsProvider)
      .whenData(
        (all) =>
            [for (final m in all) if (m.organizerId == me) m]
              ..sort((a, b) => b.startAt.compareTo(a.startAt)),
      );
});

/// A record can be added once the meeting has ended or was cancelled
/// (the rules check the same on create).
bool canAddRecord(Meeting m, {required DateTime now}) =>
    m.isCancelled || isMeetingPast(m, now: now);

/// [meetings] whose title contains [query] (case-insensitive).
List<Meeting> searchMeetings(List<Meeting> meetings, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return meetings;
  return [for (final m in meetings) if (m.title.toLowerCase().contains(q)) m];
}
