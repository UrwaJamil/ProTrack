import '../data/meeting.dart';
import 'meeting_join.dart';

/// How far ahead "Starting soon" shows.
const startingSoonWindow = Duration(minutes: 60);

/// Computed on read: the meeting has ended. Ended for everyone
/// (`endedAt`) is past at once; otherwise once `endAt` has passed, except
/// while its in-app call is still live (an instant meeting, or one that
/// runs over), so a live meeting never shows under Past.
bool isMeetingPast(Meeting m, {required DateTime now}) =>
    m.endedAt != null ||
    (!m.endAt.isAfter(now) && !isMeetingLive(m, now: now));

/// Starts today (local day) and hasn't ended yet.
bool isMeetingToday(Meeting m, {required DateTime now}) {
  final start = m.startAt.toLocal();
  final local = now.toLocal();
  return !isMeetingPast(m, now: now) &&
      start.year == local.year &&
      start.month == local.month &&
      start.day == local.day;
}

/// Starts within the next [startingSoonWindow] (not yet started, not
/// cancelled).
bool isStartingSoon(Meeting m, {required DateTime now}) {
  if (m.isCancelled || m.endedAt != null) return false;
  final until = m.startAt.difference(now);
  return until > Duration.zero && until <= startingSoonWindow;
}

/// Upcoming (not past), soonest first.
List<Meeting> upcomingMeetings(
  Iterable<Meeting> all, {
  required DateTime now,
}) =>
    all.where((m) => !isMeetingPast(m, now: now)).toList()
      ..sort((a, b) => a.startAt.compareTo(b.startAt));

/// Past, most recent first.
List<Meeting> pastMeetings(Iterable<Meeting> all, {required DateTime now}) =>
    all.where((m) => isMeetingPast(m, now: now)).toList()
      ..sort((a, b) => b.startAt.compareTo(a.startAt));

/// The next scheduled (not cancelled) meeting that hasn't ended, or null.
Meeting? nextMeeting(Iterable<Meeting> all, {required DateTime now}) {
  for (final m in upcomingMeetings(all, now: now)) {
    if (!m.isCancelled) return m;
  }
  return null;
}

/// Meetings by local start day (midnight, local), for the calendar.
Map<DateTime, List<Meeting>> meetingsByDay(Iterable<Meeting> all) {
  final byDay = <DateTime, List<Meeting>>{};
  for (final m in all) {
    final s = m.startAt.toLocal();
    (byDay[DateTime(s.year, s.month, s.day)] ??= []).add(m);
  }
  for (final list in byDay.values) {
    list.sort((a, b) => a.startAt.compareTo(b.startAt));
  }
  return byDay;
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "Tue, 17 Nov".
String meetingDay(DateTime t) {
  final l = t.toLocal();
  return '${_weekdays[l.weekday - 1]}, ${l.day} ${_months[l.month - 1]}';
}

/// "3:00 PM" (12-hour, no leading zero).
String meetingClock(DateTime t) {
  final l = t.toLocal();
  final hour = l.hour % 12 == 0 ? 12 : l.hour % 12;
  return '$hour:${l.minute.toString().padLeft(2, '0')} '
      '${l.hour < 12 ? 'AM' : 'PM'}';
}

/// "Today 3:00 PM", "Tomorrow 9:30 AM", else "Tue, 17 Nov 3:00 PM".
String formatMeetingShort(DateTime start, {required DateTime now}) {
  final s = start.toLocal();
  final n = now.toLocal();
  final days = DateTime.utc(
    s.year,
    s.month,
    s.day,
  ).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
  final label = switch (days) {
    0 => 'Today',
    1 => 'Tomorrow',
    _ => meetingDay(s),
  };
  return '$label ${meetingClock(s)}';
}

/// Every meeting lasts this long: the form doesn't ask for an end time.
const meetingDuration = Duration(minutes: 60);

/// The `endAt` to save: [start] + [meetingDuration], except that an edit
/// which keeps the start keeps the end it had (an older meeting with
/// another duration keeps it until its start moves).
DateTime meetingEndFor(DateTime start, {Meeting? existing}) =>
    existing != null && existing.startAt.isAtSameMomentAs(start)
    ? existing.endAt
    : start.add(meetingDuration);

/// "Tue, 17 Nov · 3:00 PM": the start only (cards, detail, notices).
String formatMeetingStart(DateTime start) =>
    '${meetingDay(start)} · ${meetingClock(start)}';
