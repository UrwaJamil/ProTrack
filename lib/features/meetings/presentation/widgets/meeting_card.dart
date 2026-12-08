import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/meeting_join.dart';
import '../../application/meeting_permissions.dart';
import '../../application/meeting_timing.dart';
import '../../data/meeting.dart';
import '../../data/meeting_repository.dart';
import 'meeting_join_button.dart';
import 'meeting_pills.dart';
import '../../../../core/widgets/shadow_card.dart';

/// One meeting in the list: status pills (Live now / Starting soon /
/// Today, In ProTrack, my RSVP or Organizer), title, date and time, project
/// and participant count; in-app meetings get Join / Start meeting, and an
/// invited participant quick Accept / Decline buttons (until it ends).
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
    final live = isMeetingLive(m, now: now);
    final soon = !live && isStartingSoon(m, now: now);
    final today = isMeetingToday(m, now: now);
    final canRsvp = MeetingPermissions(m, uid, now: now).canRsvp;
    final count = m.participantIds.length;
    final muted = theme.textTheme.labelLarge?.copyWith(
      color: colors.onSurfaceVariant,
      fontWeight: FontWeight.w600,
    );

    return ShadowCard(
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
                  if (live)
                    const LiveNowPill()
                  else if (soon || today)
                    MeetingTimingPill(startingSoon: soon),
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
              if (canRsvp) ...[
                const SizedBox(height: 10),
                RsvpQuickActions(meeting: m, uid: uid),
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

/// A participant's quick reply on a meeting card: Accept / Decline (the
/// current one filled). Same write as the detail screen's "Your response"
/// (only `rsvp.<me>`, as the rules allow).
class RsvpQuickActions extends ConsumerStatefulWidget {
  const RsvpQuickActions({super.key, required this.meeting, required this.uid});

  final Meeting meeting;
  final String uid;

  @override
  ConsumerState<RsvpQuickActions> createState() => _RsvpQuickActionsState();
}

class _RsvpQuickActionsState extends ConsumerState<RsvpQuickActions> {
  bool _saving = false;

  Future<void> _reply(Rsvp reply) async {
    if (_saving || widget.meeting.rsvpOf(widget.uid) == reply) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await ref
          .read(meetingRepositoryProvider)
          .setRsvp(widget.meeting.id, widget.uid, reply);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text("Couldn't save your response. Please try again."),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.meeting.rsvpOf(widget.uid);
    final id = widget.meeting.id;
    Widget button(Rsvp r, String label, IconData icon) {
      final selected = current == r;
      final style = ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 36)),
        visualDensity: VisualDensity.compact,
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      final key = ValueKey('meeting-rsvp-${r.value}-$id');
      final onPressed = _saving ? null : () => _reply(r);
      return selected
          ? FilledButton.tonalIcon(
              key: key,
              style: style,
              onPressed: onPressed,
              icon: Icon(icon, size: 18),
              label: Text(label),
            )
          : OutlinedButton.icon(
              key: key,
              style: style,
              onPressed: onPressed,
              icon: Icon(icon, size: 18),
              label: Text(label),
            );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        button(Rsvp.yes, 'Accept', Icons.check),
        button(Rsvp.no, 'Decline', Icons.close),
      ],
    );
  }
}
