/// The Meetings list on this dashboard. What a screen allows comes from
/// the meeting itself (organizer / participant), never from the route.
String meetingsPath({required bool adminView}) =>
    adminView ? '/leader/meetings' : '/member/meetings';

String meetingDetailPath(String meetingId, {required bool adminView}) =>
    '${meetingsPath(adminView: adminView)}/$meetingId';

/// Admin-dashboard only, like `/leader/projects/new`.
const newMeetingPath = '/leader/meetings/new';

String editMeetingPath(String meetingId) => '/leader/meetings/$meetingId/edit';

/// "Start instant meeting" (Admin dashboard only).
const instantMeetingPath = '/leader/meetings/instant';

/// The in-app call (both roles; full screen, no bottom nav).
String meetingCallPath(String meetingId) => '/meeting/$meetingId/call';

/// Whether [location] is on the Admin dashboard's routes.
bool isAdminMeetingLocation(String location) => location.startsWith('/leader');
