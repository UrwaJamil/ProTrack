import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/data/app_user.dart';
import '../../../projects/application/projects_providers.dart';
import '../../application/live_meetings.dart';
import '../../application/meeting_call_providers.dart';
import '../../application/meeting_join.dart';
import '../../data/livekit_config.dart';
import '../meeting_paths.dart';
import '../../../../core/widgets/shadow_card.dart';

/// Home's "Live meeting" card (both roles), at the very top while an
/// in-app meeting I organize or am invited to is live or starts within 10
/// minutes ([liveMeetingsProvider]): a pulsing green dot with "Live now" /
/// "Starts in N min", the title, the host, the participants' avatars and
/// a primary button (participants: "Join"; the host: "Start meeting", or
/// "Rejoin" once started). With several, the nearest one plus "+N more",
/// which opens the Meet tab. Nothing at all otherwise.
class LiveMeetingCard extends ConsumerWidget {
  const LiveMeetingCard({super.key, required this.adminView});

  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(liveMeetingsProvider);
    if (all.isEmpty) return const SizedBox.shrink();
    final entry = all.first;
    final m = entry.meeting;
    final uid = ref.watch(currentUidProvider) ?? '';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final green = theme.appColors.success;
    final profiles =
        ref.watch(userProfilesProvider(profilesKey(m.participantIds))).value ??
        const <String, AppUser>{};
    String name(String id) => profiles[id]?.name ?? '';
    final host = m.isOrganizer(uid);
    final hostName = host
        ? 'You'
        : (name(m.organizerId).isEmpty ? 'The organizer' : name(m.organizerId));
    final configured = ref.watch(meetingsConfiguredProvider);
    final status = meetingJoinStatus(m, uid, now: entry.now);
    final enabled = configured && status.isOpen;
    final reason = !configured ? meetingsNotConfiguredMessage : status.reason;
    final label = !host
        ? 'Join'
        : m.startedAt == null
        ? 'Start meeting'
        : 'Rejoin';
    final more = all.length - 1;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ShadowCard(
        key: const ValueKey('home-live-meeting'),
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: green.withValues(alpha: 0.7), width: 1.2),
        ),
        child: InkWell(
          onTap: () =>
              context.push(meetingDetailPath(m.id, adminView: adminView)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _PulsingDot(color: green),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        entry.label,
                        key: const ValueKey('home-live-meeting-label'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: green,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (more > 0)
                      TextButton(
                        key: const ValueKey('home-live-meeting-more'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => context.go(
                          adminView ? '/leader/meet' : '/member/meet',
                        ),
                        child: Text('+$more more'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  m.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Hosted by $hostName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                // Avatars and the button wrap under each other when tight
                // (320 px, large text).
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    AvatarStack(
                      people: [
                        for (final id in m.participantIds)
                          (uid: id, name: name(id)),
                      ],
                      max: 4,
                    ),
                    FilledButton.icon(
                      key: const ValueKey('home-live-meeting-join'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: enabled
                          ? () => context.push(meetingCallPath(m.id))
                          : null,
                      icon: Icon(
                        host
                            ? Icons.video_call_outlined
                            : Icons.videocam_outlined,
                      ),
                      label: Text(label),
                    ),
                  ],
                ),
                if (!enabled && reason != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    reason,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A green pulsing dot (still when the platform asks for reduced motion).
class _PulsingDot extends StatefulWidget {
  const _PulsingDot({required this.color});

  final Color color;

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    final animate = !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (animate && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!animate && _c.isAnimating) {
      _c
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      key: const ValueKey('home-live-meeting-dot'),
      dimension: 16,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 10 + 6 * _c.value,
              height: 10 + 6 * _c.value,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withValues(alpha: 0.35 * (1 - _c.value)),
              ),
            ),
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
