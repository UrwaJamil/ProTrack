import '../../auth/data/app_user.dart';
import '../../projects/data/project.dart';
import '../data/meeting.dart';
import 'meeting_timing.dart';

/// Whether [uid] may schedule a meeting in [project]: a `leader` in its
/// `members` map (CLAUDE.md decision 1) of an active project. Firestore
/// rules enforce the same.
bool canScheduleIn(Project project, String uid) =>
    !project.isArchived && project.members[uid] == UserRole.leader;

/// What [uid] may do with [meeting] at [now]. The rules enforce the same
/// split; they don't look at the clock, so "past is read-only" is the
/// app's own choice.
class MeetingPermissions {
  const MeetingPermissions(this.meeting, this.uid, {required this.now});

  final Meeting meeting;
  final String uid;
  final DateTime now;

  bool get isOrganizer => meeting.isOrganizer(uid);

  bool get isParticipant => meeting.isParticipant(uid);

  bool get isPast => isMeetingPast(meeting, now: now);

  /// Cancelled or ended: nothing changes any more.
  bool get isReadOnly => meeting.isCancelled || isPast;

  bool get canEdit => isOrganizer && !isReadOnly;

  bool get canCancel => isOrganizer && !isReadOnly;

  /// Participants other than the organizer reply Accept / Decline.
  bool get canRsvp => isParticipant && !isOrganizer && !isReadOnly;
}
