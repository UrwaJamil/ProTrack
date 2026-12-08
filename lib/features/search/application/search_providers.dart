import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/app_user.dart';
import '../../chat/application/chat_providers.dart';
import '../../chat/data/user_directory_repository.dart';
import '../../meetings/application/meetings_providers.dart';
import '../../projects/application/projects_providers.dart';
import '../../projects/data/project.dart';
import '../../tasks/application/tasks_providers.dart';
import '../../team/application/team_providers.dart';
import 'search_candidates.dart';
import 'search_engine.dart';
import 'search_text.dart';

/// What the Search screen asks for: the (debounced) query, the selected
/// chip and an optional quick-search preset (only while the query is
/// empty).
class SearchRequest {
  const SearchRequest({
    this.query = '',
    this.filter = SearchFilter.all,
    this.preset,
  });

  final String query;
  final SearchFilter filter;
  final SearchPreset? preset;

  bool get isEmpty => normalizeSearch(query).isEmpty && preset == null;

  SearchRequest copyWith({
    String? query,
    SearchFilter? filter,
    SearchPreset? preset,
    bool clearPreset = false,
  }) => SearchRequest(
    query: query ?? this.query,
    filter: filter ?? this.filter,
    preset: clearPreset ? null : preset ?? this.preset,
  );
}

final searchRequestProvider =
    NotifierProvider.autoDispose<SearchRequestController, SearchRequest>(
      SearchRequestController.new,
    );

class SearchRequestController extends Notifier<SearchRequest> {
  @override
  SearchRequest build() => const SearchRequest();

  /// Typing clears any preset.
  void setQuery(String query) =>
      state = state.copyWith(query: query, clearPreset: true);

  void setFilter(SearchFilter filter) => state = state.copyWith(filter: filter);

  /// A quick search: empty query, its kind's chip.
  void runPreset(SearchPreset preset) => state = SearchRequest(
    preset: preset,
    filter: SearchFilter.of(preset.kind),
  );

  void clear() => state = SearchRequest(filter: state.filter);
}

/// The people directory (the existing users query: name prefix + email
/// prefix, limit 30 each) for a normalized query of 2+ characters. No
/// automatic retry; fails after 15 s instead of spinning.
final peopleDirectoryProvider = FutureProvider.autoDispose
    .family<List<AppUser>, String>(
      (ref, query) => ref
          .watch(userDirectoryRepositoryProvider)
          .search(query)
          .timeout(const Duration(seconds: 15)),
      retry: (_, _) => null,
    );

/// Minimum query length for the directory query.
const directoryMinChars = 2;

/// Everything the screen shows for one [SearchRequest].
class SearchResults {
  const SearchResults({
    required this.hits,
    required this.errors,
    required this.loading,
    required this.peopleSearching,
    this.people = const {},
  });

  static const empty = SearchResults(
    hits: {},
    errors: {},
    loading: false,
    peopleSearching: false,
  );

  /// Profiles known so far (assignee avatars, chat names).
  final Map<String, AppUser> people;

  final Map<SearchKind, List<SearchHit<Object?>>> hits;

  /// Kinds whose source failed (the others still show).
  final Map<SearchKind, Object> errors;

  /// A source is still loading.
  final bool loading;

  /// The directory query is running ("Searching…").
  final bool peopleSearching;

  bool get hasHits => hits.values.any((h) => h.isNotEmpty);
}

/// The live results for the current [searchRequestProvider], from the
/// providers the app already uses (so a Member only finds what the rules
/// let them read).
final searchResultsProvider = Provider.autoDispose<SearchResults>((ref) {
  final request = ref.watch(searchRequestProvider);
  if (request.isEmpty) return SearchResults.empty;
  final me = ref.watch(currentUidProvider) ?? '';
  final today = ref.watch(todayProvider);
  final now = ref.watch(meetingClockProvider)();
  final query = request.query;
  final preset = request.preset;
  bool wants(SearchKind k) => preset == null || preset.kind == k;

  final projects = ref.watch(myProjectsProvider);
  final tasks = ref.watch(teamTasksProvider);
  final meetings = ref.watch(myMeetingsProvider);
  final chats = ref.watch(myConversationsProvider);

  // People already known (project members, chat members), one batched
  // profile read shared with the rest of the app's profile lookups.
  final knownUids = <String>{
    for (final p in projects.value ?? const <Project>[]) ...p.memberIds,
    for (final c in chats.value ?? const []) ...c.memberIds,
    if (me.isNotEmpty) me,
  };
  final known = ref.watch(userProfilesProvider(profilesKey(knownUids)));
  final people = known.value ?? const <String, AppUser>{};

  final hits = <SearchKind, List<SearchHit<Object?>>>{};
  final errors = <SearchKind, Object>{};
  var loading = false;

  List<SearchHit<T>> run<T>(List<SearchCandidate<T>> c) =>
      preset == null ? rankCandidates(query, c) : allAsHits(c);

  void collect<V>(
    SearchKind kind,
    AsyncValue<V> source,
    List<SearchHit<Object?>> Function(V value) build,
  ) {
    if (!wants(kind)) return;
    if (source.hasError) {
      errors[kind] = source.error!;
      return;
    }
    final value = source.value;
    if (value == null) {
      loading = true;
      return;
    }
    hits[kind] = build(value);
  }

  collect(SearchKind.projects, projects, (list) {
    final rows = preset == null ? list : list.where(presetProject);
    return run(projectCandidates(rows));
  });
  collect(SearchKind.tasks, tasks, (list) {
    final rows = preset == null
        ? list
        : list.where((t) => presetTask(t, today));
    return run(taskCandidates(rows, people));
  });
  collect(SearchKind.meetings, meetings, (list) {
    final byId = {for (final p in projects.value ?? const <Project>[]) p.id: p};
    final rows = preset == null
        ? list
        : list.where((m) => presetMeeting(m, now));
    return run(meetingCandidates(rows, byId, people));
  });
  if (preset == null) {
    collect(
      SearchKind.chats,
      chats,
      (list) => run(chatCandidates(list, me: me, people: people)),
    );
  }

  // People: the known ones at once, plus the directory for 2+ characters.
  var peopleSearching = false;
  if (preset == null) {
    final q = normalizeSearch(query);
    final found = <AppUser>[...people.values];
    if (q.length >= directoryMinChars) {
      final directory = ref.watch(peopleDirectoryProvider(q));
      if (directory.isLoading) peopleSearching = true;
      if (directory.hasError && people.isEmpty) {
        errors[SearchKind.people] = directory.error!;
      }
      found.addAll(directory.value ?? const []);
    }
    if (known.hasError && found.isEmpty) {
      errors[SearchKind.people] = known.error!;
    }
    final ranked = rankCandidates(query, peopleCandidates(found, me: me));
    hits[SearchKind.people] = ranked.take(peopleCap).toList();
    if (known.isLoading && found.isEmpty) loading = true;
  }

  return SearchResults(
    hits: hits,
    errors: errors,
    loading: loading,
    peopleSearching: peopleSearching,
    people: people,
  );
});

/// Re-runs the sources behind [kind] after an error (Retry).
void retrySearchSource(WidgetRef ref, SearchKind kind) {
  switch (kind) {
    case SearchKind.projects:
      ref.invalidate(myProjectsProvider);
    case SearchKind.tasks:
      ref.invalidate(myProjectsProvider);
      ref.invalidate(projectTasksProvider);
    case SearchKind.meetings:
      ref.invalidate(myMeetingsProvider);
    case SearchKind.chats:
      ref.invalidate(myConversationsProvider);
    case SearchKind.people:
      ref.invalidate(userProfilesProvider);
      ref.invalidate(peopleDirectoryProvider);
  }
}
