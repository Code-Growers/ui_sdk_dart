import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the upstream parse-date-eras.test.ts cases added in fe2260ea.
void main() {
  for (final (locale, text, date) in [
    ('pt', 'sexta-feira, 16 de outubro de 2026', DateTime.utc(2026, 10, 16)),
    ('fa', '۵ ژانویهٔ ۲۰۲۶', DateTime.utc(2026, 1, 5)),
    ('he', '16 באוק׳ 2026', DateTime.utc(2026, 10, 16)),
    ('ja-JP-u-ca-japanese', '令和元年5月1日水曜日', DateTime.utc(2019, 5, 1)),
    ('de-u-ca-buddhist', '16.10.2569 BE', DateTime.utc(2026, 10, 16)),
    ('de-u-ca-buddhist', '16.10.69 BE', DateTime.utc(2026, 10, 16)),
    ('zu-ZA', '10.16.26', DateTime.utc(2026, 10, 16)),
    ('zu-ZA', '10.16.2026', DateTime.utc(2026, 10, 16)),
    ('zu-ZA', '2026.10.16', DateTime.utc(2026, 10, 16)),
  ]) {
    test('reads a date as the locale writes it: $locale $text', () {
      expect(
        parseDate(text, locale: locale, referenceDate: DateTime.utc(2026)),
        date,
      );
    });
  }

  // German cuts the ROC year to two digits in short dates, so "14" could be
  // 1925 or 2025.
  for (final text in ['23. August 14 Minguo', '23.08.14 Minguo']) {
    test('refuses a year its era makes ambiguous: $text', () {
      expect(
        parseDate(
          text,
          locale: 'de-u-ca-roc',
          referenceDate: DateTime.utc(2026, 12, 22),
        ),
        isNull,
      );
    });
  }
}
