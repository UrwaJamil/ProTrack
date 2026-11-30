/// The Meetings list on this dashboard. What a screen allows comes from
/// the meeting itself (organizer / participant), never from the route.
String meetingsPath({required bool adminView}) =>
    adminView ? '/leader/meetings' : '/member/meetings';

String meetingDetailPath(String meetingId, {required bool adminView}) =>
    '${meetingsPath(adminView: adminView)}/$meetingId';

/// Admin-dashboard only, like `/leader/projects/new`.
const newMeetingPath = '/leader/meetings/new';

String editMeetingPath(String meetingId) => '/leader/meetings/$meetingId/edit';

/// Whether [location] is on the Admin dashboard's routes.
bool isAdminMeetingLocation(String location) => location.startsWith('/leader');
