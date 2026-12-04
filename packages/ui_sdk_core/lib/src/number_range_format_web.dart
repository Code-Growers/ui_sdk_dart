import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:intl/intl.dart';

@JS('Intl.NumberFormat')
extension type _IntlNumberFormat._(JSObject _) implements JSObject {
  external factory _IntlNumberFormat(String locale, JSObject options);
  external String formatRange(num start, num end);
  external JSArray<_Part> formatRangeToParts(num start, num end);
}

extension type _Part._(JSObject _) implements JSObject {
  external String get type;
  external String get value;
}

final _ranges = Expando<_IntlNumberFormat>();

String? localizedRange(
  NumberFormat formatter,
  String locale,
  num start,
  num end,
  String style,
  bool useGrouping,
  String? currencySymbol,
) {
  var intl = _ranges[formatter];
  if (intl == null) {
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
      intl = _IntlNumberFormat(locale.replaceAll('_', '-'), options);
    } catch (_) {
      // The Dart formatter can accept locales and digit limits this engine rejects.
      return null;
    }
    _ranges[formatter] = intl;
  }
  if (currencySymbol == null) {
    if (!intl.has('formatRange')) return null;
    return intl.formatRange(start, end);
  }
  if (!intl.has('formatRangeToParts')) return null;
  return intl
      .formatRangeToParts(start, end)
      .toDart
      .map((part) => part.type == 'currency' ? currencySymbol : part.value)
      .join();
}
