import 'number_format_platform.dart';
import 'numbering_system.dart';

// ICU checks Unicode Pattern_White_Space around a repeated range affix.
final _patternWhitespace = RegExp(
  r'[\u0009-\u000d \u0085\u200e\u200f\u2028\u2029]',
);

/// ICU shares a matching affix longer than one code point. When the start
/// repeats an affix, spaces separate the endpoints.
List<NumberRangeFormatPart> numberRangeParts(
  List<NumberFormatPart> first,
  List<NumberFormatPart> last,
  NativeNumberSymbols symbols, {
  bool firstCurrencySpace = false,
  bool lastCurrencySpace = false,
}) {
  final (separator, approximately) = symbols.range;
  String join(Iterable<NumberFormatPart> parts) =>
      parts.map((p) => p.value).join();
  if (join(first) == join(last)) {
    return [
      (type: 'approximatelySign', value: approximately, source: 'shared'),
      for (final p in first) numberRangePart(p, 'shared'),
    ];
  }
  Iterable<NumberFormatPart> prefix(List<NumberFormatPart> parts) =>
      parts.takeWhile((p) => p.type != 'integer' && p.type != 'infinity');
  Iterable<NumberFormatPart> suffix(List<NumberFormatPart> parts) => parts.skip(
    parts.lastIndexWhere(
          (p) =>
              p.type == 'fraction' ||
              p.type == 'integer' ||
              p.type == 'infinity',
        ) +
        1,
  );
  final before = prefix(first).toList(), after = suffix(first).toList();
  final firstPrefix = join(before);
  final lastPrefix = join(prefix(last));
  final fixedFirst = firstCurrencySpace
      ? firstPrefix.substring(0, firstPrefix.length - 1)
      : firstPrefix;
  final fixedLast = lastCurrencySpace
      ? lastPrefix.substring(0, lastPrefix.length - 1)
      : lastPrefix;
  final affixLength = fixedFirst.runes.length + join(after).runes.length;
  final collapse =
      affixLength > 1 &&
      fixedFirst == fixedLast &&
      join(after) == join(suffix(last));
  final a = collapse
      ? first.sublist(before.length, first.length - after.length)
      : first;
  final b = collapse
      ? last.sublist(prefix(last).length, last.length - suffix(last).length)
      : last;
  var between = separator;
  if (!collapse && affixLength != 0) {
    if (!_patternWhitespace.hasMatch(between[0])) between = ' $between';
    if (!_patternWhitespace.hasMatch(between[between.length - 1])) {
      between = '$between ';
    }
  }
  // An untyped affix touching the range separator forms one shared literal.
  final left = a.isNotEmpty && a.last.type == 'literal';
  final right = b.isNotEmpty && b.first.type == 'literal';
  final result = [
    if (collapse)
      for (final p in before) numberRangePart(p, 'shared'),
    for (final p in a.take(a.length - (left ? 1 : 0)))
      numberRangePart(p, 'startRange'),
    (
      type: 'literal',
      value:
          (left ? a.last.value : '') + between + (right ? b.first.value : ''),
      source: 'shared',
    ),
    for (final p in b.skip(right ? 1 : 0)) numberRangePart(p, 'endRange'),
    if (collapse)
      for (final p in after) numberRangePart(p, 'shared'),
  ];

  if (!collapse || !firstCurrencySpace) return result;
  // ICU records endpoint spans before it inserts currency spacing. A part
  // crossing a span boundary is attributed to the whole range.
  final start = fixedFirst.length, end = start + join(a).length;
  final second = end + between.length, secondEnd = second + join(b).length;
  var offset = 0;
  return result.map((part) {
    final at = offset;
    offset += part.value.length;
    final source = at >= start && offset <= end
        ? 'startRange'
        : at >= second && offset <= secondEnd
        ? 'endRange'
        : 'shared';
    return (type: part.type, value: part.value, source: source);
  }).toList();
}
