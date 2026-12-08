import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme.dart';
import '../../../auth/application/session_role_provider.dart';
import '../../../auth/data/app_user.dart';
import '../../../chat/presentation/chat_paths.dart';
import '../../../meetings/presentation/meeting_paths.dart';
import '../../../projects/data/project.dart';
import '../../../projects/presentation/project_ui_actions.dart';
import '../../../tasks/presentation/task_paths.dart';
import '../../../team/application/team_providers.dart';
import '../../../team/presentation/team_paths.dart';
import '../../application/search_candidates.dart';
import '../../application/search_engine.dart';
import '../../application/search_providers.dart';
import 'search_result_rows.dart';

/// Where each result opens, for this session's dashboard. People: Admins
/// open the profile (and chat from the trailing button); Members open the
/// 1:1 chat. Myself: the Profile tab.
String searchResultPath(SearchHit<Object?> hit, {required bool adminView}) =>
    switch (hit.item) {
      final Project p => projectDetailPath(p.id, adminView: adminView),
      final TeamTask t => taskDetailPath(
        t.project.id,
        t.task.id,
        adminView: adminView,
      ),
      final MeetingRow m => meetingDetailPath(
        m.meeting.id,
        adminView: adminView,
      ),
      final ChatRow c =>
        c.otherUid == null
            ? groupPath(c.conversation.id, adminView: adminView)
            : conversationPath(c.otherUid!, adminView: adminView),
      final PersonRow p =>
        p.isMe
            ? (adminView ? '/leader/profile' : '/member/profile')
            : adminView
            ? memberProfilePath(p.user.uid)
            : conversationPath(p.user.uid, adminView: false),
      _ => throw ArgumentError('Unknown search result: ${hit.item}'),
    };

/// Grouped results ("Projects (2)" … with "Show all" under All), a
/// per-source error with Retry, "Searching…" for people, loading, and
/// "No results for '…'".
class SearchResultsView extends ConsumerWidget {
  const SearchResultsView({
    super.key,
    required this.request,
    required this.onOpen,
    required this.onShowAll,
    required this.onClearPreset,
  });

  final SearchRequest request;
  final ValueChanged<String> onOpen;
  final ValueChanged<SearchKind> onShowAll;
  final VoidCallback onClearPreset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(searchResultsProvider);
    final adminView = ref.watch(isAdminSessionProvider);
    final sections = groupResults(results.hits, request.filter);
    final errors = [
      for (final kind in SearchKind.values)
        if (results.errors.containsKey(kind) &&
            (request.filter.kind == null || request.filter.kind == kind))
          kind,
    ];
    final preset = request.preset;
    final query = preset == null ? request.query : '';

    final children = <Widget>[
      if (preset != null) _PresetHeader(preset: preset, onClear: onClearPreset),
      for (final kind in errors)
        _SourceError(kind: kind, onRetry: () => retrySearchSource(ref, kind)),
      for (final s in sections) ...[
        _SectionHeader(
          section: s,
          searching: s.kind == SearchKind.people && results.peopleSearching,
          showAll: request.filter == SearchFilter.all && s.hasMore
              ? () => onShowAll(s.kind)
              : null,
        ),
        for (final hit in s.shown)
          _row(context, hit, results.people, query, adminView),
      ],
    ];

    if (sections.isEmpty) {
      if (results.loading) {
        children.add(
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
        );
      } else if (results.peopleSearching) {
        children.add(const _Searching());
      } else if (errors.isEmpty) {
        children.add(_NoResults(query: preset?.label ?? request.query));
      }
    }

    return ListView(
      key: const ValueKey('search-results'),
      padding: const EdgeInsets.only(bottom: 32),
      children: children,
    );
  }

  Widget _row(
    BuildContext context,
    SearchHit<Object?> hit,
    Map<String, AppUser> people,
    String query,
    bool adminView,
  ) {
    void open() => onOpen(searchResultPath(hit, adminView: adminView));
    final key = ValueKey('search-result-${hit.kind.name}-${hit.id}');
    return switch (hit.item) {
      final Project p => ProjectResultRow(
        key: key,
        project: p,
        query: query,
        onTap: open,
      ),
      final TeamTask t => TaskResultRow(
        key: key,
        row: t,
        people: people,
        query: query,
        onTap: open,
      ),
      final MeetingRow m => MeetingResultRow(
        key: key,
        row: m,
        query: query,
        onTap: open,
      ),
      final ChatRow c => ChatResultRow(
        key: key,
        row: c,
        people: people,
        query: query,
        onTap: open,
      ),
      final PersonRow p => PersonResultRow(
        key: key,
        row: p,
        query: query,
        onTap: open,
        onChat: adminView && !p.isMe
            ? () => onOpen(conversationPath(p.user.uid, adminView: true))
            : null,
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

/// "Projects (2)" with the kind's accent icon, and "Show all".
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.section,
    required this.searching,
    this.showAll,
  });

  final SearchSection section;
  final bool searching;
  final VoidCallback? showAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kind = section.kind;
    return Padding(
      key: ValueKey('search-section-${kind.name}'),
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
      child: Row(
        children: [
          SearchKindIcon(kind: kind, size: 28),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              '${kind.label} (${section.total})',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (searching) ...[const SizedBox(width: 10), const _SearchingDot()],
          const Spacer(),
          if (showAll != null)
            TextButton(
              key: ValueKey('search-show-all-${kind.name}'),
              onPressed: showAll,
              child: const Text('Show all'),
            ),
        ],
      ),
    );
  }
}

class _SearchingDot extends StatelessWidget {
  const _SearchingDot();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      key: const ValueKey('search-people-searching'),
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox.square(
          dimension: 12,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 6),
        Text(
          'Searching...',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Searching extends StatelessWidget {
  const _Searching();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(32),
    child: Center(child: _SearchingDot()),
  );
}

/// "Overdue tasks" with a clear button, above a quick search's results.
class _PresetHeader extends StatelessWidget {
  const _PresetHeader({required this.preset, required this.onClear});

  final SearchPreset preset;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      key: const ValueKey('search-preset-header'),
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
      child: Row(
        children: [
          Icon(Icons.bolt, size: 18, color: theme.colorScheme.secondary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              preset.label,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Clear',
            icon: const Icon(Icons.close, size: 20),
            onPressed: onClear,
          ),
        ],
      ),
    );
  }
}

/// One source failed: the others still show.
class _SourceError extends StatelessWidget {
  const _SourceError({required this.kind, required this.onRetry});

  final SearchKind kind;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = theme.colorScheme.error;
    return Padding(
      key: ValueKey('search-error-${kind.name}'),
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: error, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              "Couldn't search ${kind.label.toLowerCase()}.",
              style: theme.textTheme.bodyMedium?.copyWith(color: error),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.homeColors.completedAccent;
    return Padding(
      key: const ValueKey('search-no-results'),
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.22),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.search_off, size: 36, color: accent),
          ),
          const SizedBox(height: 14),
          Text(
            "No results for '${query.trim()}'",
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Try fewer letters, another spelling, or the All chip.',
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
