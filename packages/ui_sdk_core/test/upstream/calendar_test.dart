import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream calendar.test.ts cases that no other Dart
/// test checks. Upstream drives a DOM adapter; here the parts are resolved
/// the way a renderer reads them, and a click, Enter or Space is the day's
/// `press`, a key its `navigate`, and focus landing on a day its `didFocus`.
DateTime d(String iso) => parseCivilDate(iso)!;
DateTime m(String month) => d('$month-01');

typedef _Calendar =
    PrimitiveInstance<
      SdkCalendarOptions,
      List<String>,
      CalendarApi,
      CalendarParts
    >;

_Calendar mount({
  CalendarMode mode = CalendarMode.single,
  List<DateTime> defaultValue = const [],
  DateTime? month,
  DateTime? defaultMonth,
  DateTime? min,
  DateTime? max,
  bool Function(DateTime)? unavailable,
  bool disabled = false,
  bool readOnly = false,
  bool deselectable = false,
  int months = 1,
  CalendarNameFormat monthFormat = CalendarNameFormat.long,
  String? locale,
  int minDays = 1,
  int? maxDays,
  void Function(ValueChange<List<DateTime>, CalendarReason>)? onValueChange,
  void Function(ValueChange<DateTime, CalendarNavigationReason>)? onMonthChange,
  void Function(ValueChange<DateTime, CalendarNavigationReason>)?
  onFocusedChange,
  void Function(ValueChange<DateTime?, CalendarAnchorReason>)? onAnchorChange,
}) {
  final instance = calendarPrimitive.create(
    SdkCalendarOptions.declarative(
      today: d('2026-10-16'),
      mode: mode,
      defaultValue: defaultValue,
      month: month,
      defaultMonth: defaultMonth,
      min: min,
      max: max,
      unavailable: unavailable,
      disabled: disabled,
      readOnly: readOnly,
      deselectable: deselectable,
      months: months,
      monthFormat: monthFormat,
      locale: locale,
      minDays: minDays,
      maxDays: maxDays,
      onValueChange: onValueChange,
      onMonthChange: onMonthChange,
      onFocusedChange: onFocusedChange,
      onAnchorChange: onAnchorChange,
    ),
  );
  addTearDown(instance.dispose);
  return instance;
}

extension on _Calendar {
  CalendarController get c => api.controller;

  /// The day in its own month's grid, or in grid [offset].
  CalendarDayState day(String iso, {int? offset}) {
    final date = d(iso);
    final index =
        offset ??
        List.generate(
          c.months,
          (i) => i,
        ).firstWhere((i) => CalendarController.sameMonth(c.monthAt(i), date));
    return parts.day.resolve(CalendarDayProps(date, offset: index));
  }

  /// A day of another month, shown at the edge of the first grid.
  CalendarDayState outside(String iso) =>
      parts.day.resolve(CalendarDayProps(d(iso)));

  /// The visible cells of every grid shown, by grid.
  List<List<DateTime>> get visible => [
    for (var i = 0; i < c.months; i++)
      [
        for (final week in parts.grid.resolve(i).weeks)
          for (final date in week)
            if (parts.day.resolve(CalendarDayProps(date, offset: i)).visible)
              date,
      ],
  ];

  List<String> get stops => [
    for (var i = 0; i < c.months; i++)
      for (final date in visible[i])
        if (parts.day.resolve(CalendarDayProps(date, offset: i)).tabStop)
          isoDay(date),
  ];

  // Intl puts thin spaces around a range's dash.
  String get heading =>
      parts.heading.resolve(null).text.replaceAll(RegExp(r'\s'), ' ');
  String get focused => isoDay(c.focused);
  List<String> get value => c.value.map(isoDay).toList();
}

void main() {
  group('the calendar model', () {
    test('matchers name dates by data or by function', () {
      final matchers = [
        DateMatcher.date(d('2026-10-24')),
        DateMatcher.range(d('2026-12-24'), d('2026-12-26')),
        DateMatcher.weekdays([0]),
        DateMatcher.where((date) => date.day == 13),
      ];
      expect(matchesDate(d('2026-10-24'), matchers), isTrue);
      expect(matchesDate(d('2026-12-25'), matchers), isTrue);
      expect(matchesDate(d('2026-10-18'), matchers), isTrue);
      expect(matchesDate(d('2026-11-13'), matchers), isTrue);
      expect(matchesDate(d('2026-10-16'), matchers), isFalse);
      expect(
        matchesDate(d('2026-10-01'), [DateMatcher.before(d('2026-10-02'))]),
        isTrue,
      );
      expect(
        matchesDate(d('2026-10-01'), [DateMatcher.after(d('2026-10-01'))]),
        isFalse,
      );
      expect(matchesDate(d('2026-10-01'), null), isFalse);
      // A list of them is what a calendar takes as unavailable.
      final c = CalendarController(
        today: d('2026-10-16'),
        unavailable: dateMatchers(matchers),
      );
      expect(c.isPickable(d('2026-10-24')), isFalse);
      expect(c.isPickable(d('2026-10-16')), isTrue);
    });

    test('the months turn only as far as a date needs', () {
      String shown(
        String date,
        String first,
        int count, [
        CalendarPageBy by = CalendarPageBy.month,
      ]) {
        final c = CalendarController(
          today: m(first),
          initialMonth: m(first),
          months: count,
          pageBy: by,
        );
        c.focus(d(date));
        return isoDay(c.month).substring(0, 7);
      }

      expect(shown('2026-11-01', '2026-10', 1), '2026-11');
      expect(shown('2026-11-01', '2026-10', 2), '2026-10');
      expect(shown('2026-12-01', '2026-10', 2), '2026-11');
      expect(shown('2026-12-01', '2026-10', 2, CalendarPageBy.page), '2026-12');
      expect(shown('2026-09-30', '2026-10', 2, CalendarPageBy.page), '2026-08');
    });

    test('outside days show only at the outer edges of the months shown', () {
      final two = mount(defaultMonth: m('2026-10'), months: 2);
      final first = two.parts.grid.resolve(0).weeks.first;
      expect(
        first
            .take(4)
            .map(
              (date) => two.parts.day.resolve(CalendarDayProps(date)).visible,
            )
            .toList(),
        [true, true, true, true],
      );
      final leading = two.outside('2026-09-27');
      expect((leading.outside, leading.visible), (true, true));
      final lastWeek = two.parts.grid.resolve(1).weeks.last;
      expect(
        lastWeek.where((date) {
          final cell = two.parts.day.resolve(CalendarDayProps(date, offset: 1));
          return cell.outside && cell.visible;
        }).length,
        5,
      );
      // A middle month shows none of the days around it.
      final three = mount(defaultMonth: m('2026-10'), months: 3);
      final middle = three.parts.grid.resolve(1).weeks.last.last;
      expect(
        three.parts.day.resolve(CalendarDayProps(middle, offset: 1)).visible,
        isFalse,
      );
    });
  });

  group('calendar', () {
    test('renders a month with its weekdays, heading and labels', () {
      final calendar = mount(defaultMonth: m('2026-10'));
      final parts = calendar.parts;
      expect(calendar.heading, 'October 2026');
      expect(
        [for (var i = 0; i < 7; i++) parts.weekday.resolve(i).label],
        ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
      );
      expect(parts.weekday.resolve(0).name, 'Sunday');
      final grid = parts.grid.resolve(0);
      expect(grid.label, 'October 2026');
      // Five weeks, under the row of weekdays.
      expect(grid.weeks, hasLength(5));
      final today = calendar.day('2026-10-16');
      expect(today.label, 'Friday, October 16, 2026');
      expect(today.text, '16');
      expect(today.today, isTrue);
      final outside = calendar.outside('2026-09-27');
      expect((outside.outside, outside.tabStop), (true, false));
    });

    test(
      "the heading's state has the first month shown, to format it yourself",
      () {
        final calendar = mount(defaultMonth: m('2026-10'), months: 2);
        expect(calendar.parts.heading.resolve(null).month, m('2026-10'));
      },
    );

    test(
      "Page Up and Down turn months, with Shift years, and Home and End go to the week's ends",
      () {
        final calendar = mount(defaultValue: [d('2026-10-16')]);
        calendar.day('2026-10-16').navigate(CalendarKey.pageDown);
        expect(
          [calendar.heading, calendar.focused],
          ['November 2026', '2026-11-16'],
        );
        calendar.day('2026-11-16').navigate(CalendarKey.pageDown, shift: true);
        expect(
          [calendar.heading, calendar.focused],
          ['November 2027', '2027-11-16'],
        );
        calendar.day('2027-11-16').navigate(CalendarKey.home);
        expect(calendar.focused, '2027-11-14');
        calendar.day('2027-11-14').navigate(CalendarKey.end);
        expect(calendar.focused, '2027-11-20');
      },
    );

    test('keys stop at min and max, and so do Previous and Next', () {
      final calendar = mount(
        defaultValue: [d('2026-10-10')],
        min: d('2026-10-10'),
        max: d('2026-10-20'),
      );
      calendar.day('2026-10-10').navigate(CalendarKey.left);
      expect(calendar.focused, '2026-10-10');
      calendar.day('2026-10-10').navigate(CalendarKey.pageDown);
      expect(calendar.focused, '2026-10-20');
      expect(calendar.parts.previous.resolve(null).disabled, isTrue);
      expect(calendar.parts.next.resolve(null).disabled, isTrue);
      expect(calendar.day('2026-10-21').pickable, isFalse);
    });

    test(
      'Previous and Next turn the month and keep the tab stop in the grid',
      () {
        final months = <ValueChange<DateTime, CalendarNavigationReason>>[];
        final calendar = mount(
          defaultMonth: m('2026-10'),
          onMonthChange: months.add,
        );
        calendar.parts.next.resolve(null).press();
        expect(calendar.heading, 'November 2026');
        expect(
          (months.last.value, months.last.reason),
          (m('2026-11'), CalendarNavigationReason.nextPress),
        );
        expect(calendar.stops, ['2026-11-01']);
        calendar.parts.previous.resolve(null).press();
        expect(calendar.heading, 'October 2026');
        expect(calendar.stops, ['2026-10-16']);
      },
    );

    test('a press or Enter selects one date', () {
      final changes = <ValueChange<List<DateTime>, CalendarReason>>[];
      final calendar = mount(onValueChange: changes.add);
      calendar.day('2026-10-20').press();
      expect(changes.last.value, [d('2026-10-20')]);
      expect(changes.last.reason, CalendarReason.itemPress);
      expect(calendar.day('2026-10-20').selected, isTrue);
      expect(calendar.focused, '2026-10-20');
      calendar.day('2026-10-20').navigate(CalendarKey.right);
      calendar.day(calendar.focused).press();
      expect(calendar.value, ['2026-10-21']);
    });

    test(
      "while a range is picked, the days that can't end it read as disabled",
      () {
        final calendar = mount(
          mode: CalendarMode.range,
          minDays: 3,
          maxDays: 5,
          unavailable: (date) => date == d('2026-10-21'),
        );
        calendar.day('2026-10-16').press();
        bool disabled(String date) => !calendar.day(date).pickable;
        expect(['2026-10-16', '2026-10-18', '2026-10-20'].any(disabled), false);
        expect(
          ['2026-10-15', '2026-10-17', '2026-10-22'].every(disabled),
          true,
        );
        // Its own start can't end it either, but stays pressable.
        expect(calendar.day('2026-10-16').press(), isFalse);
        expect(calendar.c.anchor, d('2026-10-16'));
        calendar.day('2026-10-18').press();
        expect(disabled('2026-10-17'), isFalse);
      },
    );

    test(
      'a range ends before its start, which then becomes its end, and previews that way',
      () {
        final calendar = mount(mode: CalendarMode.range);
        calendar.day('2026-10-20').press();
        calendar.day('2026-10-17').hover();
        expect(calendar.day('2026-10-17').rangeStart, isTrue);
        expect(calendar.day('2026-10-18').rangeMiddle, isTrue);
        expect(calendar.day('2026-10-20').rangeEnd, isTrue);
        calendar.day('2026-10-17').press();
        expect(calendar.value, ['2026-10-17', '2026-10-20']);
      },
    );

    test(
      "the root state and its events follow the tab stop and a range's start",
      () {
        final focus = <ValueChange<DateTime, CalendarNavigationReason>>[];
        final anchors = <ValueChange<DateTime?, CalendarAnchorReason>>[];
        final calendar = mount(
          mode: CalendarMode.range,
          onFocusedChange: focus.add,
          onAnchorChange: anchors.add,
        );
        calendar.c.setMonth(m('2026-12'));
        calendar.c.setMonth(m('2026-10'));
        expect(focus, isEmpty);
        calendar.day('2026-10-16').didFocus();
        expect(focus, isEmpty);
        calendar.day('2026-10-15').didFocus();
        expect(
          (focus.last.value, focus.last.reason),
          (d('2026-10-15'), CalendarNavigationReason.focusIn),
        );
        calendar.day('2026-10-15').navigate(CalendarKey.right);
        expect(
          (focus.last.value, focus.last.reason),
          (d('2026-10-16'), CalendarNavigationReason.listNavigation),
        );
        calendar.api.focus(d('2026-10-20'));
        expect(
          (focus.last.value, focus.last.reason),
          (d('2026-10-20'), CalendarNavigationReason.imperative),
        );
        calendar.day('2026-10-20').press();
        expect(
          (anchors.last.value, anchors.last.reason),
          (d('2026-10-20'), CalendarAnchorReason.itemPress),
        );
        final root = calendar.parts.root.resolve(null);
        expect((root.focused, root.anchor), (d('2026-10-20'), d('2026-10-20')));
        calendar.day('2026-10-20').cancel();
        expect(
          (anchors.last.value, anchors.last.reason),
          (null, CalendarAnchorReason.escapeKey),
        );
        expect(focus, hasLength(3));
      },
    );

    test(
      "pressing another month's day before min keeps the month and focus where they were",
      () {
        final calendar = mount(min: d('2026-10-01'));
        calendar.day('2026-10-16').didFocus();
        expect(calendar.outside('2026-09-28').press(), isFalse);
        expect(calendar.c.month, m('2026-10'));
        expect(calendar.focused, '2026-10-16');
      },
    );

    test("pressing another month's day after max keeps the month", () {
      final calendar = mount(defaultMonth: m('2026-11'), max: d('2026-11-30'));
      calendar.outside('2026-12-02').press();
      expect(calendar.c.month, m('2026-11'));
    });

    test(
      "pressing another month's day before a min in the middle of that month keeps the month",
      () {
        final calendar = mount(min: d('2026-09-29'));
        calendar.outside('2026-09-28').press();
        expect(calendar.c.month, m('2026-10'));
      },
    );

    test(
      "pressing another month's unavailable day within min and max still shows its month, picking nothing",
      () {
        final changes = <ValueChange<List<DateTime>, CalendarReason>>[];
        final calendar = mount(
          unavailable: dateMatchers([DateMatcher.date(d('2026-09-28'))]),
          onValueChange: changes.add,
        );
        calendar.outside('2026-09-28').press();
        expect(calendar.c.month, m('2026-09'));
        expect(changes, isEmpty);
      },
    );

    test('a press whose focus change is canceled asks once, as a press', () {
      final asked = <ValueChange<DateTime, CalendarNavigationReason>>[];
      final calendar = mount(
        onFocusedChange: (change) {
          asked.add(change);
          change.cancel();
        },
      );
      calendar.day('2026-10-16').didFocus();
      calendar.day('2026-10-20').press();
      expect(calendar.focused, '2026-10-16');
      expect(asked, hasLength(1));
      expect(
        (asked.single.value, asked.single.reason),
        (d('2026-10-20'), CalendarNavigationReason.itemPress),
      );
    });

    test('an unavailable day still takes focus from a press', () {
      final calendar = mount(unavailable: (date) => date == d('2026-10-05'));
      expect(calendar.day('2026-10-05').tabStop, isFalse);
      calendar.day('2026-10-05').press();
      expect(calendar.focused, '2026-10-05');
    });

    test("deselectable clears the selected date when it's pressed again", () {
      final changes = <ValueChange<List<DateTime>, CalendarReason>>[];
      final calendar = mount(
        defaultValue: [d('2026-10-16')],
        deselectable: true,
        onValueChange: changes.add,
      );
      calendar.day('2026-10-16').press();
      expect(calendar.value, isEmpty);
      expect(changes.last.value, <DateTime>[]);
      expect(changes.last.reason, CalendarReason.itemPress);
      calendar.day('2026-10-16').press();
      expect(calendar.value, ['2026-10-16']);
    });

    test("unavailable dates are focusable but can't be picked", () {
      final changes = <ValueChange<List<DateTime>, CalendarReason>>[];
      final calendar = mount(
        defaultValue: [d('2026-10-16')],
        unavailable: dateMatchers([
          DateMatcher.weekdays([0, 6]),
        ]),
        onValueChange: changes.add,
      );
      final saturday = calendar.day('2026-10-17');
      expect((saturday.pickable, saturday.unavailable), (false, true));
      calendar.day('2026-10-16').navigate(CalendarKey.right);
      expect(calendar.focused, '2026-10-17');
      calendar.day('2026-10-17').press();
      expect(changes, isEmpty);
    });

    test(
      'two months show side by side, with outside days only at the edges',
      () {
        final calendar = mount(months: 2, defaultMonth: m('2026-10'));
        expect(calendar.heading, 'October – November 2026');
        final visible = calendar.visible;
        expect(visible, hasLength(2));
        final all = visible.expand((days) => days).toList();
        expect(all.where((date) => date == d('2026-10-31')), hasLength(1));
        expect(all.where((date) => date == d('2026-11-01')), hasLength(1));
        calendar.api.focus(d('2026-10-31'));
        calendar.day('2026-10-31').navigate(CalendarKey.right);
        expect(calendar.focused, '2026-11-01');
        expect(calendar.heading, 'October – November 2026');
        calendar.day('2026-11-01').navigate(CalendarKey.pageDown);
        expect(calendar.heading, 'November – December 2026');
        expect(calendar.focused, '2026-12-01');
      },
    );

    test(
      'a range previews to the focused day once the pointer leaves the days',
      () {
        final calendar = mount(mode: CalendarMode.range);
        expect(calendar.day('2026-10-16').press(), isTrue);
        calendar.day('2026-10-19').hover();
        expect(calendar.day('2026-10-19').preview, isTrue);
        calendar.parts.grid.resolve(0).leave();
        final previewed = [
          for (final date in calendar.visible.single)
            if (calendar.day(isoDay(date), offset: 0).preview) isoDay(date),
        ];
        expect(previewed, ['2026-10-16']);
      },
    );

    test('pressing a day of the next month selects it and turns to it', () {
      final calendar = mount(defaultMonth: m('2026-09'));
      calendar.outside('2026-10-01').press();
      expect(calendar.value, ['2026-10-01']);
      expect(calendar.heading, 'October 2026');
      expect(calendar.focused, '2026-10-01');
    });

    test(
      'a controlled month changes only when the app passes it, and focus follows',
      () {
        final months = <DateTime>[];
        void onMonthChange(ValueChange<DateTime, CalendarNavigationReason> e) =>
            months.add(e.value);
        final calendar = mount(
          month: m('2026-10'),
          defaultValue: [d('2026-10-31')],
          onMonthChange: onMonthChange,
        );
        calendar.day('2026-10-31').navigate(CalendarKey.right);
        expect(months, [m('2026-11')]);
        expect(calendar.c.month, m('2026-10'));
        calendar.day(calendar.focused).navigate(CalendarKey.right);
        calendar.updateOptions(
          SdkCalendarOptions.declarative(
            month: m('2026-11'),
            defaultValue: [d('2026-10-31')],
            onMonthChange: onMonthChange,
            today: d('2026-10-16'),
          ),
        );
        expect(calendar.focused, '2026-11-01');
      },
    );

    test('a controller selects, turns months and focuses dates', () {
      final calendar = mount(defaultMonth: m('2026-10'));
      calendar.api.page(1);
      expect(calendar.heading, 'November 2026');
      calendar.api.focus(d('2027-01-05'));
      expect(
        [calendar.heading, calendar.focused],
        ['January 2027', '2027-01-05'],
      );
      expect(calendar.api.setValue([d('2027-01-07')]), isTrue);
      expect(calendar.value, ['2027-01-07']);
    });

    test("a controller can't select a date people can't pick", () {
      final calendar = mount(
        min: d('2026-10-05'),
        unavailable: (date) => date == d('2026-10-24'),
      );
      expect(calendar.api.setValue([d('2026-10-01')]), isFalse);
      expect(calendar.api.setValue([d('2026-10-24')]), isFalse);
      expect(calendar.value, isEmpty);
      expect(calendar.api.setValue([d('2026-10-23')]), isTrue);
    });

    test(
      "a controller can't select text that isn't a date, and the value stays",
      () async {
        // Dart's typed API takes dates, so text arrives through an agent's setValue.
        final changes = <List<DateTime>>[];
        final calendar = mount(
          defaultValue: [d('2026-10-20')],
          onValueChange: (change) => changes.add(change.value),
        );
        Future<bool> agentSet(_Calendar instance, Object? value) async =>
            await instance.c.agentActions(instance.c.setValue)['setValue']!([
              value,
            ]);
        for (final text in ['25/12/2026', '2026-02-30', 'tomorrow']) {
          expect(await agentSet(calendar, text), isFalse);
        }
        expect(
          [calendar.value, changes],
          [
            ['2026-10-20'],
            <List<DateTime>>[],
          ],
        );
        expect(await agentSet(calendar, null), isTrue);

        final range = mount(
          mode: CalendarMode.range,
          defaultValue: [d('2026-10-20'), d('2026-10-22')],
        );
        expect(await agentSet(range, ['2026-10-21']), isFalse);
        expect(range.value, ['2026-10-20', '2026-10-22']);

        final multiple = mount(
          mode: CalendarMode.multiple,
          defaultValue: [d('2026-10-20')],
        );
        expect(await agentSet(multiple, ['2026-10-21', 'soon']), isFalse);
        expect(multiple.value, ['2026-10-20']);
        expect(await agentSet(multiple, <String>[]), isTrue);
      },
    );

    test("a controller can't select on a disabled or read-only calendar", () {
      for (final calendar in [mount(disabled: true), mount(readOnly: true)]) {
        expect(calendar.api.setValue([d('2026-10-20')]), isFalse);
        expect(calendar.value, isEmpty);
      }
    });

    test(
      'disabled leaves no tab stop and picks nothing; read only focuses but picks nothing',
      () {
        final disabled = mount(disabled: true);
        expect(disabled.stops, isEmpty);
        disabled.day('2026-10-20').press();
        expect(disabled.value, isEmpty);
        final readOnly = mount(readOnly: true);
        expect(readOnly.stops, ['2026-10-16']);
        readOnly.day('2026-10-20').press();
        expect(readOnly.value, isEmpty);
        // Upstream reads the stop before the press renders; the press focused its day.
        expect(readOnly.stops, ['2026-10-20']);
      },
    );

    test(
      'a value of the wrong shape for its mode reads as nothing selected',
      () {
        expect(
          mount(
            mode: CalendarMode.range,
            defaultValue: [d('2026-10-16')],
          ).value,
          isEmpty,
        );
        expect(
          mount(
            mode: CalendarMode.multiple,
            defaultValue: [d('2026-10-16')],
          ).value,
          ['2026-10-16'],
        );
      },
    );

    test(
      'the month and year selects offer the months and years, with those past min and max disabled',
      () {
        final calendar = mount(
          defaultMonth: m('2026-10'),
          min: d('2024-03-10'),
          max: d('2026-11-02'),
        );
        final month = calendar.parts.monthSelect.resolve(null);
        expect(month.value, 10);
        expect(month.options.map((option) => option.label).take(2), [
          'January',
          'February',
        ]);
        expect(
          month.options
              .where((option) => option.disabled)
              .map((option) => option.value),
          ['12'],
        );
        final year = calendar.parts.yearSelect.resolve(null);
        expect(year.value, 2026);
        expect(year.options.map((option) => option.value), [
          '2024',
          '2025',
          '2026',
        ]);
        // Without min and max, the years run 10 either side of the year shown.
        final years = mount(
          defaultMonth: m('1990-06'),
        ).parts.yearSelect.resolve(null).options;
        expect([years.first.value, years.last.value], ['1980', '2000']);
      },
    );

    test('the year select labels a year below 100 as that year', () {
      final calendar = mount(defaultMonth: m('0050-06'), locale: 'en-US');
      final year = calendar.parts.yearSelect.resolve(null);
      expect(
        year.options.firstWhere((option) => option.value == '50').label,
        '50',
      );
    });

    test(
      'picking a month or a year turns the calendar there, kept between min and max',
      () {
        final months = <ValueChange<DateTime, CalendarNavigationReason>>[];
        final calendar = mount(
          defaultMonth: m('2026-10'),
          max: d('2027-03-31'),
          onMonthChange: months.add,
        );
        calendar.parts.monthSelect.resolve(null).choose(2);
        expect(calendar.heading, 'February 2026');
        expect(
          (months.last.value, months.last.reason),
          (m('2026-02'), CalendarNavigationReason.monthSelect),
        );
        calendar.parts.yearSelect.resolve(null).choose(2027);
        expect(calendar.heading, 'February 2027');
        calendar.parts.monthSelect.resolve(null).choose(8);
        // August 2027 is past max, so it stops at March.
        expect(calendar.heading, 'March 2027');
      },
    );
  });

  test("months that aren't a finite number show one month", () {
    // A Dart int is always finite; a count below one is what can go wrong.
    for (final months in [0, -2]) {
      expect(CalendarController(months: months).months, 1);
      expect(mount(months: months).c.months, 1);
    }
  });
}
