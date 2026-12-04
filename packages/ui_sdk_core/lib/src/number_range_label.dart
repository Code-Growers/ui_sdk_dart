import 'number_format_platform.dart';
import 'number_range_data.dart';

/// ICU shares a matching affix longer than one code point. When the start
/// repeats an affix, spaces separate the endpoints.
List<NumberRangeFormatPart> numberRangeParts(
  List<NumberFormatPart> first,
  List<NumberFormatPart> last,
  String locale,
) {
  final (separator, approximately) =
      numberLocaleData(numberRangeSymbols, locale) ?? numberRangeSymbols['en']!;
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
  final affixLength = join(before).runes.length + join(after).runes.length;
  final collapse =
      affixLength > 1 &&
      join(before) == join(prefix(last)) &&
      join(after) == join(suffix(last));
  final a = collapse
      ? first.sublist(before.length, first.length - after.length)
      : first;
  final b = collapse
      ? last.sublist(prefix(last).length, last.length - suffix(last).length)
      : last;
  var between = separator;
  if (!collapse && affixLength != 0) {
    if (between.trimLeft() == between) between = ' $between';
    if (between.trimRight() == between) between = '$between ';
  }
  // An untyped affix touching the range separator forms one shared literal.
  final left = a.isNotEmpty && a.last.type == 'literal';
  final right = b.isNotEmpty && b.first.type == 'literal';
  return [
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
}
