import 'package:flutter/material.dart';

import 'unread_count_badge.dart';

/// Avatar size in the Chats list, and where the divider starts (after the
/// avatar, like WhatsApp): side padding + avatar + gap.
const chatAvatarSize = 52.0;
const _sidePadding = 16.0;
const _gap = 12.0;
const chatDividerIndent = _sidePadding + chatAvatarSize + _gap;

/// The hairline between two chats: `onSurface` at alpha 0.12, so a subtle
/// dark line in the light theme and a light line in the dark theme.
Color chatDividerColor(ThemeData theme) =>
    theme.colorScheme.onSurface.withValues(alpha: 0.12);

/// The thin, inset divider between Chats list rows.
class ChatDivider extends StatelessWidget {
  const ChatDivider({super.key});

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 0.5,
    indent: chatDividerIndent,
    color: chatDividerColor(Theme.of(context)),
  );
}

/// One WhatsApp-style row of the Chats list, flat on the page background
/// (no card, no tint): avatar, name (bold, one line), preview below (one
/// line), relative time top-right and the unread count below it. Unread
/// rows have a bold name / preview and a highlighted time.
///
/// Selection (long-press, "Delete chat"): a selected row gets a soft
/// accent highlight and a check badge on its avatar; screen readers hear
/// "selected" / "not selected" while selecting.
class ConversationTile extends StatelessWidget {
  const ConversationTile({
    super.key,
    required this.leading,
    required this.name,
    required this.preview,
    required this.time,
    required this.unread,
    required this.onTap,
    this.onLongPress,
    this.selected = false,
    this.selecting = false,
  });

  /// The avatar (a person's, or the group's), [chatAvatarSize] wide.
  final Widget leading;
  final String name;
  final String preview;
  final String time;
  final int unread;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Ticked in the selection mode.
  final bool selected;

  /// The list is in selection mode (taps toggle instead of opening).
  final bool selecting;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bold = unread > 0;
    final row = InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: _sidePadding,
          vertical: 10,
        ),
        child: Row(
          children: [
            SizedBox.square(
              dimension: chatAvatarSize,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: leading),
                  if (selected)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      // Pops in when ticked.
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 150),
                        builder: (_, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                        child: const _CheckBadge(),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: _gap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        time,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: bold
                              ? colors.primary
                              : colors.onSurfaceVariant,
                          fontWeight: bold ? FontWeight.w700 : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: bold
                                ? colors.onSurface
                                : colors.onSurfaceVariant,
                            fontWeight: bold ? FontWeight.w600 : null,
                          ),
                        ),
                      ),
                      if (bold) ...[
                        const SizedBox(width: 8),
                        UnreadCountBadge(count: unread),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      selected: selecting ? selected : null,
      // A soft accent wash on selected rows only; unselected rows stay flat
      // on the page (no background of their own).
      child: selected
          ? Material(
              color: colors.secondary.withValues(alpha: 0.14),
              child: row,
            )
          : row,
    );
  }
}

/// The check on a selected row's avatar: an accent circle with a white
/// check, ringed in the page color so it reads on any avatar.
class _CheckBadge extends StatelessWidget {
  const _CheckBadge() : super(key: const ValueKey('chat-selected-check'));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: theme.colorScheme.secondary,
        shape: BoxShape.circle,
        border: Border.all(color: theme.scaffoldBackgroundColor, width: 2),
      ),
      child: Icon(Icons.check, size: 14, color: theme.colorScheme.onSecondary),
    );
  }
}
