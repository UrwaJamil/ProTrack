import 'package:flutter/material.dart';

import '../../data/meeting_room_controller.dart';

/// The bottom control bar: mic, camera, switch camera (phones), screen
/// share (web), the host's Record button, participants (with a count),
/// and the red leave button.
/// Wraps onto a second line instead of overflowing on tiny screens.
class CallControlBar extends StatelessWidget {
  const CallControlBar({
    super.key,
    required this.controller,
    required this.participantCount,
    required this.onParticipants,
    required this.onLeave,
    this.onRecord,
    this.recording = false,
    this.recordingBusy = false,
  });

  final MeetingRoomController controller;
  final int participantCount;
  final VoidCallback onParticipants;
  final VoidCallback onLeave;

  /// Host only: the Record button (start / stop); null hides it
  /// (participants, other Admins).
  final VoidCallback? onRecord;

  /// The host's recording is running (the button turns red: "Stop
  /// recording").
  final bool recording;

  /// Starting / stopping: the button is disabled meanwhile.
  final bool recordingBusy;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final colors = Theme.of(context).colorScheme;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 8,
      children: [
        _RoundButton(
          key: const ValueKey('call-mic'),
          icon: c.micEnabled ? Icons.mic : Icons.mic_off,
          tooltip: c.micEnabled ? 'Mute microphone' : 'Unmute microphone',
          active: c.micEnabled,
          onPressed: () => c.setMic(!c.micEnabled),
        ),
        _RoundButton(
          key: const ValueKey('call-camera'),
          icon: c.cameraEnabled ? Icons.videocam : Icons.videocam_off,
          tooltip: c.cameraEnabled ? 'Turn camera off' : 'Turn camera on',
          active: c.cameraEnabled,
          onPressed: () => c.setCamera(!c.cameraEnabled),
        ),
        if (c.canSwitchCamera)
          _RoundButton(
            key: const ValueKey('call-switch-camera'),
            icon: Icons.cameraswitch_outlined,
            tooltip: 'Switch camera',
            active: true,
            onPressed: c.cameraEnabled ? c.switchCamera : null,
          ),
        if (c.canScreenShare)
          _RoundButton(
            key: const ValueKey('call-screen-share'),
            icon: c.screenSharing
                ? Icons.stop_screen_share_outlined
                : Icons.screen_share_outlined,
            tooltip: c.screenSharing ? 'Stop presenting' : 'Present screen',
            active: !c.screenSharing,
            onPressed: () => c.setScreenShare(!c.screenSharing),
          ),
        if (onRecord case final onRecord?)
          _RoundButton(
            key: const ValueKey('call-record'),
            icon: recording ? Icons.stop : Icons.fiber_manual_record,
            tooltip: recording ? 'Stop recording' : 'Record',
            active: true,
            danger: recording,
            onPressed: recordingBusy ? null : onRecord,
          ),
        Badge(
          label: Text('$participantCount'),
          backgroundColor: colors.secondary,
          textColor: colors.onSecondary,
          child: _RoundButton(
            key: const ValueKey('call-participants'),
            icon: Icons.people_outline,
            tooltip: 'Participants',
            active: true,
            onPressed: onParticipants,
          ),
        ),
        _RoundButton(
          key: const ValueKey('call-leave'),
          icon: Icons.call_end,
          tooltip: 'Leave',
          active: true,
          danger: true,
          onPressed: onLeave,
        ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.onPressed,
    this.danger = false,
  });

  final IconData icon;
  final String tooltip;

  /// Off (muted / camera off) shows inverted, like other call apps.
  final bool active;
  final bool danger;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (bg, fg) = danger
        ? (colors.error, colors.onError)
        : active
        ? (colors.surfaceContainerHighest, colors.onSurface)
        : (colors.onSurface, colors.surface);
    return IconButton.filled(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        minimumSize: const Size(48, 48),
      ),
      icon: Icon(icon),
    );
  }
}

/// What the host's leave button offers.
enum HostLeaveChoice { leave, endForAll }

/// The host's choice: just leave, or end the meeting for everyone.
Future<HostLeaveChoice?> showHostLeaveSheet(BuildContext context) =>
    showModalBottomSheet<HostLeaveChoice>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final colors = Theme.of(context).colorScheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                key: const ValueKey('call-leave-only'),
                leading: const Icon(Icons.logout),
                title: const Text('Leave meeting'),
                subtitle: const Text('Others can carry on without you'),
                onTap: () => Navigator.of(context).pop(HostLeaveChoice.leave),
              ),
              ListTile(
                key: const ValueKey('call-end-for-all'),
                leading: Icon(Icons.call_end, color: colors.error),
                title: Text(
                  'End meeting for everyone',
                  style: TextStyle(color: colors.error),
                ),
                onTap: () =>
                    Navigator.of(context).pop(HostLeaveChoice.endForAll),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
