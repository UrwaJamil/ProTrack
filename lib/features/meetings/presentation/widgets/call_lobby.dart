import 'package:flutter/material.dart';

import '../../../../core/widgets/labeled_field.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../data/meeting_room_controller.dart';

/// Before joining: camera preview (your avatar while the camera is off),
/// mic and camera toggles, your display name, "Join now" (or "Start
/// meeting" for the host) and Cancel. Side by side on wide screens,
/// stacked and scrollable on phones.
class CallLobby extends StatelessWidget {
  const CallLobby({
    super.key,
    required this.controller,
    required this.title,
    required this.uid,
    required this.name,
    required this.isHost,
    required this.joining,
    required this.error,
    required this.onJoin,
    required this.onCancel,
    this.hostWaiting = false,
  });

  /// A participant, and the host hasn't started the meeting yet: joining
  /// still works; the call waits for the host.
  final bool hostWaiting;

  final MeetingRoomController controller;
  final String title;
  final String uid;
  final TextEditingController name;
  final bool isHost;
  final bool joining;

  /// Device or connection problem to show above the button.
  final String? error;
  final VoidCallback onJoin;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 700;
        final preview = _Preview(controller: controller, uid: uid, name: name);
        final form = _Form(
          controller: controller,
          title: title,
          name: name,
          isHost: isHost,
          joining: joining,
          error: error,
          onJoin: onJoin,
          onCancel: onCancel,
          hostWaiting: hostWaiting,
        );
        if (wide) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 3,
                      child: AspectRatio(aspectRatio: 16 / 10, child: preview),
                    ),
                    const SizedBox(width: 32),
                    Expanded(flex: 2, child: form),
                  ],
                ),
              ),
            ),
          );
        }
        return SingleChildScrollView(
          key: const ValueKey('call-lobby'),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(
                    aspectRatio: box.maxHeight > box.maxWidth ? 4 / 3 : 16 / 9,
                    child: preview,
                  ),
                  const SizedBox(height: 20),
                  form,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.controller,
    required this.uid,
    required this.name,
  });

  final MeetingRoomController controller;
  final String uid;
  final TextEditingController name;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final c = controller;
    final video = c.previewView();
    return Container(
      key: const ValueKey('call-lobby-preview'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.outline),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ?video,
          if (video == null)
            Center(
              child: ValueListenableBuilder(
                valueListenable: name,
                builder: (context, value, _) =>
                    UserAvatar(uid: uid, name: value.text, size: 88),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 12,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Toggle(
                  key: const ValueKey('lobby-mic'),
                  on: c.micEnabled,
                  onIcon: Icons.mic,
                  offIcon: Icons.mic_off,
                  tooltip: c.micEnabled
                      ? 'Turn microphone off'
                      : 'Turn microphone on',
                  onPressed: () => c.setPreviewMic(!c.micEnabled),
                ),
                const SizedBox(width: 16),
                _Toggle(
                  key: const ValueKey('lobby-camera'),
                  on: c.cameraEnabled,
                  onIcon: Icons.videocam,
                  offIcon: Icons.videocam_off,
                  tooltip: c.cameraEnabled
                      ? 'Turn camera off'
                      : 'Turn camera on',
                  onPressed: () => c.setPreviewCamera(!c.cameraEnabled),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    super.key,
    required this.on,
    required this.onIcon,
    required this.offIcon,
    required this.tooltip,
    required this.onPressed,
  });

  final bool on;
  final IconData onIcon;
  final IconData offIcon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton.filled(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: on ? colors.surface : colors.error,
        foregroundColor: on ? colors.onSurface : colors.onError,
        minimumSize: const Size(52, 52),
      ),
      icon: Icon(on ? onIcon : offIcon),
    );
  }
}

class _Form extends StatelessWidget {
  const _Form({
    required this.controller,
    required this.title,
    required this.name,
    required this.isHost,
    required this.joining,
    required this.error,
    required this.onJoin,
    required this.onCancel,
    required this.hostWaiting,
  });

  final bool hostWaiting;
  final MeetingRoomController controller;
  final String title;
  final TextEditingController name;
  final bool isHost;
  final bool joining;
  final String? error;
  final VoidCallback onJoin;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          isHost ? 'Ready to start?' : 'Ready to join?',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (hostWaiting) ...[
          const SizedBox(height: 12),
          Row(
            key: const ValueKey('call-lobby-host-waiting'),
            children: [
              Icon(
                Icons.hourglass_empty,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "The host hasn't started yet. You can join and wait.",
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        LabeledField(
          label: 'Your name',
          child: TextField(
            key: const ValueKey('call-display-name'),
            controller: name,
            enabled: !joining,
            maxLength: 60,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.person_outline),
              hintText: 'How others see you',
              counterText: '',
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(
            error!,
            key: const ValueKey('call-lobby-error'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: 20),
        PrimaryButton(
          key: const ValueKey('call-join-now'),
          label: isHost ? 'Start meeting' : 'Join now',
          busy: joining,
          onPressed: onJoin,
        ),
        const SizedBox(height: 8),
        TextButton(
          key: const ValueKey('call-cancel'),
          onPressed: joining ? null : onCancel,
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
