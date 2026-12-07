import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/app_user.dart';
import '../../auth/data/user_repository.dart';
import '../../projects/application/projects_providers.dart';
import '../data/user_directory_repository.dart';

/// The New chat page: everyone by name, paged, or search results; my own
/// account ("Message yourself") pinned on top.
class NewChatState {
  const NewChatState({
    this.query = '',
    this.people = const [],
    this.loading = false,
    this.hasMore = true,
    this.error = false,
    this.cursor,
    this.self,
  });

  final String query;

  /// Browsing: everyone but me, by name. Searching: the matches, me first
  /// when I match.
  final List<AppUser> people;
  final bool loading;

  /// More pages to load (browsing only; search shows one result set).
  final bool hasMore;
  final bool error;
  final Object? cursor;

  /// My own profile, pinned on top while browsing (null until loaded, or
  /// if it can't be fetched).
  final AppUser? self;

  bool get searching => query.trim().isNotEmpty;

  /// The rows to show, in order.
  List<AppUser> get rows => searching ? people : [?self, ...people];

  NewChatState copyWith({
    String? query,
    List<AppUser>? people,
    bool? loading,
    bool? hasMore,
    bool? error,
    Object? cursor,
    AppUser? self,
  }) => NewChatState(
    query: query ?? this.query,
    people: people ?? this.people,
    loading: loading ?? this.loading,
    hasMore: hasMore ?? this.hasMore,
    error: error ?? this.error,
    cursor: cursor ?? this.cursor,
    self: self ?? this.self,
  );
}

/// How long typing must pause before a search runs.
const searchDebounce = Duration(milliseconds: 300);

final newChatControllerProvider =
    NotifierProvider.autoDispose<NewChatController, NewChatState>(
      NewChatController.new,
    );

/// The Create group member picker: the same paged list / search, but
/// without me (the creator is added automatically).
final groupPickerControllerProvider =
    NotifierProvider.autoDispose<NewChatController, NewChatState>(
      () => NewChatController(includeSelf: false),
    );

class NewChatController extends Notifier<NewChatState> {
  NewChatController({this.includeSelf = true});

  /// Pin me on top (New chat) or leave me out entirely (group picker).
  final bool includeSelf;

  Timer? _debounce;

  /// Bumped on every new query, so a slow older request can't overwrite
  /// newer results.
  int _generation = 0;

  @override
  NewChatState build() {
    ref.onDispose(() => _debounce?.cancel());
    Future.microtask(loadMore);
    if (includeSelf) Future.microtask(_loadSelf);
    return const NewChatState(loading: true);
  }

  UserDirectoryRepository get _repo =>
      ref.read(userDirectoryRepositoryProvider);

  /// My profile for the pinned "(You)" row. Best effort: without it the
  /// row is simply missing.
  Future<void> _loadSelf() async {
    final me = ref.read(currentUidProvider);
    if (me == null) return;
    try {
      final self = await ref.read(userRepositoryProvider).fetch(me);
      if (!ref.mounted || self == null) return;
      state = state.copyWith(self: self);
    } catch (_) {
      // No pinned row.
    }
  }

  List<AppUser> _withoutMe(Iterable<AppUser> people) {
    final me = ref.read(currentUidProvider);
    return [
      for (final p in people)
        if (p.uid != me) p,
    ];
  }

  /// Search results with me (when I match) first, the rest by name; the
  /// group picker leaves me out.
  List<AppUser> _meFirst(List<AppUser> results) {
    if (!includeSelf) return _withoutMe(results);
    final me = ref.read(currentUidProvider);
    return [
      ...results.where((p) => p.uid == me),
      ...results.where((p) => p.uid != me),
    ];
  }

  /// The next page of everyone (no-op while searching or loading a page).
  Future<void> loadMore() async {
    if (!ref.mounted) return;
    final s = state;
    if (s.searching || !s.hasMore || _paging) return;
    _paging = true;
    final generation = _generation;
    state = s.copyWith(loading: true, error: false);
    try {
      final page = await _repo.page(cursor: s.cursor);
      if (!ref.mounted || generation != _generation) return;
      state = state.copyWith(
        people: [...state.people, ..._withoutMe(page.users)],
        hasMore: page.hasMore,
        cursor: page.cursor,
        loading: false,
      );
    } catch (_) {
      if (!ref.mounted || generation != _generation) return;
      state = state.copyWith(loading: false, error: true);
    } finally {
      if (generation == _generation) _paging = false;
    }
  }

  /// A page request is in flight (for the current query generation).
  bool _paging = false;

  /// Search after [searchDebounce]; an empty query goes back to browsing.
  void setQuery(String query) {
    _debounce?.cancel();
    _debounce = Timer(searchDebounce, () => _apply(query));
  }

  /// Runs the current search (or the failed page) again after an error.
  Future<void> retry() => state.searching ? _apply(state.query) : loadMore();

  Future<void> _apply(String query) async {
    if (!ref.mounted) return;
    final generation = ++_generation;
    _paging = false;
    if (query.trim().isEmpty) {
      state = NewChatState(loading: true, self: state.self);
      await loadMore();
      return;
    }
    state = NewChatState(
      query: query,
      loading: true,
      hasMore: false,
      self: state.self,
    );
    try {
      final results = await _repo.search(query);
      if (!ref.mounted || generation != _generation) return;
      state = state.copyWith(people: _meFirst(results), loading: false);
    } catch (_) {
      if (!ref.mounted || generation != _generation) return;
      state = state.copyWith(loading: false, error: true);
    }
  }
}
