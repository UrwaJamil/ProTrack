import '../../../core/utils/date_format.dart';
import '../data/leave_request.dart';
import '../data/working_days.dart';

/// Member: the Request Leave form.
const requestLeavePath = '/member/leave/new';

/// The Request Leave form on each dashboard (Home's "Apply leave"). The
/// form is the same; Admins get their own path because `authRedirect`
/// keeps them out of `/member/*`.
String applyLeavePath({required bool adminView}) =>
    adminView ? '/leader/leave/new' : requestLeavePath;

/// Admin: Leave requests to decide (Home's "Approve requests").
const leaveManagementPath = '/leader/leave';

/// Member: balance and my requests (Home's "My leaves").
const myLeavesPath = '/member/leave';

/// Member: one of their requests.
String leaveDetailPath(String leaveId) => '/member/leave/$leaveId';

/// "12 – 14 Nov 2026" style range, or one date for a single day.
String leaveRangeLabel(DateTime from, DateTime to) =>
    dayOf(from) == dayOf(to) ? formatDate(from) : formatDateRange(from, to);

extension LeaveRequestLabels on LeaveRequest {
  String get rangeLabel => leaveRangeLabel(fromDate, toDate);
}
