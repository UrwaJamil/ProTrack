import 'package:cloud_firestore/cloud_firestore.dart';

import '../../notifications/data/app_notification.dart' show clipText;
import 'meeting.dart';

// `notifications/{id}` payloads for meetings (Phase 13), without
// `createdAt` (the writer adds the server timestamp). Each id is fixed per
// cause and recipient, so the rules allow it once:
// - scheduled: `meeting_scheduled_<mid>_<uid>` (the create batch);
// - rescheduled: `meeting_updated_<mid>_<version>_<uid>`, where `version`
//   is the meeting's new `scheduleVersion` (once per reschedule);
// - cancelled: `meeting_cancelled_<mid>_<uid>`, in the batch that deletes
//   the meeting (cancel = delete, before it starts);
// - started: `meeting_started_<mid>_<uid>`, in the write that sets the
//   in-app meeting's `startedAt` for the first time (the host's first
//   join).
// Every meeting notice also carries a snapshot (`meetingTitle`,
// `meetingStartAt`), so it still reads right once the meeting is gone.

const meetingScheduledType = 'meeting_scheduled';
const meetingUpdatedType = 'meeting_updated';
const meetingCancelledType = 'meeting_cancelled';
const meetingStartedType = 'meeting_started';

/// The subtitle of a `meeting_started` notice.
const meetingStartedDetail = 'Tap to join now';

String meetingScheduledNotificationId(String meetingId, String recipient) =>
    'meeting_scheduled_${meetingId}_$recipient';

String meetingUpdatedNotificationId(
  String meetingId,
  int version,
  String recipient,
) => 'meeting_updated_${meetingId}_${version}_$recipient';

String meetingCancelledNotificationId(String meetingId, String recipient) =>
    'meeting_cancelled_${meetingId}_$recipient';

String meetingStartedNotificationId(String meetingId, String recipient) =>
    'meeting_started_${meetingId}_$recipient';

/// Who hears about a meeting: every participant except the organizer.
List<String> meetingRecipients(
  Iterable<String> participantIds,
  String organizerUid,
) => [
  for (final id in {...participantIds})
    if (id != organizerUid) id,
];

/// One meeting notice. [detail] is the meeting's (new) date and time.
Map<String, dynamic> meetingNotification({
  required String type,
  required String recipient,
  required String organizerUid,
  required String organizerName,
  required String meetingTitle,
  required String projectId,
  required String meetingId,
  required String detail,
  DateTime? meetingStartAt,
}) {
  final title = clipText(meetingTitle, 100);
  return {
    'userId': recipient,
    'senderId': organizerUid,
    'type': type,
    'projectId': projectId,
    'meetingId': meetingId,
    'message': switch (type) {
      meetingScheduledType => '${clipText(organizerName, 60)} scheduled $title',
      meetingUpdatedType => '$title was rescheduled',
      meetingStartedType => '${clipText(organizerName, 60)} started $title',
      _ => '$title was cancelled',
    },
    'detail': clipText(detail, 140),
    'meetingTitle': title,
    if (meetingStartAt != null)
      'meetingStartAt': Timestamp.fromDate(meetingStartAt.toUtc()),
    'read': false,
  };
}

/// Cancelling = deleting the meeting (before it starts). The batch: the
/// meeting doc's delete plus, for each participant but the organizer, a
/// `meeting_cancelled` notice (fixed id) with the title and original start,
/// so it renders without the meeting. Without `createdAt` (the writer adds
/// the server timestamp).
typedef MeetingCancelWrites = ({
  String meetingPath,
  Map<String, Map<String, dynamic>> notices,
});

MeetingCancelWrites meetingCancelWrites(
  Meeting meeting, {
  required String organizerName,
  required String detail,
}) => (
  meetingPath: 'meetings/${meeting.id}',
  notices: {
    for (final uid in meetingRecipients(
      meeting.participantIds,
      meeting.organizerId,
    ))
      meetingCancelledNotificationId(meeting.id, uid): meetingNotification(
        type: meetingCancelledType,
        recipient: uid,
        organizerUid: meeting.organizerId,
        organizerName: organizerName,
        meetingTitle: meeting.title,
        projectId: meeting.projectId,
        meetingId: meeting.id,
        detail: detail,
        meetingStartAt: meeting.startAt,
      ),
  },
);

/// The host's first join of in-app meeting [meeting]: a `meeting_started`
/// notice per participant but the organizer (fixed id), keyed by id,
/// written in the same write as `startedAt` (the rules check it with
/// `getAfter`). Without `createdAt` (the writer adds the server
/// timestamp). [hostName] falls back to "The host".
Map<String, Map<String, dynamic>> meetingStartedNotices(
  Meeting meeting, {
  required String hostName,
}) {
  final name = hostName.trim().isEmpty ? 'The host' : hostName.trim();
  return {
    for (final uid in meetingRecipients(
      meeting.participantIds,
      meeting.organizerId,
    ))
      meetingStartedNotificationId(meeting.id, uid): meetingNotification(
        type: meetingStartedType,
        recipient: uid,
        organizerUid: meeting.organizerId,
        organizerName: name,
        meetingTitle: meeting.title,
        projectId: meeting.projectId,
        meetingId: meeting.id,
        detail: meetingStartedDetail,
        meetingStartAt: meeting.startAt,
      ),
  };
}

/// Whether the organizer may still cancel (= delete) [m] at [now]: it
/// hasn't started (by the clock or, in-app, by the host joining). The
/// rules check the same.
bool canCancelMeeting(Meeting m, {required DateTime now}) =>
    !m.isCancelled && m.startAt.isAfter(now) && m.startedAt == null;
