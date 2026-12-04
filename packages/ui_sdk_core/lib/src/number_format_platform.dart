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
  if (at + name.length < text.length)
    yield (type: 'literal', value: text.substring(at + name.length));
}

T? numberLocaleData<T>(Map<String, T> data, String locale) {
  var tag = locale.replaceAll('_', '-').split(RegExp('-[a-zA-Z0-9]-')).first;
  final fields = tag.split('-');
  fields[0] = fields.first.toLowerCase();
  for (var i = 1; i < fields.length; i++) {
    final field = fields[i];
    fields[i] = field.length == 2
        ? field.toUpperCase()
        : field.length == 4
        ? field[0].toUpperCase() + field.substring(1).toLowerCase()
        : field;
  }
  tag = fields.join('-');
  if (tag == 'zh-TW' || tag == 'zh-HK' || tag == 'zh-MO')
    tag = 'zh-Hant-${fields.last}';
  while (!data.containsKey(tag)) {
    final dash = tag.lastIndexOf('-');
    if (dash < 0) return null;
    tag = tag.substring(0, dash);
  }
  return data[tag];
}
