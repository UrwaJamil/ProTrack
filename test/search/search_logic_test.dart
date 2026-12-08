import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/search/application/recent_searches.dart';
import 'package:team_project_manager/features/search/application/search_engine.dart';
import 'package:team_project_manager/features/search/application/search_text.dart';

SearchCandidate<String> _c(
  String id,
  List<String> fields, {
  DateTime? at,
  SearchKind kind = SearchKind.projects,
}) =>
    SearchCandidate(kind: kind, id: id, item: id, fields: fields, recency: at);

void main() {
  group('normalizeSearch', () {
    test('lower case, trimmed, single spaces', () {
      expect(normalizeSearch('  Mobile   APP\tv2 '), 'mobile app v2');
      expect(normalizeSearch(''), '');
      expect(normalizeSearch('   '), '');
    });

    test('Latin accents are stripped', () {
      expect(normalizeSearch('Café Résumé Ñandú'), 'cafe resume nandu');
      expect(normalizeSearch('Straße'), 'strasse');
    });

    test('Urdu: harakat and tatweel removed, Arabic letter forms folded', () {
      // "Muḥammad" with zabar / shadda, and a kashida.
      expect(normalizeSearch('مُحَمَّد'), 'محمد');
      expect(normalizeSearch('پـروجـیکٹ'), 'پروجیکٹ');
      // Arabic yeh / kaf → Urdu yeh / keheh.
      expect(normalizeSearch('كتاب علي'), 'کتاب علی');
    });

    test('normalizeWithMap points every character back to the source', () {
      final (n, map) = normalizeWithMap(' Ca fé');
      expect(n, 'ca fe');
      expect(map, [1, 2, 3, 4, 5]);
    });
  });

  group('matchRank', () {
    test('title prefix < word prefix < substring < other field', () {
      expect(matchRank('mob', ['Mobile App']), MatchRank.titlePrefix);
      expect(matchRank('app', ['Mobile App']), MatchRank.titleWordPrefix);
      expect(matchRank('bil', ['Mobile App']), MatchRank.titleSubstring);
      expect(
        matchRank('login', ['Mobile App', 'Login and navigation']),
        MatchRank.otherField,
      );
      expect(matchRank('zzz', ['Mobile App', 'desc']), isNull);
    });

    test('case- and accent-insensitive; every word must match', () {
      expect(matchRank('CAFE', ['café plan']), MatchRank.titlePrefix);
      expect(matchRank('app mob', ['Mobile App']), MatchRank.titleWordPrefix);
      expect(matchRank('app cloud', ['Mobile App']), isNull);
      // Words may come from different fields.
      expect(
        matchRank('app sara', ['Mobile App', 'Sara Malik']),
        MatchRank.otherField,
      );
    });

    test('Urdu text matches with or without diacritics', () {
      expect(matchRank('محمد', ['مُحَمَّد علی']), MatchRank.titlePrefix);
      expect(matchRank('علی', ['مُحَمَّد علی']), MatchRank.titleWordPrefix);
    });

    test('empty query never matches', () {
      expect(matchRank('', ['anything']), isNull);
      expect(matchRank('  ', ['anything']), isNull);
    });
  });

  group('highlightRanges', () {
    test('ranges in the original text, merged and sorted', () {
      expect(highlightRanges('Mobile App v2', 'app'), [(7, 10)]);
      expect(highlightRanges('Mobile App', 'mo app'), [(0, 2), (7, 10)]);
      expect(highlightRanges('aaa', 'aa'), [(0, 2)]);
      expect(highlightRanges('Design', 'zz'), isEmpty);
    });

    test('accents and diacritics are covered by the highlight', () {
      expect(highlightRanges('Café', 'cafe'), [(0, 4)]);
      final text = 'مُحَمَّد';
      expect(highlightRanges(text, 'محمد'), [(0, text.length)]);
    });
  });

  group('ranking', () {
    test('rank first, then newest, then title, then id; deterministic', () {
      final old = DateTime(2026, 1, 1), recent = DateTime(2026, 6, 1);
      final candidates = [
        _c('d', ['Other', 'design notes'], at: recent),
        _c('c', ['Redesign'], at: recent),
        _c('b', ['Design B'], at: old),
        _c('a', ['Design A'], at: recent),
        _c('e', ['Design A'], at: recent),
        _c('f', ['Web design'], at: old),
      ];
      final ids = rankCandidates('design', candidates).map((h) => h.id);
      expect(ids, ['a', 'e', 'b', 'f', 'c', 'd']);
      final reversed = rankCandidates('design', candidates.reversed);
      expect(reversed.map((h) => h.id), ids);
    });

    test('no recency sorts after dated rows of the same rank', () {
      final hits = rankCandidates('x', [
        _c('1', ['x one']),
        _c('2', ['x two'], at: DateTime(2020)),
      ]);
      expect(hits.map((h) => h.id), ['2', '1']);
    });
  });

  group('groupResults', () {
    Map<SearchKind, List<SearchHit<Object?>>> hits(Map<SearchKind, int> n) => {
      for (final e in n.entries)
        e.key: [
          for (var i = 0; i < e.value; i++)
            SearchHit<Object?>(
              _c('${e.key.name}$i', ['t$i'], kind: e.key),
              MatchRank.titlePrefix,
            ),
        ],
    };

    test('All: kind order, empty sections dropped, 5 rows + Show all', () {
      final sections = groupResults(
        hits({
          SearchKind.chats: 2,
          SearchKind.projects: 7,
          SearchKind.tasks: 0,
        }),
        SearchFilter.all,
      );
      expect(sections.map((s) => s.kind), [
        SearchKind.projects,
        SearchKind.chats,
      ]);
      expect(sections.first.total, 7);
      expect(sections.first.shown, hasLength(sectionCap));
      expect(sections.first.hasMore, isTrue);
      expect(sections.last.hasMore, isFalse);
    });

    test('a single filter shows only its kind, uncapped', () {
      final sections = groupResults(
        hits({SearchKind.projects: 7, SearchKind.chats: 2}),
        SearchFilter.projects,
      );
      expect(sections, hasLength(1));
      expect(sections.single.shown, hasLength(7));
      expect(sections.single.hasMore, isFalse);
    });

    test('people are capped at 30', () {
      final sections = groupResults(
        hits({SearchKind.people: 45}),
        SearchFilter.people,
      );
      expect(sections.single.total, peopleCap);
    });
  });

  group('recent searches', () {
    test('addRecentSearch: newest first, deduped (case / accents), max 8', () {
      var list = <String>[];
      for (var i = 0; i < 10; i++) {
        list = addRecentSearch(list, 'q$i');
      }
      expect(list, hasLength(maxRecentSearches));
      expect(list.first, 'q9');
      list = addRecentSearch(['Café', 'b'], ' cafe ');
      expect(list, ['cafe', 'b']);
      expect(addRecentSearch(['a'], '   '), ['a']);
    });

    test('stored per user in shared_preferences', () async {
      SharedPreferences.setMockInitialValues({
        PrefsRecentSearchStore.keyFor('other'): ['their query'],
      });
      final container = ProviderContainer(
        overrides: [currentUidProvider.overrideWithValue('me')],
      );
      addTearDown(container.dispose);
      final notifier = container.read(recentSearchesProvider.notifier);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(recentSearchesProvider), isEmpty);
      for (var i = 0; i < 9; i++) {
        await notifier.add('query $i');
      }
      await notifier.add('QUERY 8');
      final prefs = await SharedPreferences.getInstance();
      final mine = prefs.getStringList(PrefsRecentSearchStore.keyFor('me'))!;
      expect(mine, hasLength(8));
      expect(mine.first, 'QUERY 8');
      expect(mine.where((q) => q.toLowerCase() == 'query 8'), hasLength(1));
      expect(prefs.getStringList(PrefsRecentSearchStore.keyFor('other')), [
        'their query',
      ]);
      await notifier.remove('QUERY 8');
      expect(container.read(recentSearchesProvider).first, 'query 7');
      await notifier.clear();
      expect(prefs.getStringList(PrefsRecentSearchStore.keyFor('me')), isEmpty);
    });

    test('loads the saved list for the signed-in user', () async {
      SharedPreferences.setMockInitialValues({
        PrefsRecentSearchStore.keyFor('me'): ['one', 'two'],
      });
      final container = ProviderContainer(
        overrides: [currentUidProvider.overrideWithValue('me')],
      );
      addTearDown(container.dispose);
      container.read(recentSearchesProvider);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(container.read(recentSearchesProvider), ['one', 'two']);
    });
  });
}
