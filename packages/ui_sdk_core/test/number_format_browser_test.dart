@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

@JS('Intl.NumberFormat')
extension type _IntlFormat._(JSObject _) implements JSObject {
  external factory _IntlFormat(String locale, JSObject options);
  external String format(num value);
  external String formatRange(num start, num end);
  external JSArray<_Part> formatToParts(num value);
  external JSArray<_Part> formatRangeToParts(num start, num end);
}

extension type _Part._(JSObject _) implements JSObject {
  external String get type;
  external String get source;
  external String get value;
}

void main() {
  test('currency-specific separators follow the browser locale data', () {
    final native = _IntlFormat(
      'pt-PT',
      {
            'style': 'currency',
            'currency': 'PTE',
            'minimumFractionDigits': 2,
          }.jsify()
          as JSObject,
    );
    final field = NumberInputController(
      locale: 'pt-PT',
      initial: 1234.5,
      formatOptions: const NumberInputFormat(
        style: NumberInputStyle.currency,
        currency: 'PTE',
        minimumFractionDigits: 2,
      ),
    );
    expect(field.text, native.format(1234.5));
    expect(field.parse(field.text), 1234.5);
  });

  test(
    'number labels, parts and ranges match the upstream formatting example',
    () {
      for (final locale in [
        'en-US',
        'de-DE',
        'ja-JP',
        'zh-CN',
        'ar-EG',
        'hi-IN',
      ]) {
        for (final (options, nativeOptions, value, end) in [
          (
            const NumberInputFormat(
              minimumFractionDigits: 3,
              maximumFractionDigits: 3,
              roundingIncrement: 2,
            ),
            {
              'minimumFractionDigits': 3,
              'maximumFractionDigits': 3,
              'roundingIncrement': 2,
            },
            123456789012345.38,
            123456789012346.38,
          ),
          (
            const NumberInputFormat(
              style: NumberInputStyle.currency,
              currency: 'EUR',
            ),
            {'style': 'currency', 'currency': 'EUR'},
            1234.5,
            2500,
          ),
          (
            const NumberInputFormat(
              style: NumberInputStyle.percent,
              maximumFractionDigits: 1,
            ),
            {'style': 'percent', 'maximumFractionDigits': 1},
            .256,
            .5,
          ),
          (
            const NumberInputFormat(compactDisplay: NumberCompactDisplay.short),
            {'notation': 'compact'},
            1234567,
            9800000,
          ),
          (
            const NumberInputFormat(
              style: NumberInputStyle.unit,
              unit: 'kilometer-per-hour',
            ),
            {'style': 'unit', 'unit': 'kilometer-per-hour'},
            88,
            120,
          ),
        ]) {
          final intl = _IntlFormat(locale, nativeOptions.jsify() as JSObject);
          final formatter = numberFormatter(locale: locale, options: options);
          for (final n in [
            value,
            -value,
            double.infinity,
            double.negativeInfinity,
            double.nan,
          ]) {
            expect(formatter.format(n), intl.format(n));
            expect(formatter.formatToParts(n), [
              for (final part in intl.formatToParts(n).toDart)
                (type: part.type, value: part.value),
            ]);
          }
          for (final (a, b) in [(value, end), (-end, -value), (value, value)]) {
            expect(formatter.formatRangeToParts(a, b), [
              for (final p in intl.formatRangeToParts(a, b).toDart)
                (type: p.type, value: p.value, source: p.source),
            ]);
          }
          expect(
            formatter.formatRange(-end, -value),
            intl.formatRange(-end, -value),
          );
          expect(
            formatNumber(value, locale: locale, options: options),
            intl.format(value),
          );
          expect(formatNumberToParts(value, locale: locale, options: options), [
            for (final part in intl.formatToParts(value).toDart)
              (type: part.type, value: part.value),
          ]);
          expect(
            formatNumberRange(value, end, locale: locale, options: options),
            intl.formatRange(value, end),
          );
        }
      }
    },
  );
}
