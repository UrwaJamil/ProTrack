/// Settings screens opened from the Profile tab. `/settings/...` is for
/// both roles; `/leader/...` is Admin-only (`authRedirect` sends Members
/// away from every `/leader` route).
const appearancePath = '/settings/appearance';
const changePasswordPath = '/settings/change-password';
const monthlyLeavePath = '/settings/monthly-leave';

/// Admin: every registered user but me.
const allMembersPath = '/leader/settings/team';

/// Admin: my hosted meetings' private records.
const meetingRecordsPath = '/leader/meeting-records';

String meetingRecordPath(String meetingId) => '$meetingRecordsPath/$meetingId';
