import 'package:flutter/material.dart';

import '../../application/meeting_timing.dart';
import '../../data/meeting.dart';
import 'meeting_pills.dart';

/// One meeting in the list: status pills (Cancelled / Today / Starting
/// soon) with my RSVP on the right, title, date and time, project and
/// participant count.
class MeetingCard extends StatelessWidget {
  const MeetingCard({
    super.key,
    required this.meeting,
    required this.uid,
    required this.now,
    required this.projectName,
    required this.onOpen,
  });

  final Meeting meeting;
  final String uid;
  final DateTime now;

  /// Empty when the project isn't known (e.g. no longer a member).
  final String projectName;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final m = meeting;
    final soon = isStartingSoon(m, now: now);
    final today = !m.isCancelled && isMeetingToday(m, now: now);
    final count = m.participantIds.length;
    final muted = theme.textTheme.labelLarge?.copyWith(
      color: colors.onSurfaceVariant,
      fontWeight: FontWeight.w600,
    );

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // One Wrap, so the pills flow onto a second line on narrow
              // phones instead of overflowing.
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (m.isCancelled) const MeetingCancelledPill(),
                  if (soon || today) MeetingTimingPill(startingSoon: soon),
                  RsvpPill(reply: m.rsvpOf(uid), organizer: m.isOrganizer(uid)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                m.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  decoration: m.isCancelled ? TextDecoration.lineThrough : null,
                  decorationColor: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              _Line(
                icon: Icons.schedule,
                text: formatMeetingStart(m.startAt),
                style: muted,
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  if (projectName.isNotEmpty)
                    Flexible(
                      child: _Line(
                        icon: Icons.folder_outlined,
                        text: projectName,
                        style: muted,
                      ),
                    ),
                  const SizedBox(width: 14),
                  _Line(
                    icon: Icons.group_outlined,
                    text:
                        '$count ${count == 1 ? 'participant' : 'participants'}',
                    style: muted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text, this.style});

  final IconData icon;
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: style?.color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }
}
