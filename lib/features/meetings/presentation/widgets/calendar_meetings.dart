import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme.dart';
import '../../../projects/application/projects_providers.dart';
import '../../application/meeting_timing.dart';
import '../../application/meetings_providers.dart';
import '../../data/meeting.dart';
import '../meeting_paths.dart';
import 'meeting_pills.dart';

/// "Meetings on selected day" (time, title, project), above the day's
/// tasks. Shows nothing when the day has no meetings.
class CalendarDayMeetings extends ConsumerWidget {
  const CalendarDayMeetings({super.key, required this.day});

  /// Local midnight of the selected day.
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meetings = ref.watch(meetingsByDayProvider)[day] ?? const [];
    if (meetings.isEmpty) return const SizedBox.shrink();
    final names = {
      for (final p in ref.watch(myProjectsProvider).value ?? const [])
        p.id: p.name,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Meetings on selected day',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          for (final (i, m) in meetings.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            CalendarMeetingTile(
              key: ValueKey('meeting-${m.id}'),
              meeting: m,
              projectName: names[m.projectId] ?? '',
              onTap: () =>
                  context.push(meetingDetailPath(m.id, adminView: true)),
            ),
          ],
        ],
      ),
    );
  }
}

class CalendarMeetingTile extends StatelessWidget {
  const CalendarMeetingTile({
    super.key,
    required this.meeting,
    required this.projectName,
    required this.onTap,
  });

  final Meeting meeting;
  final String projectName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final m = meeting;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: theme.appColors.chipBackground,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(Icons.event_outlined, color: colors.primary),
        ),
        title: Text(
          m.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            decoration: m.isCancelled ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          [
            meetingClock(m.startAt),
            if (projectName.isNotEmpty) projectName,
          ].join(' • '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
        trailing: m.isCancelled ? const MeetingCancelledPill() : null,
      ),
    );
  }
}
