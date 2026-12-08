import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../application/chat_providers.dart';

/// The leading icon of each Chat filter.
IconData chatFilterIcon(ChatFilter f) => switch (f) {
  ChatFilter.all => Icons.chat_bubble_outline,
  ChatFilter.unread => Icons.mark_chat_unread_outlined,
  ChatFilter.groups => Icons.groups_outlined,
};

/// The colors of each Chat filter ([ChatColors]: All sky, Unread mint,
/// Groups butter).
ChatChipColors chatFilterColors(ThemeData theme, ChatFilter f) {
  final c = theme.chatColors;
  return switch (f) {
    ChatFilter.all => c.all,
    ChatFilter.unread => c.unread,
    ChatFilter.groups => c.groups,
  };
}

/// "All" / "Unread (2)" / "Groups (3)": counts hidden while unknown or 0.
String chatFilterLabel(ChatFilter f, int? count) =>
    f == ChatFilter.all || count == null || count == 0
    ? f.label
    : '${f.label} ($count)';

/// One Chat filter chip: a pill (min 36 px high, 12 px side padding) with
/// its icon and label. Unselected: pastel fill, 1.2 px accent border,
/// accent text. Selected: solid accent fill, strong text, the soft shadow
/// and a check that grows in before the icon.
class ChatFilterChip extends StatelessWidget {
  const ChatFilterChip({
    super.key,
    required this.filter,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final ChatFilter filter;
  final bool selected;
  final int? count;
  final VoidCallback onTap;

  static const _duration = Duration(milliseconds: 160);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = chatFilterColors(theme, filter);
    final fg = selected ? c.onSelected : c.foreground;
    final bg = selected ? c.selectedBackground : c.background;
    final border = selected ? c.selectedBackground : c.border;
    final radius = BorderRadius.circular(999);
    final label = chatFilterLabel(filter, count);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: _duration,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: radius,
          border: Border.all(
            color: border,
            width: theme.chatColors.chipBorderWidth,
          ),
          boxShadow: selected ? theme.appShadows.soft : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSize(
                      duration: _duration,
                      curve: Curves.easeOut,
                      child: selected
                          ? Padding(
                              key: const ValueKey('chat-filter-check'),
                              padding: const EdgeInsets.only(right: 4),
                              child: Icon(Icons.check, size: 16, color: fg),
                            )
                          : const SizedBox.shrink(),
                    ),
                    Icon(chatFilterIcon(filter), size: 18, color: fg),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      maxLines: 1,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
