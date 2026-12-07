import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_views.dart';
import '../../projects/application/projects_providers.dart';
import '../application/meeting_records_providers.dart';
import '../application/meeting_timing.dart';
import '../application/meetings_providers.dart';
import '../data/meeting.dart';
import '../data/meeting_record.dart';
import '../data/meeting_record_repository.dart';
import 'widgets/recordings_section.dart';

/// One meeting's private record (host Admin only): the transcript (pasted
/// or typed, ≤ 200,000) and notes (≤ 2,000), with Edit, Copy and Delete,
/// then the meeting's audio recordings (Play / Download / Delete; the
/// files live on the recorder laptop).
/// A record can be added once the meeting has ended. An existing record
/// stays readable / editable even if the meeting itself was deleted.
class MeetingRecordScreen extends ConsumerWidget {
  const MeetingRecordScreen({super.key, required this.meetingId});

  final String meetingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(meetingRecordProvider(meetingId));
    final meeting = ref.watch(meetingProvider(meetingId));
    return Scaffold(
      appBar: AppBar(title: const Text('Meeting record')),
      body: switch (record) {
        AsyncValue(hasValue: true, :final value) => _RecordBody(
          key: ValueKey('record-$meetingId'),
          meetingId: meetingId,
          meeting: meeting.value,
          record: value,
        ),
        AsyncValue(hasError: true) => ErrorState(
          message:
              "We couldn't load this record. Only the meeting's host "
              'can open it.',
          onRetry: () => ref.invalidate(meetingRecordProvider(meetingId)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _RecordBody extends ConsumerStatefulWidget {
  const _RecordBody({
    super.key,
    required this.meetingId,
    required this.meeting,
    required this.record,
  });

  final String meetingId;
  final Meeting? meeting;
  final MeetingRecord? record;

  @override
  ConsumerState<_RecordBody> createState() => _RecordBodyState();
}

class _RecordBodyState extends ConsumerState<_RecordBody> {
  final _transcript = TextEditingController();
  final _notes = TextEditingController();
  var _editing = false;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_transcript, _notes]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _transcript.dispose();
    _notes.dispose();
    super.dispose();
  }

  MeetingRecord? get _record => widget.record;

  /// Hand editing: always for a new record, else after "Edit".
  bool get _showEditor => _record == null || _editing;

  void _startEditing() {
    _transcript.text = _record?.transcript ?? '';
    _notes.text = _record?.notes ?? '';
    setState(() => _editing = true);
  }

  void _cancelEditing() => setState(() => _editing = false);

  bool get _changed =>
      _transcript.text != (_record?.transcript ?? '') ||
      _notes.text != (_record?.notes ?? '');

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final me = ref.read(currentUidProvider);
    if (me == null) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(meetingRecordRepositoryProvider)
          .save(
            meetingId: widget.meetingId,
            me: me,
            transcript: _transcript.text,
            notes: _notes.text,
          );
      if (!mounted) return;
      _snack('Record saved');
      setState(() => _editing = false);
    } catch (e) {
      debugPrint('meeting record save failed: ${e.runtimeType}');
      if (mounted) _snack("Couldn't save the record. Try again.");
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _record?.transcript ?? ''));
    if (mounted) _snack('Transcript copied');
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this record?'),
        content: const Text('The transcript and notes are removed for good.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(meetingRecordRepositoryProvider).delete(widget.meetingId);
      if (mounted) _snack('Record deleted');
    } catch (e) {
      debugPrint('meeting record delete failed: ${e.runtimeType}');
      if (mounted) _snack("Couldn't delete the record. Try again.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.meeting;
    final now = ref.watch(meetingClockProvider)();
    final record = _record;
    // New records only once the meeting ended (rules).
    final canWrite = record != null || (m != null && canAddRecord(m, now: now));
    final slivers = <Widget>[
      SliverToBoxAdapter(child: _header(context, m)),
      if (!canWrite)
        const SliverToBoxAdapter(
          child: EmptyState(
            icon: Icons.schedule,
            title: 'Available after the meeting ends',
            message: 'Paste or type the transcript once it is over.',
          ),
        )
      else if (_showEditor)
        SliverToBoxAdapter(child: _editor(context))
      else
        SliverToBoxAdapter(child: _viewer(context, record!)),
      const SliverToBoxAdapter(child: Divider(height: 40)),
      SliverToBoxAdapter(
        child: RecordingsSection(
          meetingId: widget.meetingId,
          meetingTitle: m?.title,
        ),
      ),
    ];
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              sliver: SliverMainAxisGroup(slivers: slivers),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, Meeting? m) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          m?.title ?? 'Meeting deleted',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        if (m != null)
          Text(
            '${formatMeetingStart(m.startAt)} · '
            '${m.participantIds.length} participants',
            style: muted,
          ),
        const SizedBox(height: 4),
        Text(
          'Only you can see this record.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _viewer(BuildContext context, MeetingRecord record) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              key: const ValueKey('record-edit'),
              onPressed: _startEditing,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit'),
            ),
            OutlinedButton.icon(
              onPressed: record.transcript.isEmpty ? null : _copy,
              icon: const Icon(Icons.copy),
              label: const Text('Copy transcript'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
              ),
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete'),
            ),
          ],
        ),
        if (record.notes.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Summary / notes',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(record.notes, key: const ValueKey('record-notes-text')),
        ],
        const SizedBox(height: 16),
        Text(
          'Transcript',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        if (!record.hasTranscript)
          Text(
            'No transcript yet.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          SelectableText(
            record.transcript,
            key: const ValueKey('record-transcript-text'),
            style: theme.textTheme.bodyMedium,
          ),
      ],
    );
  }

  Widget _editor(BuildContext context) {
    final theme = Theme.of(context);
    final exists = _record != null;
    final error = validateRecord(
      transcript: _transcript.text,
      notes: _notes.text,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('record-transcript'),
          controller: _transcript,
          minLines: 8,
          maxLines: 20,
          maxLength: maxTranscriptLength,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(
            labelText: 'Transcript',
            hintText: 'Paste the transcript from Meet, Zoom, …',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('record-notes'),
          controller: _notes,
          minLines: 2,
          maxLines: 6,
          maxLength: maxRecordNotesLength,
          decoration: const InputDecoration(
            labelText: 'Summary / notes (optional)',
            alignLabelWithHint: true,
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              error,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: exists ? 'Save changes' : 'Add transcript',
          busy: _saving,
          onPressed: _changed && error == null ? _save : null,
        ),
        if (_editing) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            key: const ValueKey('record-cancel-edit'),
            onPressed: _saving ? null : _cancelEditing,
            child: const Text('Cancel'),
          ),
        ],
      ],
    );
  }
}
