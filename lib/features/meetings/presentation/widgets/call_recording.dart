import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/meeting_recording.dart';

/// The host's confirmation before recording starts.
Future<bool> confirmStartRecording(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('recording-confirm'),
        title: const Text('Start recording this meeting?'),
        content: const Text(
          'Everyone in the call will be notified. The audio is saved on the '
          'laptop that runs the recorder.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('recording-confirm-start'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Start recording'),
          ),
        ],
      ),
    ) ??
    false;

/// The host leaves (without ending the meeting) while recording.
Future<bool> confirmStopAndLeave(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('recording-stop-leave-dialog'),
        title: const Text('Stop recording and leave?'),
        content: const Text('The recording is saved to Meeting records.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('recording-stop-leave'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Stop and leave'),
          ),
        ],
      ),
    ) ??
    false;

/// A participant's notice when the host starts recording (or when they join
/// a call that is being recorded). True = "Leave meeting".
Future<bool> showRecordingStartedDialog(
  BuildContext context, {
  required String hostName,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        key: const ValueKey('recording-notice'),
        icon: Icon(
          Icons.fiber_manual_record,
          color: Theme.of(context).colorScheme.error,
        ),
        title: const Text('This meeting is being recorded'),
        content: Text("$hostName started recording this meeting's audio."),
        actions: [
          TextButton(
            key: const ValueKey('recording-notice-leave'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave meeting'),
          ),
          FilledButton(
            key: const ValueKey('recording-notice-ok'),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('OK'),
          ),
        ],
      ),
    ) ??
    false;

/// The setup steps (docs/MEETING_SETUP.md › "Audio recording").
const recorderSetupSteps =
    '1. On the host laptop: cd server/recorder, npm install, copy '
    '.env.example to .env and fill it in (LiveKit settings and the Firebase '
    'service-account file), then npm start.\n'
    '2. Put the phone and the laptop on the same Wi-Fi.\n'
    '3. Build the app with RECORDER_URL set to the laptop, e.g. '
    'http://192.168.0.23:8082 (in livekit.local.json).\n\n'
    'Everything is free. Details: docs/MEETING_SETUP.md and '
    'server/recorder/README.md.';

/// The Record button without a `RECORDER_URL` in this build.
Future<void> showRecordingNotSetUp(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) {
    var steps = false;
    return StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        key: const ValueKey('recording-not-setup'),
        title: const Text('Recording service is not set up'),
        content: SingleChildScrollView(
          child: Text(
            steps
                ? recorderSetupSteps
                : 'Recordings are made by a small free recorder that runs on '
                      "the host's laptop during the meeting. Nothing is being "
                      'recorded now.',
            key: ValueKey(
              steps ? 'recording-setup-text' : 'recording-not-setup-text',
            ),
          ),
        ),
        actions: [
          if (!steps)
            TextButton(
              key: const ValueKey('recording-setup-steps'),
              onPressed: () => setState(() => steps = true),
              child: const Text('Setup steps'),
            ),
          FilledButton(
            key: const ValueKey('recording-not-setup-ok'),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  },
);

/// "● Recording 12:34", shown to everyone in the call while recording. Its
/// own once-a-second ticker, from [since] on [clock].
class RecordingChip extends StatefulWidget {
  const RecordingChip({super.key, required this.since, required this.clock});

  final DateTime since;
  final DateTime Function() clock;

  @override
  State<RecordingChip> createState() => _RecordingChipState();
}

class _RecordingChipState extends State<RecordingChip> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final elapsed = widget.clock().difference(widget.since);
    final text = formatRecordingDuration(
      elapsed.isNegative ? Duration.zero : elapsed,
    );
    return Semantics(
      label: 'This meeting is being recorded, $text',
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('call-recording-chip'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: theme.colorScheme.error.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: theme.colorScheme.error.withValues(alpha: 0.6),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 10, color: theme.colorScheme.error),
            const SizedBox(width: 6),
            Text(
              'Recording',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              text,
              key: const ValueKey('call-recording-elapsed'),
              style: theme.textTheme.labelMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A short strip under the top bar ("Recording started …"); tap to hide.
class CallBanner extends StatelessWidget {
  const CallBanner({super.key, required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: Material(
        key: const ValueKey('call-banner'),
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onClose,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            child: Row(
              children: [
                Icon(
                  Icons.fiber_manual_record,
                  size: 16,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
                Icon(
                  Icons.close,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
