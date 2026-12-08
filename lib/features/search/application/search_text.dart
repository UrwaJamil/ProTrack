/// Text matching for global Search: a Unicode-friendly normalizer
/// (lower case, Latin accents and Arabic / Urdu diacritics removed,
/// whitespace collapsed), prefix / substring matching and highlight
/// ranges. Pure functions, no Flutter.
library;

/// Precomposed Latin letters → their base letter (Dart has no built-in
/// Unicode decomposition, so the common ones are listed).
const _latinFold = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a', //
  'ă': 'a', 'ą': 'a', 'ç': 'c', 'ć': 'c', 'č': 'c', 'ď': 'd', 'đ': 'd',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ė': 'e', 'ę': 'e',
  'ě': 'e', 'ğ': 'g', 'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i',
  'ı': 'i', 'į': 'i', 'ł': 'l', 'ñ': 'n', 'ń': 'n', 'ň': 'n', 'ò': 'o',
  'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o', 'ő': 'o',
  'ř': 'r', 'ś': 's', 'š': 's', 'ş': 's', 'ș': 's', 'ť': 't', 'ț': 't',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ů': 'u', 'ű': 'u',
  'ý': 'y', 'ÿ': 'y', 'ź': 'z', 'ż': 'z', 'ž': 'z', 'ß': 'ss',
};

/// Combining marks dropped entirely: Latin combining diacritics, Arabic /
/// Urdu harakat (zabar, zer, pesh, tanween, shadda, sukun, …), the
/// superscript alef, Quranic marks and the tatweel (kashida).
bool _isMark(int c) =>
    (c >= 0x0300 && c <= 0x036F) ||
    (c >= 0x0610 && c <= 0x061A) ||
    (c >= 0x064B && c <= 0x065F) ||
    c == 0x0670 ||
    c == 0x0640 ||
    (c >= 0x06D6 && c <= 0x06ED);

/// Arabic letter variants folded to the form Urdu keyboards type.
const _arabicFold = {
  'ي': 'ی', // Arabic yeh → Farsi / Urdu yeh
  'ى': 'ی',
  'ك': 'ک', // Arabic kaf → keheh
  'ة': 'ہ',
  'أ': 'ا',
  'إ': 'ا',
  'آ': 'ا',
};

bool _isSpace(int c) =>
    c == 0x20 ||
    c == 0x09 ||
    c == 0x0A ||
    c == 0x0D ||
    c == 0xA0 ||
    c == 0x200C ||
    c == 0x200D ||
    c == 0x3000;

/// [text] normalized, with, for every character of the result, the index
/// of the character of [text] it came from (for highlighting).
(String, List<int>) normalizeWithMap(String text) {
  final out = StringBuffer();
  final map = <int>[];
  int? pendingSpace; // index of the first whitespace in a run
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (_isMark(unit)) continue;
    if (_isSpace(unit)) {
      if (map.isNotEmpty) pendingSpace ??= i;
      continue;
    }
    final ch = text[i];
    final lower = ch.toLowerCase();
    final folded = _latinFold[lower] ?? _arabicFold[lower] ?? lower;
    if (pendingSpace != null) {
      out.write(' ');
      map.add(pendingSpace);
      pendingSpace = null;
    }
    out.write(folded);
    for (var k = 0; k < folded.length; k++) {
      map.add(i);
    }
  }
  return (out.toString(), map);
}

/// Lower case, accents / diacritics removed, whitespace trimmed and
/// collapsed to single spaces.
String normalizeSearch(String text) => normalizeWithMap(text).$1;

/// The query's words (normalized, non-empty).
List<String> searchTokens(String query) {
  final n = normalizeSearch(query);
  return n.isEmpty ? const [] : n.split(' ');
}

/// How well a row matches; lower is better. Title = the first field.
enum MatchRank {
  /// The title starts with the whole query.
  titlePrefix,

  /// Every word of the query starts a word of the title.
  titleWordPrefix,

  /// Every word of the query appears inside the title.
  titleSubstring,

  /// Every word appears somewhere in the row's fields.
  otherField,
}

/// Whether some word of [text] (normalized) starts with [token].
bool _wordPrefix(String text, String token) {
  if (text.startsWith(token)) return true;
  return text.contains(' $token');
}

/// The rank of a row whose fields are [fields] (title first) for
/// [query]; `null` when it doesn't match. Every word of the query must be
/// found (as a substring) in at least one field.
MatchRank? matchRank(String query, List<String> fields) {
  final tokens = searchTokens(query);
  if (tokens.isEmpty || fields.isEmpty) return null;
  final normalized = [for (final f in fields) normalizeSearch(f)];
  final title = normalized.first;
  final whole = tokens.join(' ');
  if (title.startsWith(whole)) return MatchRank.titlePrefix;
  if (tokens.every((t) => _wordPrefix(title, t))) {
    return MatchRank.titleWordPrefix;
  }
  if (tokens.every(title.contains)) return MatchRank.titleSubstring;
  if (tokens.every((t) => normalized.any((f) => f.contains(t)))) {
    return MatchRank.otherField;
  }
  return null;
}

/// Where the query's words appear in [text], as merged, sorted
/// `(start, end)` ranges of the ORIGINAL string (end exclusive).
List<(int, int)> highlightRanges(String text, String query) {
  final tokens = searchTokens(query);
  if (tokens.isEmpty || text.isEmpty) return const [];
  final (norm, map) = normalizeWithMap(text);
  final ranges = <(int, int)>[];
  for (final t in tokens) {
    var from = 0;
    while (true) {
      final at = norm.indexOf(t, from);
      if (at < 0) break;
      final start = map[at];
      final end = map[at + t.length - 1] + 1;
      ranges.add((start, _extendMarks(text, end)));
      from = at + t.length;
    }
  }
  if (ranges.isEmpty) return const [];
  ranges.sort((a, b) => a.$1.compareTo(b.$1));
  final merged = <(int, int)>[ranges.first];
  for (final r in ranges.skip(1)) {
    final last = merged.last;
    if (r.$1 <= last.$2) {
      merged[merged.length - 1] = (last.$1, r.$2 > last.$2 ? r.$2 : last.$2);
    } else {
      merged.add(r);
    }
  }
  return merged;
}

/// Includes the diacritics that follow a highlighted letter (they were
/// dropped from the normalized text).
int _extendMarks(String text, int end) {
  var e = end;
  while (e < text.length && _isMark(text.codeUnitAt(e))) {
    e++;
  }
  return e;
}
