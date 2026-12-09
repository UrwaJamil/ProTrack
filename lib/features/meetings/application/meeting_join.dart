import '../data/meeting.dart';

/// The call opens this long before `startAt`…
const joinOpensBefore = Duration(minutes: 10);

/// …and stays open this long after `endAt` (meetings run over).
const joinClosesAfter = Duration(minutes: 30);

/// An instant meeting has no real schedule: its call stays open this long
/// after the host joined (`startedAt`), or after `startAt` while the host
/// hasn't joined yet. Also the token server's limit for instant meetings.
const instantMeetingMaxDuration = Duration(hours: 3);

/// The LiveKit room of an in-app meeting is its meeting id.
String meetingRoomName(Meeting meeting) => meeting.id;

/// When [meeting]'s call closes by itself, even if nobody ever taps "End
/// meeting for everyone" (so a stale meeting can't stay live forever):
/// - instant meetings: `startedAt` (or `startAt` before the host joins)
///   + [instantMeetingMaxDuration];
/// - scheduled meetings: `endAt` + [joinClosesAfter].
DateTime meetingClosesAt(Meeting meeting) => meeting.instant
    ? (meeting.startedAt ?? meeting.startAt).add(instantMeetingMaxDuration)
    : meeting.endAt.add(joinClosesAfter);

/// The call is over at [now]: ended for everyone (`endedAt` set) or past
/// [meetingClosesAt]. Computed on read; `endedAt` is the only stored part.
bool isMeetingEnded(Meeting meeting, {required DateTime now}) =>
    meeting.endedAt != null || now.isAfter(meetingClosesAt(meeting));

/// The host has started in-app [meeting] (`startedAt` set), nobody ended
/// it (`endedAt` null) and it hasn't expired at [now] ([meetingClosesAt]).
bool isMeetingLive(Meeting meeting, {required DateTime now}) =>
    meeting.inApp &&
    !meeting.isCancelled &&
    meeting.startedAt != null &&
    !isMeetingEnded(meeting, now: now);

/// Whether [uid] may join [meeting]'s call at [now], and if not, why.
enum MeetingJoinStatus {
  open(null),
  notInApp('Not an in-app meeting'),
  notInvited("You're not invited to this meeting"),
  gone('This meeting no longer exists'),
  tooEarly('Opens 10 minutes before the start'),
  ended('Meeting ended');

  const MeetingJoinStatus(this.reason);

  /// Shown under a disabled Join / Start button; null when open.
  final String? reason;

  bool get isOpen => this == open;
}

/// Only the organizer and the participants may join (a UI check: real
/// enforcement needs the token server, which checks the same).
bool mayJoinMeeting(Meeting meeting, String uid) =>
    uid.isNotEmpty && (meeting.isOrganizer(uid) || meeting.isParticipant(uid));

/// The join window: from [joinOpensBefore] before `startAt` until
/// [meetingClosesAt] (or until the host ends it for everyone), for in-app
/// meetings, and only for the people invited.
MeetingJoinStatus meetingJoinStatus(
  Meeting meeting,
  String uid, {
  required DateTime now,
}) {
  if (!meeting.inApp) return MeetingJoinStatus.notInApp;
  if (!mayJoinMeeting(meeting, uid)) return MeetingJoinStatus.notInvited;
  // Old cancelled docs are hidden like deleted ones.
  if (meeting.isCancelled) return MeetingJoinStatus.gone;
  if (isMeetingEnded(meeting, now: now)) return MeetingJoinStatus.ended;
  if (now.isBefore(meeting.startAt.subtract(joinOpensBefore))) {
    return MeetingJoinStatus.tooEarly;
  }
  return MeetingJoinStatus.open;
}

/// The default title of "Start instant meeting".
const instantMeetingTitle = 'Instant meeting';
