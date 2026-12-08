import 'search_text.dart';

/// What a result is (also the filter chips after "All").
enum SearchKind {
  projects('Projects'),
  tasks('Tasks'),
  people('People'),
  meetings('Meetings'),
  chats('Chats');

  const SearchKind(this.label);

  final String label;
}

/// The chips under the search field: All, then one per [SearchKind].
enum SearchFilter {
  all('All', null),
  projects('Projects', SearchKind.projects),
  tasks('Tasks', SearchKind.tasks),
  people('People', SearchKind.people),
  meetings('Meetings', SearchKind.meetings),
  chats('Chats', SearchKind.chats);

  const SearchFilter(this.label, this.kind);

  final String label;
  final SearchKind? kind;

  static SearchFilter of(SearchKind kind) =>
      values.firstWhere((f) => f.kind == kind);
}

/// Quick searches on the empty screen, each a predefined filter.
enum SearchPreset {
  overdueTasks('Overdue tasks', SearchKind.tasks),
  meetingsToday('Meetings today', SearchKind.meetings),
  myProjects('My projects', SearchKind.projects);

  const SearchPreset(this.label, this.kind);

  final String label;
  final SearchKind kind;
}

/// Rows shown per section under "All" before "Show all".
const sectionCap = 5;

/// People shown at most (the users query's limit).
const peopleCap = 30;

/// One searchable row: its [fields] (title first), how recent it is
/// (newer first among equal ranks) and a stable [id].
class SearchCandidate<T> {
  const SearchCandidate({
    required this.kind,
    required this.id,
    required this.item,
    required this.fields,
    this.recency,
  });

  final SearchKind kind;
  final String id;
  final T item;
  final List<String> fields;
  final DateTime? recency;

  String get title => fields.isEmpty ? '' : fields.first;
}

/// A matching [SearchCandidate] with its [rank].
class SearchHit<T> {
  const SearchHit(this.candidate, this.rank);

  final SearchCandidate<T> candidate;
  final MatchRank rank;

  SearchKind get kind => candidate.kind;
  T get item => candidate.item;
  String get id => candidate.id;
}

/// Total order: rank, then newer first (no date last), then title, then
/// id. Deterministic for any input order.
int compareHits(SearchHit<Object?> a, SearchHit<Object?> b) {
  final byRank = a.rank.index.compareTo(b.rank.index);
  if (byRank != 0) return byRank;
  final ra = a.candidate.recency, rb = b.candidate.recency;
  if (ra != rb) {
    if (ra == null) return 1;
    if (rb == null) return -1;
    final byTime = rb.compareTo(ra);
    if (byTime != 0) return byTime;
  }
  final byTitle = normalizeSearch(a.candidate.title)
      .compareTo(normalizeSearch(b.candidate.title));
  if (byTitle != 0) return byTitle;
  return a.id.compareTo(b.id);
}

/// The candidates matching [query], best first ([compareHits]).
List<SearchHit<T>> rankCandidates<T>(
  String query,
  Iterable<SearchCandidate<T>> candidates,
) {
  final hits = <SearchHit<T>>[];
  for (final c in candidates) {
    final rank = matchRank(query, c.fields);
    if (rank != null) hits.add(SearchHit(c, rank));
  }
  hits.sort(compareHits);
  return hits;
}

/// Every candidate (a preset's rows), ordered as [compareHits] would with
/// one rank for all.
List<SearchHit<T>> allAsHits<T>(Iterable<SearchCandidate<T>> candidates) =>
    [for (final c in candidates) SearchHit(c, MatchRank.titlePrefix)]
      ..sort(compareHits);

/// One section of results: its kind, every hit, and the ones to show.
class SearchSection {
  const SearchSection({
    required this.kind,
    required this.hits,
    required this.shown,
  });

  final SearchKind kind;
  final List<SearchHit<Object?>> hits;
  final List<SearchHit<Object?>> shown;

  int get total => hits.length;

  /// "Show all" switches to this section's chip.
  bool get hasMore => shown.length < hits.length;
}

/// The sections to show for [filter], in [SearchKind] order, empty ones
/// left out. Under "All" each shows at most [sectionCap] rows; a single
/// kind shows them all. People are always capped at [peopleCap].
List<SearchSection> groupResults(
  Map<SearchKind, List<SearchHit<Object?>>> hits,
  SearchFilter filter,
) {
  final sections = <SearchSection>[];
  for (final kind in SearchKind.values) {
    if (filter.kind != null && filter.kind != kind) continue;
    var list = hits[kind] ?? const [];
    if (kind == SearchKind.people && list.length > peopleCap) {
      list = list.sublist(0, peopleCap);
    }
    if (list.isEmpty) continue;
    final shown = filter == SearchFilter.all && list.length > sectionCap
        ? list.sublist(0, sectionCap)
        : list;
    sections.add(SearchSection(kind: kind, hits: list, shown: shown));
  }
  return sections;
}

/// Max recent searches kept per user.
const maxRecentSearches = 8;

/// [query] put first in [recent], trimmed, without case-insensitive
/// duplicates, at most [maxRecentSearches]. Blank queries change nothing.
List<String> addRecentSearch(List<String> recent, String query) {
  final q = query.trim();
  if (q.isEmpty) return recent;
  final key = normalizeSearch(q);
  return [
    q,
    for (final r in recent)
      if (normalizeSearch(r) != key) r,
  ].take(maxRecentSearches).toList();
}
