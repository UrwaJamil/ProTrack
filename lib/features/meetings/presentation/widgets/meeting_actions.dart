import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/pill_toggle.dart';
import '../../../auth/application/auth_controller.dart';
import '../../application/meeting_permissions.dart';
import '../../application/meeting_timing.dart';
import '../../data/meeting.dart';
import '../../data/meeting_repository.dart';

/// The bottom section of Meeting detail:
/// - a participant (not the organizer): "Your response" Accept / Decline;
/// - the organizer, before the meeting starts: "Cancel meeting" (with a
///   confirm dialog), which deletes it and notifies the participants;
/// - past meetings: a read-only note.
class MeetingActions extends ConsumerStatefulWidget {
  const MeetingActions({
    super.key,
    required this.meeting,
    required this.permissions,
  });

  final Meeting meeting;
  final MeetingPermissions permissions;

  @override
  ConsumerState<MeetingActions> createState() => _MeetingActionsState();
}

class _MeetingActionsState extends ConsumerState<MeetingActions> {
  bool _saving = false;

  Future<void> _run(Future<void> Function() action, String failure) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await action();
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(failure)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _reply(Rsvp reply) {
    if (_saving || widget.meeting.rsvpOf(widget.permissions.uid) == reply) {
      return;
    }
    _run(
      () => ref
          .read(meetingRepositoryProvider)
          .setRsvp(widget.meeting.id, widget.permissions.uid, reply),
      "Couldn't save your response. Please try again.",
    );
  }

  Future<void> _cancel() async {
    final m = widget.meeting;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Cancel "${m.title}"?'),
        content: const Text(
          'The meeting is deleted for everyone and participants are '
          'notified. This can\'t be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep meeting'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel meeting'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final name = ref.read(authControllerProvider).profile?.name ?? '';
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() => _saving = true);
    try {
      await ref
          .read(meetingRepositoryProvider)
          .cancel(
            m.id,
            organizerName: name,
            detail: formatMeetingStart(m.startAt),
          );
    } on MeetingStartedException {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            "This meeting has already started, so it can't be "
            'cancelled.',
          ),
        ),
      );
      if (mounted) setState(() => _saving = false);
      return;
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text("Couldn't cancel the meeting. Please try again."),
        ),
      );
      if (mounted) setState(() => _saving = false);
      return;
    }
    // The meeting is gone: leave its detail screen.
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '"${m.title}" was deleted. Participants were '
          'notified.',
        ),
      ),
    );
    if (router.canPop()) router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.permissions;
    final m = widget.meeting;
    if (p.canRsvp) {
      return _Section(
        title: 'Your response',
        child: PillToggle<Rsvp?>(
          value: m.rsvpOf(p.uid),
          onChanged: (r) => _reply(r!),
          segments: const [
            PillSegment(value: Rsvp.yes, label: 'Accept', icon: Icons.check),
            PillSegment(value: Rsvp.no, label: 'Decline', icon: Icons.close),
          ],
        ),
      );
    }
    if (p.canCancel) {
      final error = Theme.of(context).colorScheme.error;
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: error,
          side: BorderSide(color: error.withValues(alpha: 0.6)),
        ),
        onPressed: _saving ? null : _cancel,
        icon: const Icon(Icons.event_busy_outlined),
        label: const Text('Cancel meeting'),
      );
    }
    final note = p.isPast ? 'This meeting has ended.' : null;
    if (note == null) return const SizedBox.shrink();
    return Text(
      note,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}
