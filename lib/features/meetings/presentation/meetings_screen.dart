import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/pill_toggle.dart';
import '../../../core/widgets/state_views.dart';
import '../../calendar/application/calendar_providers.dart';
import '../../projects/application/projects_providers.dart';
import '../application/meeting_timing.dart';
import '../application/meetings_providers.dart';
import '../data/meeting.dart';
import 'meeting_paths.dart';
import 'widgets/meeting_card.dart';

/// Meetings (Phase 13), on both dashboards (`/leader/meetings`,
/// `/member/meetings`). [adminView] only picks which routes to link to and
/// whether "Schedule meeting" can show; scheduling itself needs a project
/// you lead.
class MeetingsScreen extends ConsumerWidget {
  const MeetingsScreen({super.key, required this.adminView});

  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canSchedule =
        adminView &&
        (ref.watch(ledProjectsProvider).value?.isNotEmpty ?? false);
    return Scaffold(
      appBar: AppBar(title: const Text('Meetings')),
      floatingActionButton: canSchedule
          ? FloatingActionButton.extended(
              onPressed: () => context.push(newMeetingPath),
              icon: const Icon(Icons.add),
              label: const Text('Schedule meeting'),
            )
          : null,
      body: MeetingsListBody(adminView: adminView),
    );
  }
}

enum MeetingsTab { upcoming, past }

/// Upcoming / Past toggle over the meeting cards. Cancelled meetings are
/// deleted (old cancelled docs are filtered out in `myMeetingsProvider`).
class MeetingsListBody extends ConsumerStatefulWidget {
  const MeetingsListBody({
    super.key,
    required this.adminView,
    this.bottomPadding = 104,
  });

  final bool adminView;

  /// Space under the last card for the floating buttons.
  final double bottomPadding;

  @override
  ConsumerState<MeetingsListBody> createState() => _MeetingsListBodyState();
}

class _MeetingsListBodyState extends ConsumerState<MeetingsListBody> {
  MeetingsTab _tab = MeetingsTab.upcoming;

  @override
  Widget build(BuildContext context) {
    return ref
        .watch(myMeetingsProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => ErrorState(
            message: "We couldn't load your meetings.",
            onRetry: () => ref.invalidate(myMeetingsProvider),
          ),
          data: _list,
        );
  }

  Widget _list(List<Meeting> all) {
    final now = ref.watch(meetingClockProvider)();
    final uid = ref.watch(currentUidProvider) ?? '';
    final upcoming = upcomingMeetings(all, now: now);
    final past = pastMeetings(all, now: now);
    final shown = _tab == MeetingsTab.upcoming ? upcoming : past;
    final names = {
      for (final p in ref.watch(myProjectsProvider).value ?? const [])
        p.id: p.name,
    };

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, widget.bottomPadding),
          children: [
            PillToggle<MeetingsTab>(
              value: _tab,
              onChanged: (t) => setState(() => _tab = t),
              segments: [
                PillSegment(
                  value: MeetingsTab.upcoming,
                  label: 'Upcoming (${upcoming.length})',
                  icon: Icons.event_outlined,
                ),
                PillSegment(
                  value: MeetingsTab.past,
                  label: 'Past (${past.length})',
                  icon: Icons.history,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (shown.isEmpty)
              _empty()
            else
              for (final (i, m) in shown.indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                MeetingCard(
                  key: ValueKey(m.id),
                  meeting: m,
                  uid: uid,
                  now: now,
                  projectName: names[m.projectId] ?? '',
                  onOpen: () => context.push(
                    meetingDetailPath(m.id, adminView: widget.adminView),
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }

  Widget _empty() => _tab == MeetingsTab.upcoming
      ? EmptyState(
          icon: Icons.event_available_outlined,
          title: 'No upcoming meetings',
          message: widget.adminView
              ? 'Schedule one with your project team.'
              : 'Meetings you are invited to show up here.',
        )
      : const EmptyState(
          icon: Icons.history,
          title: 'No past meetings',
          message: 'Meetings move here once they end.',
        );
}
