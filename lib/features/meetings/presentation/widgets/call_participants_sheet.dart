import 'package:flutter/material.dart';

import '../../../../core/widgets/role_pill.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/data/app_user.dart';
import '../../data/meeting_room_controller.dart';

/// Everyone in the call: avatar, name ("(You)" for me), Host, the
/// Admin / Member pill from their role in the meeting's project, and mic
/// and camera state. The host can ask someone to mute (a request: their
/// app mutes itself).
class CallParticipantsSheet extends StatelessWidget {
  const CallParticipantsSheet({
    super.key,
    required this.controller,
    required this.organizerId,
    required this.isHost,
    required this.roleOf,
    required this.onMuteRequest,
  });

  final MeetingRoomController controller;
  final String organizerId;
  final bool isHost;
  final UserRole? Function(String uid) roleOf;
  final ValueChanged<CallParticipant> onMuteRequest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final people = controller.participants;
        return SafeArea(
          child: Column(
            key: const ValueKey('call-participants-sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'Participants (${people.length})',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final p in people)
                      _Row(
                        participant: p,
                        host: p.identity == organizerId,
                        role: roleOf(p.identity),
                        onMute: isHost && !p.isLocal && p.micOn
                            ? () => onMuteRequest(p)
                            : null,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.participant,
    required this.host,
    required this.role,
    required this.onMute,
  });

  final CallParticipant participant;
  final bool host;
  final UserRole? role;
  final VoidCallback? onMute;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final p = participant;
    return Padding(
      key: ValueKey('call-person-${p.identity}'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          UserAvatar(uid: p.identity, name: p.name, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.isLocal ? '${p.name} (You)' : p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (host) const LabelPill(label: 'Host'),
                    if (role != null) RolePill(role: role!),
                  ],
                ),
              ],
            ),
          ),
          Icon(
            p.micOn ? Icons.mic_none : Icons.mic_off,
            size: 20,
            color: p.micOn ? muted : theme.colorScheme.error,
            semanticLabel: p.micOn ? 'Microphone on' : 'Muted',
          ),
          const SizedBox(width: 6),
          Icon(
            p.cameraOn ? Icons.videocam_outlined : Icons.videocam_off_outlined,
            size: 20,
            color: muted,
            semanticLabel: p.cameraOn ? 'Camera on' : 'Camera off',
          ),
          if (onMute != null)
            IconButton(
              key: ValueKey('call-mute-request-${p.identity}'),
              tooltip: 'Ask to mute',
              onPressed: onMute,
              icon: const Icon(Icons.volume_off_outlined),
            ),
        ],
      ),
    );
  }
}
