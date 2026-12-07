import 'package:flutter/material.dart';

import '../../../../core/widgets/user_avatar.dart';
import '../../data/meeting_room_controller.dart';

/// The call's participant tiles, sized by how many there are:
/// 1 → one full tile; 2 → split (stacked in portrait, side by side in
/// landscape); 3–4 → 2×2; more → a scrolling grid (2 / 3 / 4 columns by
/// width).
class CallGrid extends StatelessWidget {
  const CallGrid({super.key, required this.tiles, required this.controller});

  final List<CallParticipant> tiles;
  final MeetingRoomController controller;

  static const _gap = 8.0;

  Widget _tile(CallParticipant p) =>
      ParticipantTile(participant: p, controller: controller);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final portrait = box.maxHeight >= box.maxWidth;
        final n = tiles.length;
        if (n == 0) return const SizedBox.shrink();
        if (n == 1) {
          return KeyedSubtree(
            key: const ValueKey('call-grid-1'),
            child: _tile(tiles.first),
          );
        }
        if (n == 2) {
          return Flex(
            key: const ValueKey('call-grid-2'),
            direction: portrait ? Axis.vertical : Axis.horizontal,
            children: [
              Expanded(child: _tile(tiles[0])),
              const SizedBox(width: _gap, height: _gap),
              Expanded(child: _tile(tiles[1])),
            ],
          );
        }
        if (n <= 4) {
          Widget row(List<CallParticipant> ps) => Expanded(
            child: Row(
              children: [
                for (final (i, p) in ps.indexed) ...[
                  if (i > 0) const SizedBox(width: _gap),
                  Expanded(child: _tile(p)),
                ],
              ],
            ),
          );
          return Column(
            key: const ValueKey('call-grid-4'),
            children: [
              row(tiles.sublist(0, 2)),
              const SizedBox(height: _gap),
              row(tiles.sublist(2)),
            ],
          );
        }
        final columns = box.maxWidth >= 900
            ? 4
            : box.maxWidth >= 600
            ? 3
            : 2;
        return GridView.builder(
          key: const ValueKey('call-grid-scroll'),
          itemCount: n,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: _gap,
            crossAxisSpacing: _gap,
            childAspectRatio: portrait ? 3 / 4 : 4 / 3,
          ),
          itemBuilder: (context, i) => _tile(tiles[i]),
        );
      },
    );
  }
}

/// One person: their video, or their avatar (photo or initials) when the
/// camera is off; name label with a muted-mic icon; an accent border while
/// they speak.
class ParticipantTile extends StatelessWidget {
  const ParticipantTile({
    super.key,
    required this.participant,
    required this.controller,
    this.small = false,
  });

  final CallParticipant participant;
  final MeetingRoomController controller;

  /// The self-view: no name label, a smaller avatar.
  final bool small;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final p = participant;
    final label = p.isLocal ? 'You' : p.name;
    return Container(
      key: ValueKey('call-tile-${p.identity}${small ? '-self' : ''}'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(small ? 12 : 16),
        border: Border.all(
          color: p.speaking ? colors.secondary : colors.outline,
          width: p.speaking ? 3 : 1,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (p.hasVideo)
            controller.videoView(p, mirror: p.isLocal && !p.screenSharing)
          else
            LayoutBuilder(
              builder: (context, box) => Center(
                child: UserAvatar(
                  uid: p.identity,
                  name: p.name,
                  size: (box.biggest.shortestSide * 0.4).clamp(28.0, 96.0),
                ),
              ),
            ),
          if (!small)
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: _NameLabel(
                  name: p.screenSharing ? '$label (presenting)' : label,
                  muted: !p.micOn,
                ),
              ),
            )
          else if (!p.micOn)
            const Positioned(right: 6, bottom: 6, child: _MutedDot()),
        ],
      ),
    );
  }
}

class _NameLabel extends StatelessWidget {
  const _NameLabel({required this.name, required this.muted});

  final String name;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (muted) ...[
            Icon(
              Icons.mic_off,
              key: const ValueKey('call-tile-muted'),
              size: 14,
              color: theme.colorScheme.error,
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MutedDot extends StatelessWidget {
  const _MutedDot();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.85),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.mic_off, size: 12, color: theme.colorScheme.error),
    );
  }
}

/// Your own small picture over the grid (bottom right).
class SelfView extends StatelessWidget {
  const SelfView({
    super.key,
    required this.participant,
    required this.controller,
    required this.portrait,
    required this.maxWidth,
  });

  final CallParticipant participant;
  final MeetingRoomController controller;
  final bool portrait;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final width = (maxWidth * 0.28).clamp(72.0, 160.0);
    return SizedBox(
      key: const ValueKey('call-self-view'),
      width: width,
      height: portrait ? width * 4 / 3 : width * 3 / 4,
      child: ParticipantTile(
        participant: participant,
        controller: controller,
        small: true,
      ),
    );
  }
}
