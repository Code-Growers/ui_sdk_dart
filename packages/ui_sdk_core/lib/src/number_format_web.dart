import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:intl/intl.dart';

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
  String? range(num start, num end) {
    if (currencySymbol == null) {
      return intl.has('formatRange') ? intl.formatRange(start, end) : null;
    }
    return intl.has('formatRangeToParts')
        ? intl.formatRangeToParts(start, end).toDart.map(_text).join()
        : null;
  }
}

final _formats = Expando<_BrowserFormat>();

PlatformNumberFormat? platformFormatter(
  NumberFormat formatter,
  String locale,
  String style,
  bool useGrouping,
  String? currencySymbol,
) {
  final cached = _formats[formatter];
  if (cached != null) return cached;
  final options =
      {
            'style': style,
            if (style == 'currency') 'currency': formatter.currencyName,
            'minimumFractionDigits': formatter.minimumFractionDigits,
            'maximumFractionDigits': formatter.maximumFractionDigits,
            'useGrouping': useGrouping,
          }.jsify()
          as JSObject;
  try {
    return _formats[formatter] = _BrowserFormat(
      _IntlNumberFormat(
        [locale.replaceAll('_', '-').toJS, 'en'.toJS].toJS,
        options,
      ),
      currencySymbol,
    );
  } catch (_) {
    // The Dart formatter can accept locales and digit limits this engine rejects.
    return null;
  }
}
