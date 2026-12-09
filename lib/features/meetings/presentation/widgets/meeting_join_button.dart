import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/meeting_call_providers.dart';
import '../../application/meeting_join.dart';
import '../../data/livekit_config.dart';
import '../../data/meeting.dart';
import '../meeting_paths.dart';

/// "Join" (participants) or "Start meeting" (the organizer, who joins as
/// host) for an in-app meeting, opening the call. Outside the join window,
/// for people not invited, or without LiveKit settings in this build, the
/// button is disabled with a short reason under it.
class MeetingJoinButton extends ConsumerWidget {
  const MeetingJoinButton({
    super.key,
    required this.meeting,
    required this.uid,
    required this.now,
    this.compact = false,
  });

  final Meeting meeting;
  final String uid;
  final DateTime now;

  /// Smaller, for the meeting cards.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!meeting.inApp) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final configured = ref.watch(meetingsConfiguredProvider);
    final status = meetingJoinStatus(meeting, uid, now: now);
    // Ended (for everyone, or expired): no button at all, only the note.
    final hidden = status == MeetingJoinStatus.ended;
    final host = meeting.isOrganizer(uid);
    final reason = !configured && !hidden
        ? meetingsNotConfiguredMessage
        : status.reason;
    final enabled = configured && status.isOpen;
    final label = host ? 'Start meeting' : 'Join';

    final style = FilledButton.styleFrom(
      minimumSize: Size(compact ? 0 : double.infinity, compact ? 40 : 48),
      padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
    final button = FilledButton.icon(
      key: const ValueKey('meeting-join-button'),
      style: style,
      onPressed: enabled
          ? () => context.push(meetingCallPath(meeting.id))
          : null,
      icon: Icon(host ? Icons.video_call_outlined : Icons.videocam_outlined),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
    final note = reason == null
        ? null
        : Text(
            reason,
            key: const ValueKey('meeting-join-reason'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          );

    if (compact) {
      // Card: button on the left, reason beside it (wraps under it on
      // narrow phones).
      return Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [if (!hidden) button, ?note],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!hidden) button,
        if (note != null) ...[const SizedBox(height: 6), Center(child: note)],
      ],
    );
  }
}
