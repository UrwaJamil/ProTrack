import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/widgets/shadow_card.dart';
import '../../data/leave_request.dart';
import '../../data/working_days.dart';
import '../leave_paths.dart';
import 'leave_badges.dart';

/// One of "My requests", in the Home card look (surface, 20 px radius,
/// card shadow + edge): the type icon and chip, the colored status pill,
/// the dates, working days and a one-line reason preview; tap opens the
/// leave detail.
class LeaveRequestTile extends StatelessWidget {
  const LeaveRequestTile({
    super.key,
    required this.request,
    required this.onOpen,
  });

  final LeaveRequest request;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final reason = request.reason.trim();
    return ShadowCard(
      shape: leaveCardShape(context),
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(
                          leaveTypeIcon(request.type),
                          size: 18,
                          color: theme.colorScheme.secondary,
                        ),
                        LeaveTypeChip(type: request.type),
                        LeaveStatusPill(status: request.status),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      request.rangeLabel,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      workingDaysLabel(request.workingDays),
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                    if (reason.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        reason,
                        key: const ValueKey('leave-request-reason'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// The Home card shape for Leave cards: 20 px radius with the light card
/// edge, or the dark hairline (`HomeColors.cardBorder`).
ShapeBorder leaveCardShape(BuildContext context) {
  final theme = Theme.of(context);
  final edge = theme.homeColors.cardBorder ?? theme.appShadows.cardOutline;
  return RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(20),
    side: edge == null
        ? BorderSide.none
        : BorderSide(color: edge, width: theme.homeColors.borderWidth),
  );
}
