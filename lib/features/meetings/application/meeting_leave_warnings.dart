import '../../leave/data/leave_request.dart';

/// The selected participants with approved leave on [day] (from the
/// public `leaveDays` mirror). A soft warning only: it never blocks
/// scheduling.
List<String> participantsOnLeave(
  Iterable<String> participantIds,
  Iterable<LeaveDays> leave,
  DateTime day,
) {
  final d = DateTime.utc(day.year, day.month, day.day);
  bool covers(LeaveDays l) {
    final from = DateTime.utc(
      l.fromDate.year,
      l.fromDate.month,
      l.fromDate.day,
    );
    final to = DateTime.utc(l.toDate.year, l.toDate.month, l.toDate.day);
    return !d.isBefore(from) && !d.isAfter(to);
  }

  final ids = participantIds.toSet();
  return [
    for (final id in ids)
      if (leave.any((l) => l.userId == id && covers(l))) id,
  ];
}

/// "Ayesha Noor is on leave on this day" / "Ayesha Noor and Bilal
/// Siddiqui are on leave on this day" / "… and 2 others …".
String? onLeaveWarning(List<String> names) {
  if (names.isEmpty) return null;
  final who = switch (names.length) {
    1 => names[0],
    2 => '${names[0]} and ${names[1]}',
    _ =>
      '${names[0]}, ${names[1]} and ${names.length - 2} '
          '${names.length - 2 == 1 ? 'other' : 'others'}',
  };
  return '$who ${names.length == 1 ? 'is' : 'are'} on leave on this day';
}
