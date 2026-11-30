import 'dart:js_interop';

@JS('Intl.DateTimeFormat')
extension type _Formatter._(JSObject _) implements JSObject {
  external factory _Formatter(String locale, JSObject options);
  external JSArray<_Part> formatToParts(double milliseconds);
}

extension type _Part._(JSObject _) implements JSObject {
  external String get type;
  external String get value;
}

DateTime inCalendarZone(DateTime instant, String zone) {
  final formatter = _Formatter(
    'en-US-u-ca-gregory-nu-latn',
    {
          'timeZone': zone,
          'year': 'numeric',
          'month': '2-digit',
          'day': '2-digit',
        }.jsify()
        as JSObject,
  );
  final values = {
    for (final part
        in formatter
            .formatToParts(instant.millisecondsSinceEpoch.toDouble())
            .toDart)
      if (part.type != 'literal') part.type: part.value,
  };
  return DateTime.utc(
    int.parse(values['year']!),
    int.parse(values['month']!),
    int.parse(values['day']!),
  );
}
