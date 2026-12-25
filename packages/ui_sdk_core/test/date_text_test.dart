import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  final reference = DateTime.utc(2026, 6, 1);
  test(
    'typed dates follow local field order, digits, names and calendar years',
    () {
      for (final (locale, typed, expected) in [
        ('en-US', 'Octo 16', '2026-10-16'),
        ('en-US', 'Friday, October 16, 2026', '2026-10-16'),
        ('de', '161026', '2026-10-16'),
        ('chr', 'ᏚᏂᏅᏗ 16, 2026', '2026-10-16'),
        ('ff-Adlm', '𞥑𞥖 𞤒𞤢𞤪𞤳𞤮⹁ 𞥒𞥐𞥒𞥖', '2026-10-16'),
        ('en-GB', '16/10/2026', '2026-10-16'),
        ('en-US', '3/4/46', '2046-03-04'),
        ('en-US', '3/4/47', '1947-03-04'),
        ('ja', '２０２６年１０月１６日', '2026-10-16'),
        ('ko', '2026년 10월 16일', '2026-10-16'),
        ('ar-EG', '١٦/١٠/٢٠٢٦', '2026-10-16'),
        ('ru', '16 января 2026', '2026-01-16'),
        ('es', '16 de octubre de 2026', '2026-10-16'),
        ('vi', '16 tháng 1, 2026', '2026-01-16'),
        ('da', 'fredag den 16. oktober 2026', '2026-10-16'),
        ('ky-KG', '2026-05-01', '2026-01-05'),
        ('zu-ZA', '1/5/26', '2026-01-05'),
        ('haw', '5/i/26', '2026-01-05'),
        ('haw', '16/x/26', '2026-10-16'),
        ('th-TH', '16/10/69', '2026-10-16'),
        ('th-TH', '16/10', '2026-10-16'),
        ('en-US-u-ca-buddhist', '10/16/2569 BE', '2026-10-16'),
        ('ar-u-ca-roc', '5/1/115 جمهورية الصي', '2026-01-05'),
        ('zh-TW-u-ca-roc', '民國115/10/16', '2026-10-16'),
        ('ja-JP-u-ca-japanese', 'R8/10/16', '2026-10-16'),
        ('ja-JP-u-ca-japanese', '令和8年10月16日', '2026-10-16'),
        ('ja-JP-u-ca-japanese', '令和元年10月16日', '2019-10-16'),
        ('ja-JP-u-ca-japanese', '平成31年4月30日', '2019-04-30'),
        ('ja-JP-u-ca-japanese', '平成元年1月8日', '1989-01-08'),
      ]) {
        expect(
          parseDate(typed, locale: locale, referenceDate: reference),
          parseCivilDate(expected),
          reason: '$locale $typed',
        );
      }
    },
  );

  test(
    'invalid calendar dates, era boundaries and ambiguous month names stay invalid',
    () {
      for (final (locale, typed) in [
        ('ja-JP-u-ca-japanese', '平成31年5月1日'),
        ('ja-JP-u-ca-japanese', '令和元年4月30日'),
        ('zh-TW-u-ca-roc', '民國前1/10/16'),
        ('fr', 'jui 16'),
        ('en-US', '02/29/2025'),
        ('en-US', 'tomorrow'),
        ('en-US', '9999999999999999999999999999999/01/2026'),
        ('en-US', '1/2/3/4'),
      ]) {
        expect(
          parseDate(typed, locale: locale, referenceDate: reference),
          isNull,
          reason: '$locale $typed',
        );
      }
    },
  );

  test(
    'accessible dates use contextual month names, eras and locale digits',
    () {
      for (final (locale, date, label) in [
        ('en-US', '2026-10-16', 'Friday, October 16, 2026'),
        ('ca', '2026-04-04', 'dissabte, 4 d’abril del 2026'),
        ('ru', '2026-01-16', 'пятница, 16 января 2026 г.'),
        ('ja-JP-u-ca-japanese', '2019-05-01', '令和元年5月1日水曜日'),
        ('zh-TW-u-ca-roc', '2026-10-16', '民國115年10月16日星期五'),
        ('de-u-nu-arab', '2026-10-16', 'Freitag, ١٦. Oktober ٢٠٢٦'),
      ]) {
        expect(
          DateTextFormat(locale).formatLong(parseCivilDate(date)!),
          label,
          reason: locale,
        );
      }
    },
  );

  test('numeric display and field hints use the same local grammar', () {
    for (final (locale, expected) in [
      ('en-US', '10/16/2026'),
      ('de', '16.10.2026'),
      ('ja-JP-u-ca-japanese', 'R8/10/16'),
      ('zh-TW-u-ca-roc', '民國115/10/16'),
      ('th-TH', '16/10/2569'),
      ('ar-EG-u-nu-latn', '16/10/2026'),
    ]) {
      final format = DateTextFormat(locale), day = DateTime.utc(2026, 10, 16);
      expect(format.format(day), expected, reason: locale);
      expect(format.parse(expected), day, reason: locale);
    }
    expect(DateTextFormat('de').placeholder, 'TT.MM.JJJJ');
  });

  test('text far longer than any date is refused right away', () {
    final watch = Stopwatch()..start();
    expect(parseDate('日' * 4000, locale: 'ja'), isNull);
    expect(parseDate('a' * 1000000, locale: 'en-US'), isNull);
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    expect(
      parseDate('${' ' * 300}2026年10月16日金曜日', locale: 'ja'),
      DateTime.utc(2026, 10, 16),
    );
  });
}
