import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../data/leave_type.dart';
import '../../data/working_days.dart';

/// "Available Casual Leave · 8.5 days · FY 2026" (mock 02). [available]
/// is `null` for "Other", which has no balance.
class BalanceBanner extends StatelessWidget {
  const BalanceBanner({
    super.key,
    required this.type,
    required this.available,
    required this.year,
  });

  final LeaveType type;
  final num? available;
  final int year;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = available;
    // The "Remaining" stat card colors (sky), as on My leaves.
    final c = theme.leaveColors.remaining;
    return Container(
      key: const ValueKey('leave-balance-banner'),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: c.border,
          width: theme.leaveColors.borderWidth,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.hourglass_bottom_rounded, color: c.value),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  days == null
                      ? '${type.label} leave'
                      : 'Available ${type.label} Leave',
                  style: theme.textTheme.labelMedium?.copyWith(color: c.label),
                ),
                Text(
                  days == null
                      ? 'No yearly limit'
                      : '${formatDays(days)} ${days == 1 ? 'day' : 'days'}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: c.value,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          LabelPill(label: 'FY $year'),
        ],
      ),
    );
  }
}
