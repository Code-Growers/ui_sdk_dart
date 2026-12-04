import 'number_format_platform.dart';
import 'number_range_data.dart';

({String prefix, String number, String suffix}) _segments(
  List<NumberFormatPart> parts,
) {
  bool magnitude(NumberFormatPart p) =>
      p.type == 'integer' || p.type == 'infinity';
  final first = parts.indexWhere(magnitude);
  String join(Iterable<NumberFormatPart> parts) =>
      parts.map((p) => p.value).join();
  if (first < 0) return (prefix: '', number: '', suffix: join(parts));
  final last = parts.lastIndexWhere(
    (p) => p.type == 'fraction' || magnitude(p),
  );
  return (
    prefix: join(parts.take(first)),
    number: join(parts.getRange(first, last + 1)),
    suffix: join(parts.skip(last + 1)),
  );
}

/// ICU's automatic range collapse shares a matching affix longer than one
/// code point. When the start repeats an affix, spaces separate the endpoints.
String numberRangeLabel(
  List<NumberFormatPart> first,
  List<NumberFormatPart> last,
  String locale,
) {
  final (separator, approximately) =
      numberLocaleData(numberRangeSymbols, locale) ?? numberRangeSymbols['en']!;
  final a = _segments(first), b = _segments(last);
  final start = a.prefix + a.number + a.suffix;
  if (a == b) return approximately + start;
  final affixLength = a.prefix.runes.length + a.suffix.runes.length;
  if (affixLength > 1 && a.prefix == b.prefix && a.suffix == b.suffix) {
    return a.prefix + a.number + separator + b.number + a.suffix;
  }
  var between = separator;
  if (affixLength != 0) {
    if (between.trimLeft() == between) between = ' $between';
    if (between.trimRight() == between) between = '$between ';
  }
  return start + between + b.prefix + b.number + b.suffix;
}
