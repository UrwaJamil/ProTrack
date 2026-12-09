import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/utils/relative_time.dart';
import '../../../meetings/application/meeting_timing.dart';
import '../../data/app_notification.dart';
import '../../../../core/widgets/shadow_card.dart';

/// Icon per type, so a notice doesn't rely on its text alone.
IconData notificationIcon(NotificationType type) => switch (type) {
  NotificationType.helpRequested => Icons.support_outlined,
  NotificationType.helpAccepted => Icons.handshake_outlined,
  NotificationType.taskBlocked => Icons.block,
  NotificationType.commentAdded => Icons.chat_bubble_outline,
  NotificationType.leaveRequested => Icons.event_note_outlined,
  NotificationType.leaveApproved => Icons.event_available_outlined,
  NotificationType.leaveRejected => Icons.event_busy_outlined,
  NotificationType.meetingScheduled => Icons.event_outlined,
  NotificationType.meetingUpdated => Icons.update,
  NotificationType.meetingCancelled => Icons.event_busy,
  NotificationType.meetingStarted => Icons.video_call,
};

/// The meeting types, whose subtitle is the meeting itself.
bool isMeetingNotification(NotificationType type) => switch (type) {
  NotificationType.meetingScheduled ||
  NotificationType.meetingUpdated ||
  NotificationType.meetingCancelled ||
  NotificationType.meetingStarted => true,
  _ => false,
};

/// One notice (mocks 01 / 03): icon in a circle (with a dot while
/// unread), message, a subtitle (the comment quoted; for meetings the
/// meeting's title and start, or "Tap to join now" once it started; else
/// [detail] or the project name) and the relative time. Unread notices are
/// tinted.
class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.notification,
    required this.now,
    required this.onTap,
    this.projectName,
    this.meetingEnded = false,
  });

  /// A `meeting_started` notice whose meeting has ended: "Ended" instead
  /// of the join hint (tapping opens the detail, not the call).
  final bool meetingEnded;

  final AppNotification notification;
  final DateTime now;
  final String? projectName;

  /// Marks the notice read and opens its target, if any.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final n = notification;
    final unread = !n.read;
    final subtitle = _subtitle();

    return Semantics(
      label: unread ? 'Unread' : null,
      child: ShadowCard(
        margin: EdgeInsets.zero,
        color: unread ? theme.appColors.chipBackground : null,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Icon(type: n.type, unread: unread),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        n.message,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: unread
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontStyle: n.type == NotificationType.commentAdded
                                ? FontStyle.italic
                                : null,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatRelativeTime(n.createdAt, now: now),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _subtitle() {
    final n = notification;
    final detail = n.detail;
    if (n.type == NotificationType.meetingStarted) {
      if (meetingEnded) {
        final title = n.meetingTitle;
        return title == null || title.isEmpty ? 'Ended' : '$title · Ended';
      }
      return detail == null || detail.isEmpty ? 'Tap to join now' : detail;
    }
    if (isMeetingNotification(n.type)) {
      final start = n.meetingStartAt;
      final when = start != null
          ? formatMeetingStart(start)
          : (detail == null || detail.isEmpty ? null : detail);
      final title = n.meetingTitle;
      final parts = [if (title != null && title.isNotEmpty) title, ?when];
      return parts.isEmpty ? projectName : parts.join(' · ');
    }
    if (notification.type == NotificationType.commentAdded &&
        detail != null &&
        detail.isNotEmpty) {
      return '“$detail”';
    }
    final parts = [
      ?projectName,
      if (detail != null && detail.isNotEmpty) detail,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

class _Icon extends StatelessWidget {
  const _Icon({required this.type, required this.unread});

  final NotificationType type;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SizedBox(
      width: 40,
      height: 40,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: unread ? colors.primary : colors.surfaceContainer,
              shape: BoxShape.circle,
              border: Border.all(color: colors.outline),
            ),
            child: Icon(
              notificationIcon(type),
              size: 20,
              color: unread ? colors.onPrimary : colors.onSurfaceVariant,
            ),
          ),
          if (unread)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                key: const ValueKey('unread-dot'),
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: colors.secondary,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.surface, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
