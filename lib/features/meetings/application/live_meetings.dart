import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../projects/application/projects_providers.dart';
import '../data/meeting.dart';
import 'meeting_join.dart';
import 'meetings_providers.dart';

/// How far ahead a not-yet-started meeting shows on the Live meeting card
/// (and puts the dot on the Meet tab).
const liveCardLeadTime = Duration(minutes: 10);

/// One meeting on Home's Live meeting card.
class LiveMeeting {
  const LiveMeeting(this.meeting, {required this.live, required this.now});

  final Meeting meeting;

  /// The host has started it (`startedAt` set) and it's still open.
  final bool live;
  final DateTime now;

  /// Whole minutes until the start, rounded up; 0 once the start passed.
  int get minutesToStart {
    final s = meeting.startAt.difference(now).inSeconds;
    return s <= 0 ? 0 : (s + 59) ~/ 60;
  }

  /// "Live now", "Starts in 1 min", "Starts in 8 min", "Starting now".
  String get label => live
      ? 'Live now'
      : minutesToStart == 0
      ? 'Starting now'
      : 'Starts in $minutesToStart min';
}

/// In-app meetings [uid] organizes or is invited to that are live now
/// ([isMeetingLive]: `startedAt` set, `endedAt` not set, and not past
/// [meetingClosesAt]) or about to start (from [liveCardLeadTime] before
/// `startAt` until `endAt`, host not joined yet). A meeting ended for
/// everyone, or expired, never shows. Live ones first, then by start.
/// Computed on read, never stored.
List<LiveMeeting> liveMeetings(
  Iterable<Meeting> all, {
  required String uid,
  required DateTime now,
}) {
  final out = <LiveMeeting>[];
  for (final m in all) {
    if (!m.inApp || m.isCancelled || !mayJoinMeeting(m, uid)) continue;
    if (isMeetingEnded(m, now: now)) continue;
    if (m.startedAt != null) {
      if (isMeetingLive(m, now: now)) {
        out.add(LiveMeeting(m, live: true, now: now));
      }
      continue;
    }
    final opens = m.startAt.subtract(liveCardLeadTime);
    if (!now.isBefore(opens) && now.isBefore(m.endAt)) {
      out.add(LiveMeeting(m, live: false, now: now));
    }
  }
  out.sort((a, b) {
    if (a.live != b.live) return a.live ? -1 : 1;
    return a.meeting.startAt.compareTo(b.meeting.startAt);
  });
  return out;
}

/// Ticks once a minute, so "Starts in N min" counts down and the card
/// appears / disappears on time without a rebuild from elsewhere.
final meetingMinuteTickProvider = StreamProvider.autoDispose<int>(
  (ref) => Stream.periodic(const Duration(minutes: 1), (i) => i + 1),
);

/// The Live meeting card's meetings for the signed-in user (empty while
/// loading or on error).
final liveMeetingsProvider = Provider.autoDispose<List<LiveMeeting>>((ref) {
  ref.watch(meetingMinuteTickProvider);
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return const [];
  final now = ref.watch(meetingClockProvider)();
  return liveMeetings(
    ref.watch(myMeetingsProvider).value ?? const [],
    uid: uid,
    now: now,
  );
});

/// The dot on the Meet tab: shown while the Live meeting card is.
final hasLiveMeetingProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(liveMeetingsProvider).isNotEmpty,
);
