import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../projects/application/projects_providers.dart';
import '../data/meeting.dart';
import '../data/meeting_repository.dart';
import 'meeting_timing.dart';

/// "Now" for meetings (Upcoming / Past, Today, Starting soon): starts at
/// `todayProvider` (the app's overridable clock — a fixed time in the dev
/// preview and tests) and moves on with real time, so a long-open app
/// doesn't freeze "Starting soon". Call it in `build`.
final meetingClockProvider = Provider<DateTime Function()>((ref) {
  final base = ref.watch(todayProvider);
  final started = DateTime.now();
  return () => base.add(DateTime.now().difference(started));
});

/// Every meeting the signed-in user is invited to (or organizes).
final myMeetingsProvider = StreamProvider<List<Meeting>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(meetingRepositoryProvider).watchMine(uid);
});

/// One meeting, live; `null` once deleted or out of reach.
final meetingProvider = StreamProvider.family<Meeting?, String>(
  (ref, id) => ref.watch(meetingRepositoryProvider).watchMeeting(id),
);

/// Meetings by local start day, for the calendar's markers and day panel.
/// Empty while loading or on error (the calendar never waits on it).
final meetingsByDayProvider = Provider<Map<DateTime, List<Meeting>>>(
  (ref) => meetingsByDay(ref.watch(myMeetingsProvider).value ?? const []),
);
