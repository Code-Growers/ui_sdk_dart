// Ported from upstream packages/core/test/date.test.ts: the ISO date
// helpers and the date reading cases not covered by date_text_test.dart.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

String? read(String text, String locale, {String? reference}) {
  final date = parseDate(
    text,
    locale: locale,
    referenceDate: reference == null ? null : parseCivilDate(reference),
  );
  return date == null ? null : isoDay(date);
}

void main() {
  group('ISO dates', () {
    test("a real date is an ISO date, and an impossible one isn't", () {
      expect(isIsoDate('2026-10-16'), isTrue);
      expect(isIsoDate('2028-02-29'), isTrue);
      expect(isIsoDate('2026-02-29'), isFalse);
      expect(isIsoDate('2026-13-01'), isFalse);
      expect(isIsoDate('2026-1-16'), isFalse);
      expect(isIsoDate('2026-10-16T00:00'), isFalse);
      expect(isIsoDate(null), isFalse);
    });

    test('dates split into their parts and back', () {
      expect(dateParts('2026-10-16'), (year: 2026, month: 10, day: 16));
      expect(isoDate(2026, 10, 16), '2026-10-16');
      expect(isoDate(33, 1, 5), '0033-01-05');
      expect(isoDate(2026, 2, 30), isNull);
    });

    test('months have their lengths, with February 29 in leap years only', () {
      expect(daysInMonth(2026, 1), 31);
      expect(daysInMonth(2026, 4), 30);
      expect(daysInMonth(2026, 2), 28);
      expect(daysInMonth(2028, 2), 29);
      expect(daysInMonth(1900, 2), 28);
      expect(daysInMonth(2000, 2), 29);
    });
  });

  group('date arithmetic', () {
    test('adding days crosses months, years and daylight saving changes', () {
      expect(addDays('2026-10-31', 1), '2026-11-01');
      expect(addDays('2026-12-31', 1), '2027-01-01');
      expect(addDays('2026-03-01', -1), '2026-02-28');
      expect(addDays('2026-03-29', -1), '2026-03-28');
      expect(addDays('2026-10-16', 365), '2027-10-16');
    });

    test('adding months keeps the day where it can', () {
      expect(addMonths('2026-01-31', 1), '2026-02-28');
      expect(addMonths('2028-01-31', 1), '2028-02-29');
      expect(addMonths('2026-03-31', -1), '2026-02-28');
      expect(addMonths('2026-11-16', 2), '2027-01-16');
      expect(addMonths('2026-01-16', -13), '2024-12-16');
    });

    test('adding years moves February 29 to February 28 in a common year', () {
      expect(addYears('2028-02-29', 1), '2029-02-28');
      expect(addYears('2026-10-16', -10), '2016-10-16');
    });

    test('arithmetic stays within the years an ISO date can hold', () {
      expect(addDays('9999-12-31', 1), '9999-12-31');
      expect(addMonths('0001-01-16', -1), '0001-01-01');
      expect(addYears('9999-06-01', 1), '9999-12-31');
    });

    test('days between counts whole days, whatever the time zone', () {
      expect(daysBetween('2026-03-01', '2026-04-01'), 31);
      expect(daysBetween('2026-10-20', '2026-10-16'), -4);
      expect(daysBetween('2000-01-01', '2026-10-16'), 9785);
    });

    test('weekdays count from Sunday, like Date#getDay', () {
      expect(weekday('2026-10-16'), 5);
      expect(weekday('2026-10-18'), 0);
      expect(weekday('1970-01-01'), 4);
      expect(weekday('1969-12-31'), 3);
      expect(weekday('0001-01-01'), 1);
    });

    test('weeks start on the day asked for', () {
      expect(startOfWeek('2026-10-16'), '2026-10-11');
      expect(startOfWeek('2026-10-16', 1), '2026-10-12');
      expect(startOfWeek('2026-10-12', 1), '2026-10-12');
      expect(startOfWeek('2026-10-16', 6), '2026-10-10');
      expect(endOfWeek('2026-10-16', 1), '2026-10-18');
    });

    test('the end of the month is its last day', () {
      expect(endOfMonth('2026-02-10'), '2026-02-28');
      expect(endOfMonth('2026-10-16'), '2026-10-31');
    });

    test('a date is clamped between optional bounds', () {
      expect(clampDate('2026-10-16', '2026-10-20'), '2026-10-20');
      expect(clampDate('2026-10-16', null, '2026-10-01'), '2026-10-01');
      expect(clampDate('2026-10-16'), '2026-10-16');
    });

    test("a date that isn't real throws, so a bad value fails loudly", () {
      expect(() => addDays('2026-02-30', 1), throwsRangeError);
    });
  });

  group('month grids', () {
    test('six weeks starting on Sunday, with the months around it filling '
        'in', () {
      final weeks = monthGrid('2026-10-16');
      expect(weeks, hasLength(6));
      expect(weeks[0], [
        '2026-09-27',
        '2026-09-28',
        '2026-09-29',
        '2026-09-30',
        '2026-10-01',
        '2026-10-02',
        '2026-10-03',
      ]);
      expect(weeks[5][6], '2026-11-07');
    });

    test('weeks start on the locale\'s day', () {
      expect(monthGrid('2026-10-01', weekStartsOn: 1)[0][0], '2026-09-28');
      expect(monthGrid('2026-11-01', weekStartsOn: 1)[0][0], '2026-10-26');
    });

    test(
      'without fixed weeks, a grid has only the weeks the month touches',
      () {
        expect(monthGrid('2026-02-01', fixedWeeks: false), hasLength(4));
        expect(monthGrid('2026-10-01', fixedWeeks: false), hasLength(5));
        expect(monthGrid('2026-08-01', fixedWeeks: false), hasLength(6));
      },
    );
  });

  test('a tag Intl rejects starts weeks on Monday', () {
    expect(firstDayOfWeek('not a locale!'), 1);
  });

  group('typing a date', () {
    test('right-to-left locales have no invisible marks in their hint', () {
      final hint = DateTextFormat('ar-EG').format(DateTime.utc(2026, 10, 16));
      expect(hint, isNot(matches(RegExp('[‎‏؜]'))));
    });

    test('reads ISO dates in any locale', () {
      expect(read('2026-10-16', 'en-US'), '2026-10-16');
      expect(read(' 2026-10-16 ', 'de'), '2026-10-16');
    });

    test("reads digits alone, as a phone's number pad types them", () {
      expect(read('10162026', 'en-US'), '2026-10-16');
      expect(read('16102026', 'de'), '2026-10-16');
      expect(read('161026', 'de', reference: '2026-01-01'), '2026-10-16');
    });

    test('two-digit years land near the reference year', () {
      expect(read('10/16/26', 'en-US', reference: '2026-01-01'), '2026-10-16');
      expect(read('3/4/70', 'en-US', reference: '2026-01-01'), '1970-03-04');
      expect(read('3/4/46', 'en-US', reference: '2026-01-01'), '2046-03-04');
    });

    test('a missing year is the reference year', () {
      expect(read('10/16', 'en-US', reference: '2026-01-01'), '2026-10-16');
      expect(read('16.10.', 'de', reference: '2027-05-01'), '2027-10-16');
    });

    test('reads a pasted label with its weekday', () {
      expect(read('Friday, October 16, 2026', 'en-US'), '2026-10-16');
    });

    test('reads the words some locales write between numbers', () {
      expect(read('2026年10月16日', 'ja'), '2026-10-16');
      expect(read('2026년 10월 16일', 'ko'), '2026-10-16');
    });

    // The long dates ICU shows, as upstream formats them with
    // `dateStyle: "long"`.
    test('reads the long date each locale shows, with its month name as '
        'written there', () {
      const shown = {
        'sv': '16 oktober 2026',
        'th': '16 ตุลาคม 2569',
        'hi': '16 अक्टूबर 2026',
        'ga': '16 Deireadh Fómhair 2026',
        'he': '16 באוקטובר 2026',
        'ca': '16 d’octubre del 2026',
        'vi': '16 tháng 10, 2026',
        'da': '16. oktober 2026',
      };
      for (final MapEntry(key: locale, value: text) in shown.entries) {
        expect(read(text, locale), '2026-10-16', reason: '$locale $text');
      }
      expect(read('fredag den 16. oktober 2026', 'da'), '2026-10-16');
      expect(read('16 tháng 1, 2026', 'vi'), '2026-01-16');
    });

    test("reads a month name date in the numeric order when the long one "
        "doesn't fit, and numbers as numbers", () {
      const shown = {
        'mg': '2026 Des 10',
        'ug': '2026 10-دېكابىر، پەيشەنبە',
        'cs': '10. 12. 2026',
        'fi': '10.12.2026',
        'bg': '10.12.2026 г.',
        'ja': '2026/12/10',
      };
      for (final MapEntry(key: locale, value: text) in shown.entries) {
        expect(read(text, locale), '2026-12-10', reason: '$locale $text');
      }
    });

    test("reads a locale's own order before the ISO shape, and the short "
        "date's order when typed with its separator", () {
      expect(read('2026-05-01', 'ky-KG'), '2026-01-05');
      expect(read('2026-05-01', 'en-US'), '2026-05-01');
      expect(read('1/5/26', 'zu-ZA', reference: '2026-01-01'), '2026-01-05');
      expect(read('2026-01-05', 'zu-ZA'), '2026-01-05');
    });
  });

  // Upstream's weekdayNames(locale, width, weekStartsOn) is
  // DateTextFormat.weekdayNames, whose list always starts on Sunday.
  group('names and labels', () {
    const twoLetter = CalendarWeekdayFormat.twoLetter;
    test(
      "two-letter weekday names fall back to short ones where they'd repeat",
      () {
        expect(DateTextFormat('en-US').weekdayNames(twoLetter), [
          'Su',
          'Mo',
          'Tu',
          'We',
          'Th',
          'Fr',
          'Sa',
        ]);
        expect(DateTextFormat('de-DE').weekdayNames(twoLetter)[1], 'Mo');
        final ar = DateTextFormat('ar');
        expect(
          ar.weekdayNames(twoLetter),
          ar.weekdayNames(CalendarNameFormat.short),
        );
      },
    );

    test('two-letter weekday names cut between whole characters', () {
      final ml = DateTextFormat('ml');
      final short = ml.weekdayNames(CalendarNameFormat.short);
      for (final (day, name) in ml.weekdayNames(twoLetter).indexed) {
        expect(short[day].startsWith(name), isTrue);
        expect(name.endsWith('്'), isFalse);
      }
    });
  });
}
