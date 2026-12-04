/// One ordered part of a number label, using the type names from Intl.NumberFormat.
typedef NumberFormatPart = ({String type, String value});

abstract interface class PlatformNumberFormat {
  String format(num value);
  List<NumberFormatPart> parts(num value);
  String? range(num start, num end);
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
