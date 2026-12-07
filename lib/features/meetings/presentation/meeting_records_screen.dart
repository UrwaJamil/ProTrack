import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/state_views.dart';
import '../../profile/presentation/settings_paths.dart';
import '../application/meeting_records_providers.dart';
import '../application/meeting_timing.dart';
import '../data/meeting.dart';

/// Admin › Settings › Meeting records: the meetings I host, newest first,
/// with "Transcript added" / "No transcript" and "N recordings" badges and
/// a title search. Records are private to me (the rules refuse anyone
/// else, even participants).
class MeetingRecordsScreen extends ConsumerStatefulWidget {
  const MeetingRecordsScreen({super.key});

  @override
  ConsumerState<MeetingRecordsScreen> createState() =>
      _MeetingRecordsScreenState();
}

class _MeetingRecordsScreenState extends ConsumerState<MeetingRecordsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final meetings = ref.watch(hostedMeetingsProvider);
    final records = ref.watch(myMeetingRecordsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Meeting records')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  onChanged: (q) => setState(() => _query = q),
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: 'Search by title',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              Expanded(
                child: switch ((meetings, records)) {
                  (AsyncValue(:final value?), AsyncValue(value: final recs))
                      when !records.hasError || recs != null =>
                    _List(
                      meetings: searchMeetings(value, _query),
                      withTranscript: {
                        for (final r in (recs ?? const {}).values)
                          if (r.hasTranscript) r.meetingId,
                      },

                      empty: value.isEmpty,
                    ),
                  (AsyncValue(hasError: true), _) ||
                  (_, AsyncValue(hasError: true)) => ErrorState(
                    message: "We couldn't load your meetings.",
                    onRetry: () => ref.invalidate(myMeetingRecordsProvider),
                  ),
                  _ => const Center(child: CircularProgressIndicator()),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({
    required this.meetings,
    required this.withTranscript,
    required this.empty,
  });

  final List<Meeting> meetings;
  final Set<String> withTranscript;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    if (meetings.isEmpty) {
      return EmptyState(
        icon: Icons.event_note_outlined,
        title: empty ? 'No meetings yet' : 'No matching meetings',
        message: empty
            ? 'Meetings you schedule show up here, with their transcripts.'
            : 'Try another title.',
      );
    }
    final theme = Theme.of(context);
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: meetings.length,
      separatorBuilder: (_, _) => Divider(
        height: 1,
        thickness: 0.5,
        indent: 16,
        color: theme.colorScheme.onSurface.withValues(alpha: 0.12),
      ),
      itemBuilder: (context, i) {
        final m = meetings[i];
        final has = withTranscript.contains(m.id);
        return InkWell(
          key: ValueKey('record-row-${m.id}'),
          onTap: () => context.push(meetingRecordPath(m.id)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatMeetingStart(m.startAt)} · '
                        '${m.participantIds.length} participants',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _TranscriptBadge(added: has),
                          _RecordingCountBadge(meetingId: m.id),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// "2 recordings" / "1 recording" (hidden at 0 or while loading). One small
/// live query per visible row (`meetingRecords/{id}/recordings`).
class _RecordingCountBadge extends ConsumerWidget {
  const _RecordingCountBadge({required this.meetingId});

  final String meetingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n =
        ref.watch(meetingRecordingsProvider(meetingId)).value?.length ?? 0;
    if (n == 0) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Container(
      key: ValueKey('record-recordings-$meetingId'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.graphic_eq, size: 14, color: theme.colorScheme.secondary),
          const SizedBox(width: 4),
          Text(
            n == 1 ? '1 recording' : '$n recordings',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.secondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Transcript added" (success color) / "No transcript" (muted chip).
class _TranscriptBadge extends StatelessWidget {
  const _TranscriptBadge({required this.added});

  final bool added;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (bg, fg) = added
        ? (
            theme.appColors.success.withValues(alpha: 0.15),
            theme.appColors.success,
          )
        : (theme.appColors.chipBackground, theme.appColors.chipText);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        added ? 'Transcript added' : 'No transcript',
        style: theme.textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
