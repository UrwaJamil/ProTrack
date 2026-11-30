import '../../notifications/data/app_notification.dart' show clipText;

// `notifications/{id}` payloads for meetings (Phase 13), without
// `createdAt` (the writer adds the server timestamp). Each id is fixed per
// cause and recipient, so the rules allow it once:
// - scheduled: `meeting_scheduled_<mid>_<uid>` (the create batch);
// - rescheduled: `meeting_updated_<mid>_<version>_<uid>`, where `version`
//   is the meeting's new `scheduleVersion` (once per reschedule);
// - cancelled: `meeting_cancelled_<mid>_<uid>` (cancelling is final).

const meetingScheduledType = 'meeting_scheduled';
const meetingUpdatedType = 'meeting_updated';
const meetingCancelledType = 'meeting_cancelled';

String meetingScheduledNotificationId(String meetingId, String recipient) =>
    'meeting_scheduled_${meetingId}_$recipient';

String meetingUpdatedNotificationId(
  String meetingId,
  int version,
  String recipient,
) => 'meeting_updated_${meetingId}_${version}_$recipient';

String meetingCancelledNotificationId(String meetingId, String recipient) =>
    'meeting_cancelled_${meetingId}_$recipient';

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
      _ => '$title was cancelled',
    },
    'detail': clipText(detail, 140),
    'read': false,
  };
}
