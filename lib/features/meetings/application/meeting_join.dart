import '../data/meeting.dart';

/// The call opens this long before `startAt`…
const joinOpensBefore = Duration(minutes: 10);

/// …and stays open this long after `endAt` (meetings run over).
const joinClosesAfter = Duration(minutes: 30);

/// The LiveKit room of an in-app meeting is its meeting id.
String meetingRoomName(Meeting meeting) => meeting.id;

/// The host has started in-app [meeting] and its call is still open at
/// [now] (until `endAt` + [joinClosesAfter]).
bool isMeetingLive(Meeting meeting, {required DateTime now}) =>
    meeting.inApp &&
    !meeting.isCancelled &&
    meeting.startedAt != null &&
    !now.isAfter(meeting.endAt.add(joinClosesAfter));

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
/// [joinClosesAfter] after `endAt`, for in-app meetings, and only for the
/// people invited.
MeetingJoinStatus meetingJoinStatus(
  Meeting meeting,
  String uid, {
  required DateTime now,
}) {
  if (!meeting.inApp) return MeetingJoinStatus.notInApp;
  if (!mayJoinMeeting(meeting, uid)) return MeetingJoinStatus.notInvited;
  // Old cancelled docs are hidden like deleted ones.
  if (meeting.isCancelled) return MeetingJoinStatus.gone;
  if (now.isBefore(meeting.startAt.subtract(joinOpensBefore))) {
    return MeetingJoinStatus.tooEarly;
  }
  if (now.isAfter(meeting.endAt.add(joinClosesAfter))) {
    return MeetingJoinStatus.ended;
  }
  return MeetingJoinStatus.open;
}

/// The default title of "Start instant meeting".
const instantMeetingTitle = 'Instant meeting';
