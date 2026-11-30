import 'package:flutter/material.dart';

/// One message: mine on the right (primary), theirs on the left (surface
/// with an outline), the time under it. In groups, other people's
/// bubbles show [senderName] (colored [senderColor]) above the text;
/// mine never do.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.text,
    required this.time,
    required this.mine,
    this.senderName,
    this.senderColor,
  });

  final String text;
  final String time;
  final bool mine;
  final String? senderName;
  final Color? senderColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(16),
      topRight: const Radius.circular(16),
      bottomLeft: Radius.circular(mine ? 16 : 4),
      bottomRight: Radius.circular(mine ? 4 : 16),
    );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
        ),
        child: Column(
          crossAxisAlignment: mine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: mine ? colors.primary : colors.surface,
                borderRadius: radius,
                border: mine ? null : Border.all(color: colors.outline),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!mine && senderName != null) ...[
                      Text(
                        senderName!,
                        key: const ValueKey('bubble-sender'),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: senderColor ?? colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                    SelectableText(
                      text,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: mine ? colors.onPrimary : colors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              time,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
