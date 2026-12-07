import 'package:flutter/material.dart';

import '../../application/meeting_timing.dart';
import '../../data/meeting.dart';
import 'meeting_join_button.dart';
import 'meeting_pills.dart';

/// One meeting in the list: status pills (Today / Starting soon,
/// In ProTrack) with my RSVP on the right, title, date and time, project and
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
    final today = isMeetingToday(m, now: now);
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
                  if (soon || today) MeetingTimingPill(startingSoon: soon),
                  if (m.inApp) const InAppMeetingPill(),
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
                ),
              ),
              const SizedBox(height: 8),
              _Line(
                icon: Icons.schedule,
                text: formatMeetingStart(m.startAt),
                style: muted,
              ),
              const SizedBox(height: 4),
              // Wraps the participant count under the project on narrow
              // phones / large text instead of overflowing.
              Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [
                  if (projectName.isNotEmpty)
                    _Line(
                      icon: Icons.folder_outlined,
                      text: projectName,
                      style: muted,
                    ),
                  _Line(
                    icon: Icons.group_outlined,
                    text:
                        '$count ${count == 1 ? 'participant' : 'participants'}',
                    style: muted,
                  ),
                ],
              ),
              // In-app meetings: Join / Start meeting (or why not yet).
              if (m.inApp) ...[
                const SizedBox(height: 12),
                MeetingJoinButton(
                  meeting: m,
                  uid: uid,
                  now: now,
                  compact: true,
                ),
              ],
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
