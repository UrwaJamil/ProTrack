import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/session_role_provider.dart';
import '../../projects/application/projects_providers.dart';
import '../data/leave_request.dart';
import '../data/leave_type.dart';
import '../data/working_days.dart';
import 'leave_providers.dart';

/// The first day of [m]'s month.
DateTime monthStart(DateTime m) => DateTime(m.year, m.month);

/// The last day of [m]'s month.
DateTime monthEnd(DateTime m) => DateTime(m.year, m.month + 1, 0);

/// Whether [r] has at least one calendar day in [month].
bool overlapsMonth(LeaveRequest r, DateTime month) =>
    !dayOf(r.toDate).isBefore(monthStart(month)) &&
    !dayOf(r.fromDate).isAfter(monthEnd(month));

/// [r]'s working days inside [month]: the range clipped to the month, then
/// the app's leave-day rule ([workingDaysBetween]: Monday–Friday, minus
/// [holidays]; a half day is 0.5). Weekends never count.
num daysInMonth(
  LeaveRequest r,
  DateTime month, {
  Set<DateTime> holidays = const {},
}) {
  if (!overlapsMonth(r, month)) return 0;
  final from = dayOf(r.fromDate).isBefore(monthStart(month))
      ? monthStart(month)
      : dayOf(r.fromDate);
  final to = dayOf(r.toDate).isAfter(monthEnd(month))
      ? monthEnd(month)
      : dayOf(r.toDate);
  return workingDaysBetween(from, to, holidays: holidays, halfDay: r.halfDay);
}

/// One person's leave in a month.
class PersonMonthLeave {
  const PersonMonthLeave({
    required this.uid,
    required this.entries,
    required this.approvedDays,
  });

  final String uid;

  /// Their requests that touch the month (any status), earliest first.
  final List<LeaveRequest> entries;

  /// Approved working days inside the month.
  final num approvedDays;

  int count(LeaveStatus s) => entries.where((e) => e.status == s).length;
}

/// The Monthly leave summary for one month.
class MonthlyLeaveSummary {
  const MonthlyLeaveSummary({
    required this.month,
    required this.total,
    required this.approved,
    required this.pending,
    required this.rejected,
    required this.approvedDays,
    required this.people,
  });

  final DateTime month;
  final int total;
  final int approved;
  final int pending;
  final int rejected;
  final num approvedDays;

  /// Most approved days first, then by uid (names are applied in the UI).
  final List<PersonMonthLeave> people;
}

/// [requests] that touch [month], summarized: counts per status, approved
/// working days in the month (only approved requests count), per person.
MonthlyLeaveSummary summarizeMonth(
  List<LeaveRequest> requests,
  DateTime month, {
  Set<DateTime> holidays = const {},
}) {
  final inMonth = [
    for (final r in requests)
      if (overlapsMonth(r, month)) r,
  ]..sort((a, b) => a.fromDate.compareTo(b.fromDate));
  num approvedDaysOf(Iterable<LeaveRequest> rs) => rs
      .where((r) => r.status == LeaveStatus.approved)
      .fold<num>(
        0,
        (sum, r) => sum + daysInMonth(r, month, holidays: holidays),
      );
  final byUser = <String, List<LeaveRequest>>{};
  for (final r in inMonth) {
    byUser.putIfAbsent(r.userId, () => []).add(r);
  }
  final people =
      [
        for (final e in byUser.entries)
          PersonMonthLeave(
            uid: e.key,
            entries: e.value,
            approvedDays: approvedDaysOf(e.value),
          ),
      ]..sort((a, b) {
        final byDays = b.approvedDays.compareTo(a.approvedDays);
        return byDays != 0 ? byDays : a.uid.compareTo(b.uid);
      });
  int count(LeaveStatus s) => inMonth.where((r) => r.status == s).length;
  return MonthlyLeaveSummary(
    month: monthStart(month),
    total: inMonth.length,
    approved: count(LeaveStatus.approved),
    pending: count(LeaveStatus.pending),
    rejected: count(LeaveStatus.rejected),
    approvedDays: approvedDaysOf(inMonth),
    people: people,
  );
}

/// The month shown on Monthly leave (the current month at first).
final monthlyLeaveMonthProvider =
    NotifierProvider.autoDispose<MonthlyLeaveMonth, DateTime>(
      MonthlyLeaveMonth.new,
    );

class MonthlyLeaveMonth extends Notifier<DateTime> {
  @override
  DateTime build() => monthStart(ref.watch(todayProvider));

  void shift(int months) => state = DateTime(state.year, state.month + months);
}

/// The selected month's summary. Admins: the requests they're an approver
/// on (the leave rules allow nothing more); Members: their own.
final monthlyLeaveProvider =
    Provider.autoDispose<AsyncValue<MonthlyLeaveSummary>>((ref) {
      final month = ref.watch(monthlyLeaveMonthProvider);
      final requests = ref.watch(
        ref.watch(isAdminSessionProvider)
            ? approverLeaveRequestsProvider
            : myLeaveRequestsProvider,
      );
      // Holidays never block the summary (none while loading / on error).
      final holidays =
          ref.watch(leaveSettingsProvider).value?.holidays ??
          const <DateTime>{};
      return requests.whenData(
        (list) => summarizeMonth(list, month, holidays: holidays),
      );
    });
