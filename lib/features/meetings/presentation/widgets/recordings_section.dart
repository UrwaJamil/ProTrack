import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme.dart';
import '../../application/meeting_call_providers.dart';
import '../../application/meeting_records_providers.dart';
import '../../application/meeting_timing.dart';
import '../../data/meeting_recording.dart';
import '../../data/recorder_client.dart';
import 'recording_player_sheet.dart';

/// "Recordings" on a meeting's record screen: the meeting's audio
/// recordings (live metadata, newest first) with Play, Download and Delete.
/// The files live on the recorder laptop, so the actions need it reachable;
/// the list itself always shows.
class RecordingsSection extends ConsumerStatefulWidget {
  const RecordingsSection({
    super.key,
    required this.meetingId,
    required this.meetingTitle,
  });

  final String meetingId;
  final String? meetingTitle;

  @override
  ConsumerState<RecordingsSection> createState() => _RecordingsSectionState();
}

class _RecordingsSectionState extends ConsumerState<RecordingsSection> {
  /// Files already downloaded this visit (Play then Download: one fetch).
  final _bytes = <String, Uint8List>{};

  /// recordingId -> download progress (0..1, or null = unknown size).
  final _progress = <String, double?>{};
  final _deleting = <String>{};

  void _snack(String text, {SnackBarAction? action}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text), action: action));

  Future<Uint8List?> _fetch(MeetingRecording r) async {
    final cached = _bytes[r.id];
    if (cached != null) return cached;
    setState(() => _progress[r.id] = 0);
    try {
      final bytes = await ref
          .read(recorderClientProvider)
          .download(
            widget.meetingId,
            r.id,
            onProgress: (got, total) {
              if (!mounted) return;
              final t = total ?? (r.sizeBytes > 0 ? r.sizeBytes : null);
              setState(
                () =>
                    _progress[r.id] = t == null ? null : (got / t).clamp(0, 1),
              );
            },
          );
      _bytes[r.id] = bytes;
      return bytes;
    } on RecorderException catch (e) {
      if (mounted) {
        if (e.kind == RecorderErrorKind.unreachable) {
          ref.invalidate(recorderReachableProvider);
        }
        _snack(recorderErrorMessage(e));
      }
      return null;
    } finally {
      if (mounted) setState(() => _progress.remove(r.id));
    }
  }

  Future<void> _play(MeetingRecording r) async {
    final bytes = await _fetch(r);
    if (bytes == null || !mounted) return;
    await showRecordingPlayer(
      context,
      bytes: bytes,
      title: _titleOf(r),
      knownDuration: r.duration,
      playerFactory: ref.read(recordingPlayerFactoryProvider),
    );
  }

  Future<void> _download(MeetingRecording r) async {
    final bytes = await _fetch(r);
    if (bytes == null || !mounted) return;
    try {
      final where = await ref
          .read(recordingFileSaverProvider)
          .save(bytes, _fileNameOf(r));
      if (mounted) _snack('Saved to $where');
    } catch (e) {
      debugPrint('recording save failed: ${e.runtimeType}');
      if (mounted) _snack("Couldn't save the file. Try again.");
    }
  }

  Future<void> _delete(MeetingRecording r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('recording-delete-dialog'),
        title: const Text('Delete this recording?'),
        content: const Text(
          'The audio file is deleted from the recorder laptop for good.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('recording-delete-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _deleting.add(r.id));
    try {
      await ref.read(recorderClientProvider).delete(widget.meetingId, r.id);
      _bytes.remove(r.id);
      if (mounted) _snack('Recording deleted');
    } on RecorderException catch (e) {
      if (mounted) {
        if (e.kind == RecorderErrorKind.unreachable) {
          ref.invalidate(recorderReachableProvider);
        }
        _snack(recorderErrorMessage(e));
      }
    } finally {
      if (mounted) setState(() => _deleting.remove(r.id));
    }
  }

  String _titleOf(MeetingRecording r) {
    final at = r.startedAt;
    return at == null ? 'Recording' : 'Recording · ${formatMeetingStart(at)}';
  }

  /// "Sprint review 2026-11-17 15-02.ogg" (safe characters only).
  String _fileNameOf(MeetingRecording r) {
    final title = (widget.meetingTitle ?? 'Meeting')
        .replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '')
        .trim();
    final at = r.startedAt;
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = at == null
        ? r.id
        : '${at.year}-${two(at.month)}-${two(at.day)} '
              '${two(at.hour)}-${two(at.minute)}';
    return '${title.isEmpty ? 'Meeting' : title} $stamp.ogg';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recordings = ref.watch(meetingRecordingsProvider(widget.meetingId));
    final reachable = ref.watch(recorderReachableProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Recordings',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Audio recorded in the call is saved on the laptop that runs the '
          'recorder.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        switch (reachable) {
          AsyncValue(hasValue: true, value: null) => const _Notice(
            key: ValueKey('recorder-not-setup'),
            icon: Icons.info_outline,
            text: 'Recording service is not set up on this device.',
          ),
          AsyncValue(hasValue: true, value: false) => _Notice(
            key: const ValueKey('recorder-unreachable'),
            icon: Icons.wifi_off,
            text: recorderUnreachableHint,
            warning: true,
            onRetry: () => ref.invalidate(recorderReachableProvider),
          ),
          _ => const SizedBox.shrink(),
        },
        switch (recordings) {
          AsyncValue(:final value?) when value.isEmpty => Padding(
            key: const ValueKey('recordings-empty'),
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No recordings yet. The host can press Record during an '
              'in-app call.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          AsyncValue(:final value?) => Column(
            children: [
              for (final r in value)
                _RecordingRow(
                  key: ValueKey('recording-${r.id}'),
                  recording: r,
                  progress: _progress.containsKey(r.id)
                      ? (_progress[r.id] ?? -1)
                      : null,
                  deleting: _deleting.contains(r.id),
                  canUseFiles: reachable.value != null,
                  onPlay: () => _play(r),
                  onDownload: () => _download(r),
                  onDelete: () => _delete(r),
                ),
            ],
          ),
          AsyncValue(hasError: true) => _Notice(
            key: const ValueKey('recordings-error'),
            icon: Icons.error_outline,
            text: "We couldn't load the recordings.",
            warning: true,
            onRetry: () =>
                ref.invalidate(meetingRecordingsProvider(widget.meetingId)),
          ),
          _ => const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator()),
          ),
        },
      ],
    );
  }
}

/// One recording: when, how long, how big, status, actions.
class _RecordingRow extends StatelessWidget {
  const _RecordingRow({
    super.key,
    required this.recording,
    required this.progress,
    required this.deleting,
    required this.canUseFiles,
    required this.onPlay,
    required this.onDownload,
    required this.onDelete,
  });

  final MeetingRecording recording;

  /// null = not downloading; -1 = downloading, unknown size; 0..1 = done.
  final double? progress;
  final bool deleting;

  /// False without a RECORDER_URL (the actions can't work at all).
  final bool canUseFiles;
  final VoidCallback onPlay;
  final VoidCallback onDownload;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = recording;
    final busy = progress != null || deleting;
    final at = r.startedAt;
    final details = switch (r.status) {
      MeetingRecordingStatus.recording => 'In progress',
      _ =>
        '${formatRecordingDuration(r.duration)} · '
            '${formatRecordingSize(r.sizeBytes)}',
    };
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 10),
                child: Icon(
                  Icons.graphic_eq,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      at == null ? 'Just now' : formatMeetingStart(at),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      details,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              RecordingStatusBadge(status: r.status),
            ],
          ),
          if (progress != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, right: 4),
              child: LinearProgressIndicator(
                key: ValueKey('recording-progress-${r.id}'),
                value: progress! < 0 ? null : progress,
                semanticsLabel: 'Downloading recording',
              ),
            ),
          if (r.status != MeetingRecordingStatus.recording)
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                if (r.isReady) ...[
                  TextButton.icon(
                    key: ValueKey('recording-play-${r.id}'),
                    onPressed: busy || !canUseFiles ? null : onPlay,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Play'),
                  ),
                  TextButton.icon(
                    key: ValueKey('recording-download-${r.id}'),
                    onPressed: busy || !canUseFiles ? null : onDownload,
                    icon: const Icon(Icons.download),
                    label: const Text('Download'),
                  ),
                ],
                TextButton.icon(
                  key: ValueKey('recording-delete-${r.id}'),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: busy || !canUseFiles ? null : onDelete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                ),
              ],
            )
          else
            const SizedBox(height: 4),
        ],
      ),
    );
  }
}

/// "Recording…" (red) / "Ready" (success) / "Failed" (error tint).
class RecordingStatusBadge extends StatelessWidget {
  const RecordingStatusBadge({super.key, required this.status});

  final MeetingRecordingStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (bg, fg) = switch (status) {
      MeetingRecordingStatus.ready => (
        theme.appColors.success.withValues(alpha: 0.15),
        theme.appColors.success,
      ),
      MeetingRecordingStatus.recording => (
        theme.colorScheme.error.withValues(alpha: 0.12),
        theme.colorScheme.error,
      ),
      MeetingRecordingStatus.failed => (
        theme.appColors.chipBackground,
        theme.colorScheme.error,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    super.key,
    required this.icon,
    required this.text,
    this.warning = false,
    this.onRetry,
  });

  final IconData icon;
  final String text;
  final bool warning;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = warning
        ? theme.appColors.warning
        : theme.colorScheme.onSurfaceVariant;
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
