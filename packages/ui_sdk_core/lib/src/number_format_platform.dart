import 'numbering_system_data.dart' show numberingLanguageAliases;

/// One ordered part of a number label, using the type names from Intl.NumberFormat.
typedef NumberFormatPart = ({String type, String value});

/// Part of a localized range, attributed to startRange, endRange or shared.
typedef NumberRangeFormatPart = ({String type, String value, String source});

NumberRangeFormatPart numberRangePart(NumberFormatPart part, String source) =>
    (type: part.type, value: part.value, source: source);

abstract interface class PlatformNumberFormat {
  String format(num value);
  List<NumberFormatPart> parts(num value);
  String? range(num start, num end);
  List<NumberRangeFormatPart>? rangeParts(num start, num end);
}

Iterable<NumberFormatPart> numberAffixParts(String text, String type) sync* {
  final name = text.trim();
  if (name.isEmpty) {
    if (text.isNotEmpty) yield (type: 'literal', value: text);
    return;
  }
  final at = text.indexOf(name);
  if (at > 0) yield (type: 'literal', value: text.substring(0, at));
  yield (type: type, value: name);
  if (at + name.length < text.length) {
    yield (type: 'literal', value: text.substring(at + name.length));
  }
}

/// Canonicalizes the data locale independently of Unicode formatting options.
String numberLanguageTag(String locale) {
  final base = locale
      .toLowerCase()
      .replaceAll('_', '-')
      .split(RegExp('-[a-z0-9]-'))
      .first;
  final fields = base.split('-');
  final alias = numberingLanguageAliases[fields.first];
  if (alias != null) {
    final defaults = alias.split('-');
    fields[0] = defaults.first;
    for (final field in defaults.skip(1)) {
      final script = field.length == 4;
      bool sameKind(String f) =>
          script ? f.length == 4 : f.length == 2 || f.length == 3;
      if (!fields.skip(1).any(sameKind)) {
        final at = !script && fields.length > 1 && fields[1].length == 4
            ? 2
            : 1;
        fields.insert(at, field);
      }
    }
  }
  for (var i = 1; i < fields.length; i++) {
    final field = fields[i];
    fields[i] = field.length == 2
        ? field.toUpperCase()
        : field.length == 4
        ? field[0].toUpperCase() + field.substring(1).toLowerCase()
        : field;
  }
  return fields.join('-');
}

T? numberLocaleData<T>(Map<String, T> data, String locale) {
  var tag = numberLanguageTag(locale);
  if (tag == 'zh-TW' || tag == 'zh-HK' || tag == 'zh-MO') {
    tag = 'zh-Hant-${tag.substring(3)}';
  }
  while (!data.containsKey(tag)) {
    final dash = tag.lastIndexOf('-');
    if (dash < 0) return null;
    tag = tag.substring(0, dash);
  }
  return data[tag];
}
