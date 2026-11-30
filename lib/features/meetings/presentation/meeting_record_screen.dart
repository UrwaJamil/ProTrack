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
import 'widgets/meeting_pills.dart';

/// One meeting's private record (host Admin only): the transcript
/// (pasted or typed, ≤ 50,000) and notes (≤ 2,000), with Save, Copy and
/// Delete. A new record can be added once the meeting has ended or was
/// cancelled. An existing record stays readable / editable even if the
/// meeting itself was deleted.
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
        AsyncValue(hasValue: true, :final value) => _Editor(
          key: ValueKey('editor-${value?.updatedAt}'),
          meetingId: meetingId,
          meeting: meeting.value,
          record: value,
        ),
        AsyncValue(hasError: true) => ErrorState(
          message: "We couldn't load this record. Only the meeting's host "
              'can open it.',
          onRetry: () => ref.invalidate(meetingRecordProvider(meetingId)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({
    super.key,
    required this.meetingId,
    required this.meeting,
    required this.record,
  });

  final String meetingId;
  final Meeting? meeting;
  final MeetingRecord? record;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final _transcript = TextEditingController(
    text: widget.record?.transcript ?? '',
  );
  late final _notes = TextEditingController(text: widget.record?.notes ?? '');
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _transcript.addListener(() => setState(() {}));
    _notes.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _transcript.dispose();
    _notes.dispose();
    super.dispose();
  }

  bool get _changed =>
      _transcript.text != (widget.record?.transcript ?? '') ||
      _notes.text != (widget.record?.notes ?? '');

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
      if (mounted) _snack('Record saved');
    } catch (e) {
      debugPrint('meeting record save failed: $e');
      if (mounted) _snack("Couldn't save the record. Try again.");
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _transcript.text));
    if (mounted) _snack('Transcript copied');
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this record?'),
        content: const Text(
          'The transcript and notes are removed for good.',
        ),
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
      debugPrint('meeting record delete failed: $e');
      if (mounted) _snack("Couldn't delete the record. Try again.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = widget.meeting;
    final now = ref.watch(meetingClockProvider)();
    final exists = widget.record != null;
    // New records only once the meeting ended or was cancelled (rules).
    final canWrite = exists || (m != null && canAddRecord(m, now: now));
    final error = validateRecord(
      transcript: _transcript.text,
      notes: _notes.text,
    );
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Text(
              m?.title ?? 'Meeting deleted',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (m != null)
                  Text(
                    '${formatMeetingStart(m.startAt)} · '
                    '${m.participantIds.length} participants',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (m?.isCancelled ?? false) const MeetingCancelledPill(),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Only you can see this record.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            if (!canWrite)
              const EmptyState(
                icon: Icons.schedule,
                title: 'Available after the meeting ends',
                message: 'Paste or type the transcript once it is over.',
              )
            else ...[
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
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _transcript.text.isEmpty ? null : _copy,
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy transcript'),
                    ),
                  ),
                  if (exists) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.colorScheme.error,
                        ),
                        onPressed: _delete,
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
