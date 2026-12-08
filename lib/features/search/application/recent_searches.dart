import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../projects/application/projects_providers.dart';
import 'search_engine.dart';

/// Where recent searches are kept: on this device only, one list per
/// signed-in user (never sent anywhere).
abstract class RecentSearchStore {
  Future<List<String>> load(String uid);
  Future<void> save(String uid, List<String> queries);
}

/// shared_preferences, key `recent_searches_<uid>`.
class PrefsRecentSearchStore implements RecentSearchStore {
  const PrefsRecentSearchStore();

  static String keyFor(String uid) => 'recent_searches_$uid';

  @override
  Future<List<String>> load(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(keyFor(uid)) ?? const [];
  }

  @override
  Future<void> save(String uid, List<String> queries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(keyFor(uid), queries);
  }
}

final recentSearchStoreProvider = Provider<RecentSearchStore>(
  (ref) => const PrefsRecentSearchStore(),
);

/// The signed-in user's recent searches, newest first (max 8, no
/// duplicates). Empty while signed out or if storage fails.
final recentSearchesProvider =
    NotifierProvider<RecentSearchesController, List<String>>(
      RecentSearchesController.new,
    );

class RecentSearchesController extends Notifier<List<String>> {
  String? _uid;

  @override
  List<String> build() {
    _uid = ref.watch(currentUidProvider);
    final uid = _uid;
    if (uid != null) _load(uid);
    return const [];
  }

  Future<void> _load(String uid) async {
    try {
      final saved = await ref.read(recentSearchStoreProvider).load(uid);
      if (_uid == uid) {
        state = saved.take(maxRecentSearches).toList();
      }
    } catch (_) {
      // No storage (e.g. a test without a mock): start empty.
    }
  }

  Future<void> add(String query) => _update(addRecentSearch(state, query));

  Future<void> remove(String query) => _update([
    for (final r in state)
      if (r != query) r,
  ]);

  Future<void> clear() => _update(const []);

  Future<void> _update(List<String> next) async {
    state = next;
    final uid = _uid;
    if (uid == null) return;
    try {
      await ref.read(recentSearchStoreProvider).save(uid, next);
    } catch (_) {
      // Kept in memory for this session.
    }
  }
}
