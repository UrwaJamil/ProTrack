import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../data/leave_balance.dart';
import '../../data/working_days.dart';

/// Used / Remaining / Pending (My leaves): three equal colored cards in
/// the Home box families (`LeaveColors`: mint / sky / butter), 12 px
/// apart and of equal height. All three are built the same way; none is
/// highlighted. [allowance] (the yearly total of the types with a
/// balance), when known, adds "of N days" under Remaining.
class LeaveStatTiles extends StatelessWidget {
  const LeaveStatTiles({super.key, required this.balance, this.allowance});

  final LeaveBalance balance;
  final num? allowance;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).leaveColors;
    final total = allowance;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: LeaveStatCard(
              key: const ValueKey('leave-stat-used'),
              label: 'Used',
              days: balance.used,
              icon: Icons.event_available_outlined,
              colors: c.used,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: LeaveStatCard(
              key: const ValueKey('leave-stat-remaining'),
              label: 'Remaining',
              days: balance.remaining,
              icon: Icons.hourglass_bottom_rounded,
              colors: c.remaining,
              caption: total == null
                  ? null
                  : 'of ${formatDays(total)} ${total == 1 ? 'day' : 'days'}',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: LeaveStatCard(
              key: const ValueKey('leave-stat-pending'),
              label: 'Pending',
              days: balance.pending,
              icon: Icons.schedule_rounded,
              colors: c.pending,
            ),
          ),
        ],
      ),
    );
  }
}

/// One stat card: icon, label, big number, "days" (or [caption]). 20 px
/// radius, 1.2 px accent border and the card shadow on the outer box.
class LeaveStatCard extends StatelessWidget {
  const LeaveStatCard({
    super.key,
    required this.label,
    required this.days,
    required this.icon,
    required this.colors,
    this.caption,
  });

  final String label;
  final num days;
  final IconData icon;
  final LeaveStatColors colors;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = days == 1 ? 'day' : 'days';
    Widget fit(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);
    return Semantics(
      container: true,
      label: '$label: ${formatDays(days)} $unit',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: colors.border,
            width: theme.leaveColors.borderWidth,
          ),
          boxShadow: theme.appShadows.card,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: colors.value),
            const SizedBox(height: 6),
            fit(
              Text(
                label,
                maxLines: 1,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.label,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            const SizedBox(height: 2),
            fit(
              Text(
                formatDays(days),
                maxLines: 1,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: colors.value,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            fit(
              Text(
                caption ?? unit,
                maxLines: 1,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.label,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
