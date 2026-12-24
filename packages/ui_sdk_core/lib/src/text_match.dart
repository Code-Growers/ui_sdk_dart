import 'package:intl/intl.dart';
import 'match_fold_data.dart';

enum TextMatchMode { contains, startsWith, fuzzy }

typedef MatchRange = ({int start, int end});
typedef MatchSegment = ({String text, bool match});

final _foldTables = <int, Map<int, int>>{};
Map<int, int> _table(int index) => _foldTables.putIfAbsent(index, () {
  final runes = matchFoldPairs[index].runes.iterator;
  final table = <int, int>{};
  while (runes.moveNext()) {
    final from = runes.current;
    runes.moveNext();
    table[from] = runes.current;
  }
  return table;
});

/// Whether a table folds an ASCII character differently than lowercasing it,
/// like the Turkish `I`.
final _asciiFolds = <int, bool>{};
bool _foldsAscii(int index) => _asciiFolds.putIfAbsent(
  index,
  () => _table(index).keys.any((rune) => rune < 128),
);

bool _isAscii(String text) {
  for (var i = 0; i < text.length; i++) {
    if (text.codeUnitAt(i) >= 128) return false;
  }
  return true;
}

/// Locale-specific, base-sensitivity matching with original UTF-16 offsets.
/// Use Intl.withLocale to scope matching to a request or part of the app.
String foldText(String text, {String? locale}) {
  final tag = (locale ?? Intl.getCurrentLocale())
      .replaceAll('_', '-')
      .toLowerCase();
  int? localeIndex;
  var key = tag;
  while (true) {
    localeIndex = matchLocaleTables[key];
    if (localeIndex != null || !key.contains('-')) break;
    key = key.substring(0, key.lastIndexOf('-'));
  }
  // Long lists fold every label on each keystroke, so ASCII skips the tables.
  final lowerAscii = localeIndex == null || !_foldsAscii(localeIndex);
  if (lowerAscii && _isAscii(text)) return text.toLowerCase();
  final overrides = localeIndex == null ? null : _table(localeIndex);
  final base = _table(0);
  final result = StringBuffer();
  for (final rune in text.runes) {
    if (lowerAscii && rune < 128) {
      result.writeCharCode(rune >= 65 && rune <= 90 ? rune + 32 : rune);
      continue;
    }
    final fold = overrides?[rune] ?? base[rune];
    if (fold != null) {
      result.writeCharCode(fold);
    } else {
      final ch = String.fromCharCode(rune);
      final lower = ch.toLowerCase();
      result.write(lower.length == ch.length ? lower : ch);
    }
  }
  return result.toString();
}

bool _startsWord(String text, int offset) =>
    offset == 0 || ' -_/.:,()[]@#'.contains(text[offset - 1]);

int _wordOccurrence(String text, String needle, int first) {
  for (var pos = first; pos >= 0; pos = text.indexOf(needle, pos + 1)) {
    if (_startsWord(text, pos)) return pos;
  }
  return -1;
}

List<MatchRange> matchRanges(String text, String query, TextMatchMode mode) {
  final needle = foldText(query.trim());
  if (needle.isEmpty) return [];
  final haystack = foldText(text);
  if (mode == TextMatchMode.startsWith) {
    var skip = 0;
    while (skip < haystack.length && haystack.codeUnitAt(skip) <= 32) {
      skip++;
    }
    return haystack.startsWith(needle, skip)
        ? [(start: skip, end: skip + needle.length)]
        : [];
  }
  final first = haystack.indexOf(needle);
  if (first >= 0) {
    final word = mode == TextMatchMode.fuzzy
        ? _wordOccurrence(haystack, needle, first)
        : -1;
    final at = word >= 0 ? word : first;
    return [(start: at, end: at + needle.length)];
  }
  if (mode != TextMatchMode.fuzzy) return [];
  final ranges = <MatchRange>[];
  for (final rune in needle.runes) {
    if (rune == 32) continue;
    final char = String.fromCharCode(rune);
    final end = ranges.lastOrNull?.end ?? 0;
    final at = haystack.indexOf(char, end);
    if (at < 0) return [];
    final start = ranges.isNotEmpty && at == end
        ? ranges.removeLast().start
        : at;
    ranges.add((start: start, end: at + char.length));
  }
  return ranges;
}

List<MatchSegment> matchSegments(String text, Iterable<MatchRange> ranges) {
  final parts = <MatchSegment>[];
  var position = 0;
  for (final range in ranges) {
    if (range.start < position ||
        range.end <= range.start ||
        range.end > text.length) {
      throw ArgumentError.value(range, 'ranges');
    }
    if (range.start > position) {
      parts.add((text: text.substring(position, range.start), match: false));
    }
    parts.add((text: text.substring(range.start, range.end), match: true));
    position = range.end;
  }
  if (parts.isEmpty || position < text.length) {
    parts.add((text: text.substring(position), match: false));
  }
  return parts;
}

/// Matches an already folded query against the label and alternate search terms.
bool itemMatchesNeedle(
  String label,
  Iterable<String> keywords,
  String needle, {
  bool startsWith = false,
}) {
  bool matches(String text) => startsWith
      ? foldText(text).startsWith(needle)
      : foldText(text).contains(needle);
  return matches(label) || keywords.any(matches);
}

/// Scores alternate search terms slightly below an equally good label match.
double fuzzyItemScore(String label, Iterable<String> keywords, String query) {
  var best = fuzzyScore(label, query);
  for (final keyword in keywords) {
    final score = .95 * fuzzyScore(keyword, query);
    if (score > best) best = score;
  }
  return best;
}

double fuzzyScore(String label, String query) {
  final text = foldText(label), needle = foldText(query.trim());
  if (needle.isEmpty || text == needle) return 1;
  final coverage = .09 * needle.length / (text.isEmpty ? 1 : text.length);
  final at = text.indexOf(needle);
  if (at == 0) return .9 + coverage;
  if (at > 0) {
    for (var pos = at; pos >= 0; pos = text.indexOf(needle, pos + 1)) {
      if (_startsWord(text, pos)) return .75 + coverage;
    }
    return .6 + coverage;
  }
  int position = 0, last = -2, bonus = 0, count = 0;
  for (final rune in needle.runes) {
    if (rune == 32) continue;
    final char = String.fromCharCode(rune),
        found = text.indexOf(char, position);
    if (found < 0) return 0;
    count++;
    if (_startsWord(text, found)) bonus++;
    if (found == last + 1) bonus++;
    last = found;
    position = found + char.length;
  }
  return count == 0 ? 0 : .1 + .2 * bonus / count;
}
