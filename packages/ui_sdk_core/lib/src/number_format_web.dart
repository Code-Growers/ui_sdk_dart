import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'number_format_platform.dart';

@JS('Intl.NumberFormat')
extension type _IntlNumberFormat._(JSObject _) implements JSObject {
  external factory _IntlNumberFormat(
    JSArray<JSString> locales,
    JSObject options,
  );
  external String format(num value);
  external JSArray<_Part> formatToParts(num value);
  external String formatRange(num start, num end);
  external JSArray<_Part> formatRangeToParts(num start, num end);
}

extension type _Part._(JSObject _) implements JSObject {
  external String get type;
  external String get value;
  external String get source;
}

class _BrowserFormat implements PlatformNumberFormat {
  _BrowserFormat(this.intl, this.currencySymbol);
  final _IntlNumberFormat intl;
  final String? currencySymbol;

  String _text(_Part part) =>
      part.type == 'currency' ? currencySymbol ?? part.value : part.value;

  @override
  List<NumberFormatPart> parts(num value) => [
    for (final part in intl.formatToParts(value).toDart)
      (type: part.type, value: _text(part)),
  ];

  @override
  String format(num value) => currencySymbol == null
      ? intl.format(value)
      : intl.formatToParts(value).toDart.map(_text).join();

  @override
  List<NumberRangeFormatPart>? rangeParts(num start, num end) =>
      intl.has('formatRangeToParts')
      ? [
          for (final p in intl.formatRangeToParts(start, end).toDart)
            (type: p.type, value: _text(p), source: p.source),
        ]
      : null;

  @override
  String? range(num start, num end) {
    if (currencySymbol == null) {
      return intl.has('formatRange') ? intl.formatRange(start, end) : null;
    }
    return intl.has('formatRangeToParts')
        ? intl.formatRangeToParts(start, end).toDart.map(_text).join()
        : null;
  }
}

PlatformNumberFormat? platformFormatter(
  String locale,
  Map<String, Object> options,
  String? currencySymbol,
) {
  try {
    return _BrowserFormat(
      _IntlNumberFormat(
        [locale.replaceAll('_', '-').toJS, 'en'.toJS].toJS,
        options.jsify() as JSObject,
      ),
      currencySymbol,
    );
  } catch (_) {
    // Use English for an invalid locale tag, as the Dart formatter does.
    if (options['style'] == 'unit') {
      return _BrowserFormat(
        _IntlNumberFormat(['en'.toJS].toJS, options.jsify() as JSObject),
        currencySymbol,
      );
    }
    // The Dart formatter also accepts digit limits that some engines reject.
    return null;
  }
}
