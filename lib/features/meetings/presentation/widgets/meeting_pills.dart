import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../data/meeting.dart';

/// A [StatusPill] with an icon and a label in one color.
class _IconPill extends StatelessWidget {
  const _IconPill({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    this.background,
    this.border,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color? background;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    return StatusPill(
      background: background,
      border: border,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: color, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// "Today" (chip colors) or "Starting soon" (in-progress accent).
class MeetingTimingPill extends StatelessWidget {
  const MeetingTimingPill({super.key, required this.startingSoon});

  final bool startingSoon;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).appColors;
    return startingSoon
        ? _IconPill(
            icon: Icons.schedule,
            label: 'Starting soon',
            color: c.statusInProgressText,
            background: c.statusInProgressBackground,
          )
        : _IconPill(
            icon: Icons.today_outlined,
            label: 'Today',
            color: c.chipText,
            background: c.chipBackground,
          );
  }
}

/// "Live now": the host has started this in-app meeting and its call is
/// still open.
class LiveNowPill extends StatelessWidget {
  const LiveNowPill({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).appColors;
    return _IconPill(
      key: const ValueKey('meeting-live-pill'),
      icon: Icons.fiber_manual_record,
      label: 'Live now',
      color: c.statusCompletedText,
      background: c.statusCompletedBackground,
    );
  }
}

/// "In ProTrack": an in-app video meeting.
class InAppMeetingPill extends StatelessWidget {
  const InAppMeetingPill({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).appColors;
    return _IconPill(
      icon: Icons.videocam_outlined,
      label: 'In ProTrack',
      color: c.chipText,
      background: c.chipBackground,
    );
  }
}

/// A participant's reply: Accepted / Declined / No reply, or "Organizer"
/// for the organizer (who doesn't reply).
class RsvpPill extends StatelessWidget {
  const RsvpPill({super.key, required this.reply, this.organizer = false});

  final Rsvp? reply;
  final bool organizer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.appColors;
    if (organizer) {
      return _IconPill(
        icon: Icons.star_outline,
        label: 'Organizer',
        color: c.chipText,
        background: c.chipBackground,
      );
    }
    return switch (reply) {
      Rsvp.yes => _IconPill(
        icon: Icons.check_circle_outline,
        label: Rsvp.yes.label,
        color: c.statusCompletedText,
        background: c.statusCompletedBackground,
      ),
      Rsvp.no => _IconPill(
        icon: Icons.cancel_outlined,
        label: Rsvp.no.label,
        color: c.statusToDoText,
        background: c.statusToDoBackground,
      ),
      null => _IconPill(
        icon: Icons.help_outline,
        label: 'No reply',
        color: theme.colorScheme.onSurfaceVariant,
        border: theme.colorScheme.outline,
      ),
    };
  }
}
