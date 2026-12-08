import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme.dart';
import '../../application/recent_searches.dart';
import '../../application/search_engine.dart';
import 'search_result_rows.dart';

/// The empty-query screen: "Recent searches" (Clear, tap to re-run, x to
/// remove one), then quick searches; with no recents a sticker-style
/// "Search anything in ProTrack" leads.
class SearchEmptyView extends ConsumerWidget {
  const SearchEmptyView({
    super.key,
    required this.onRecent,
    required this.onPreset,
  });

  final ValueChanged<String> onRecent;
  final ValueChanged<SearchPreset> onPreset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final recent = ref.watch(recentSearchesProvider);
    final muted = theme.colorScheme.onSurfaceVariant;
    final header = theme.textTheme.labelLarge?.copyWith(
      color: muted,
      fontWeight: FontWeight.w700,
    );
    return ListView(
      key: const ValueKey('search-empty'),
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        if (recent.isEmpty)
          const _Welcome()
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
            child: Row(
              children: [
                Expanded(child: Text('Recent searches', style: header)),
                TextButton(
                  key: const ValueKey('search-recent-clear'),
                  onPressed: ref.read(recentSearchesProvider.notifier).clear,
                  child: const Text('Clear'),
                ),
              ],
            ),
          ),
          for (final q in recent)
            ListTile(
              key: ValueKey('search-recent-$q'),
              leading: Icon(Icons.history, color: muted),
              title: Text(q, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => onRecent(q),
              trailing: IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.close, size: 20),
                onPressed: () =>
                    ref.read(recentSearchesProvider.notifier).remove(q),
              ),
            ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text('Quick searches', style: header),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in SearchPreset.values)
                ActionChip(
                  key: ValueKey('search-preset-${p.name}'),
                  avatar: Icon(
                    searchKindIcon(p.kind),
                    size: 18,
                    color: searchKindColor(theme, p.kind),
                  ),
                  label: Text(p.label),
                  onPressed: () => onPreset(p),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A pastel circle with the search icon, a title and a line.
class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.homeColors.completedAccent;
    return Padding(
      key: const ValueKey('search-welcome'),
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 8),
      child: Column(
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.22),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.manage_search, size: 44, color: accent),
          ),
          const SizedBox(height: 16),
          Text(
            'Search anything in ProTrack',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Projects, tasks, people, meetings and chats you can see.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
