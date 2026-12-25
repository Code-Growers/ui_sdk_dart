import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

DateTime day(int month, int day) => DateTime.utc(2024, month, day);
void main() {
  test(
    'two-letter weekdays preserve whole characters and distinct headings',
    () {
      const compact = CalendarWeekdayFormat.twoLetter;
      final en = CalendarController(
        locale: 'en-US',
        weekdayFormat: compact,
      ).labels;
      expect(en.weekdays, ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa']);
      expect(en.weekdayName(1), 'Monday');
      final picker = DatePickerController(
        locale: 'de-DE',
        weekdayFormat: compact,
      );
      expect(picker.calendar.labels.weekdays[1], 'Mo');
      final ar = DateTextFormat('ar');
      expect(
        ar.weekdayNames(compact),
        ar.weekdayNames(CalendarNameFormat.short),
      );
      final ml = DateTextFormat('ml');
      final short = ml.weekdayNames(CalendarNameFormat.short);
      for (final (index, label) in ml.weekdayNames(compact).indexed) {
        expect(short[index].startsWith(label), isTrue);
        expect(label.endsWith('്'), isFalse);
      }
    },
  );

  test(
    'interval headings share fields and preserve distinct era and year names',
    () {
      String heading(String locale, int year, int month, int length) =>
          CalendarLabels.localized(locale).heading(
            DateTime.utc(year, month),
            DateTime.utc(year, month + length - 1),
          );
      expect(heading('en', 2026, 10, 3), 'October – December 2026');
      expect(heading('de', 2026, 12, 2), 'Dezember 2026 – Januar 2027');
      expect(heading('fi', 2019, 4, 2), 'huhti–toukokuu 2019');
      expect(heading('ja-JP-u-ca-japanese', 2019, 4, 2), '平成31年4月～令和元年5月');
      expect(heading('ja-JP-u-ca-japanese', 2019, 5, 2), '令和元年5月～6月');
      expect(heading('zh-TW-u-ca-roc', 2026, 12, 2), '民國 115年12月至116年1月');
      expect(
        DateTextFormat('ak-u-ca-japanese').formatMonthRange(
          DateTime.utc(2026, 2),
          DateTime.utc(2027, 11),
          CalendarNameFormat.short,
        ),
        'Ɔgyefoɔ 8– Obubuo 2027 Reiwa',
      );
      const custom = CalendarLabels();
      expect(
        custom.heading(DateTime.utc(2026, 12), DateTime.utc(2027)),
        'December 2026 – January 2027',
      );
    },
  );
  test(
    'month headings name the era on the first day and grids use full month names',
    () {
      final japanese = CalendarLabels.localized('ja-JP-u-ca-japanese');
      expect(japanese.month(DateTime.utc(2019, 4)), '平成31年4月');
      expect(japanese.month(DateTime.utc(2019, 5)), '令和元年5月');
      expect(
        CalendarLabels.localized(
          'zh-TW-u-ca-roc',
        ).month(DateTime.utc(1911, 11)),
        '民國前1年11月',
      );
      final narrow = CalendarLabels.localized(
        'en',
        monthFormat: CalendarNameFormat.narrow,
      );
      expect(narrow.month(DateTime.utc(2026, 10)), 'O 2026');
      expect(narrow.gridMonth(DateTime.utc(2026, 10)), 'October 2026');
    },
  );
  test('period choices use standalone months and the era on January 1', () {
    final ru = CalendarController(locale: 'ru');
    expect(ru.choices(CalendarChoice.month).first.label, 'январь');
    final ja = CalendarController(
      locale: 'ja-JP-u-ca-japanese',
      today: DateTime.utc(2019, 5, 1),
    );
    expect(
      ja
          .choices(CalendarChoice.year)
          .firstWhere((o) => o.value == '2019')
          .label,
      '平成31年',
    );
    expect(
      ja
          .choices(CalendarChoice.year)
          .firstWhere((o) => o.value == '2020')
          .label,
      '令和2年',
    );
    expect(DateTextFormat('zh-TW-u-ca-roc').formatYear(1911), '民國前1年');
    expect(DateTextFormat('ja-JP-u-ca-japanese').formatYear(1868), '慶応4年');
    expect(DateTextFormat('th-TH').formatYear(9999), 'พ.ศ. 10542');
  });
  test(
    'week starts follow the region, likely script region and explicit overrides',
    () {
      for (final (tag, start) in [
        ('en-MV', 5),
        ('en-AF', 6),
        ('pt-PT', 0),
        ('pt-CH', 1),
        ('zh-Hant', 0),
        ('zh-Hans', 1),
        ('en-US-u-nu-arab-fw-thu', 4),
        ('en-GB-u-fw-sun', 0),
        ('he', 0),
        ('tl', 0),
        ('bad tag', 1),
      ]) {
        expect(firstDayOfWeek(tag), start, reason: tag);
      }
      final c = CalendarController(
        locale: 'en-US-u-fw-thu',
        today: DateTime.utc(2026, 10, 16),
      );
      expect(c.grid.first.weekday, DateTime.thursday);
      c.move(CalendarKey.home);
      expect(c.focused, DateTime.utc(2026, 10, 15));
      expect(
        CalendarController(
          locale: 'en-US-u-fw-thu',
          weekStartsOn: 3,
        ).weekStartsOn,
        3,
      );
    },
  );
  test('day labels retain language, calendar era and digit overrides', () {
    final date = DateTime.utc(2019, 5, 1);
    final labels = CalendarController(locale: 'ja-JP-u-ca-japanese').labels;
    expect(labels.day(date), '令和元年5月1日水曜日');
    expect(labels.dayNumber(date), '1');
    expect(labels.weekdayName(3), '水曜日');
    expect(
      CalendarController(locale: 'de-u-nu-arab').labels.dayNumber(date),
      '١',
    );
    expect(CalendarController().labels.day(date), 'Wednesday, May 1, 2019');
  });
  test('vetoing echoed month and range changes preserves focus and anchor', () {
    late final CalendarController c;
    var veto = true;
    c = CalendarController(
      controlled: true,
      controlledMonth: true,
      today: day(1, 20),
      mode: CalendarMode.range,
      onMonthChange: (event) {
        c.syncMonth(event.value);
        if (veto) event.cancel();
      },
      onChange: (event) {
        c.syncValue(event.value);
        if (veto) event.cancel();
      },
    );
    expect(c.setMonth(day(2, 1)), false);
    expect(c.month, day(1, 1));
    expect(c.focused, day(1, 20));
    expect(c.press(day(1, 20)), true);
    expect(c.press(day(1, 21)), false);
    expect(c.anchor, day(1, 20));
    expect(c.value, isEmpty);
    veto = false;
    expect(c.press(day(1, 21)), true);
    expect(c.value, [day(1, 20), day(1, 21)]);
    expect(c.anchor, isNull);
    expect(c.setMonth(day(2, 1)), true);
    // The tab stop leaves the month with it, for the first day to pick.
    expect(c.focused, day(2, 1));
  });
  test('today uses the requested zone across midnight and DST', () {
    final instant = DateTime.utc(2026, 3, 9, 4, 30);
    expect(
      calendarToday(timeZone: 'America/New_York', instant: instant),
      DateTime.utc(2026, 3, 9),
    );
    expect(
      calendarToday(timeZone: 'America/Chicago', instant: instant),
      DateTime.utc(2026, 3, 8),
    );
    expect(
      CalendarController(today: instant, timeZone: 'America/Chicago').today,
      DateTime.utc(2026, 3, 9),
    );
  });

  test('month navigation clamps leap years and respects the first weekday', () {
    final c = CalendarController(
      today: day(1, 31),
      weekStartsOn: 1,
      fixedWeeks: true,
      min: day(1, 10),
      max: day(3, 2),
    );
    c.move(CalendarKey.pageDown);
    expect(c.focused, day(2, 29));
    expect(c.grid.first, day(1, 29));
    expect(c.grid.length, 42);
    c.move(CalendarKey.home);
    expect(c.focused, day(2, 26));
    c.move(CalendarKey.end);
    expect(c.focused, day(3, 2));
    expect(c.canPage(1), isFalse);
  });
  test('range preserves anchor across forbidden dates and vetoes', () {
    var veto = true;
    final c = CalendarController(
      today: day(3, 10),
      mode: CalendarMode.range,
      minDays: 2,
      unavailable: (d) => d.day == 13,
      onChange: (change) {
        if (veto) change.cancel();
      },
    );
    c.press(day(3, 12));
    expect(c.press(day(3, 14)), isFalse);
    expect(c.anchor, day(3, 12));
    c.press(day(3, 11));
    expect(c.anchor, day(3, 12));
    expect(c.value, isEmpty);
    veto = false;
    c.press(day(3, 11));
    expect(c.value, [day(3, 11), day(3, 12)]);
    expect(c.anchor, isNull);
    c.press(day(3, 16));
    expect(c.cancelRange(), isTrue);
    expect(c.value.length, 2);
  });
  test(
    'two-month page moves the tab stop with it and clamps the final window',
    () {
      final c = CalendarController(
        today: day(1, 31),
        months: 2,
        max: day(5, 10),
        pageBy: CalendarPageBy.page,
        locale: 'cs-CZ',
      );
      expect(c.weekStartsOn, 1);
      c.move(CalendarKey.right);
      expect(c.month, day(1, 1));
      expect(c.focused, day(2, 1));
      final visible = [
        for (var i = 0; i < 2; i++)
          ...c.gridAt(i).where((d) => c.showsCell(d, c.monthAt(i))),
      ];
      expect(visible.toSet().length, visible.length);
      c.page(1);
      expect(c.focused, day(3, 1));
      c.page(1);
      expect(c.month, day(4, 1));
      expect(c.focused, day(4, 1));
      expect(c.canPage(1), false);
    },
  );
  test(
    'controlled calendar requests updates and respects independent vetoes',
    () {
      var allowFocus = false;
      var allowAnchor = false;
      final requested = <List<DateTime>>[];
      final months = <DateTime>[];
      final c = CalendarController(
        today: day(1, 5),
        controlled: true,
        controlledMonth: true,
        mode: CalendarMode.range,
        onChange: (e) => requested.add(e.value),
        onMonthChange: (e) => months.add(e.value),
        onFocusedChange: (e) {
          if (!allowFocus) e.cancel();
        },
        onAnchorChange: (e) {
          if (!allowAnchor) e.cancel();
        },
      );
      c.page(1);
      expect(months, [day(2, 1)]);
      expect(c.month, day(1, 1));
      c.syncMonth(months.single);
      expect(c.focused, day(2, 1));
      expect(c.press(day(2, 8)), false);
      allowFocus = true;
      expect(c.press(day(2, 8)), false);
      allowAnchor = true;
      expect(c.press(day(2, 8)), true);
      allowAnchor = false;
      expect(c.cancelRange(), false);
      expect(c.press(day(2, 10)), false);
      expect(requested, isEmpty);
      allowAnchor = true;
      expect(c.press(day(2, 10)), true);
      expect(c.value, isEmpty);
      c.syncValue(requested.single);
      expect(c.value, [day(2, 8), day(2, 10)]);
    },
  );
  test('multiple toggles once per civil day and keeps values sorted', () {
    final c = CalendarController(mode: CalendarMode.multiple);
    c.press(day(6, 3));
    c.press(day(6, 1));
    c.press(DateTime(2024, 6, 3, 21));
    expect(c.value, [day(6, 1)]);
  });

  test('a month grid ends in the last month an ISO date can hold', () {
    for (var start = 0; start < 7; start++) {
      final weeks = monthGrid(
        '9999-12-01',
        weekStartsOn: start,
        fixedWeeks: false,
      );
      expect(weeks.length, inInclusiveRange(5, 6));
      expect(weeks.last, contains('9999-12-31'));
    }
    expect(monthGrid('2026-02-01', fixedWeeks: false), hasLength(4));
  });
}
