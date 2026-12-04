import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);

void main() {
  test('slots describe the grid and days, and keys restore focus', () {
    final controller = CalendarController(
      today: day(2026, 3, 10),
      initial: [day(2026, 3, 12)],
      min: day(2026, 2, 1),
      max: day(2026, 4, 30),
      weekStartsOn: 1,
      unavailable: (d) => d == day(2026, 3, 13),
    );
    final instance = calendarPrimitive.create(
      SdkCalendarOptions(controller: controller),
    );
    addTearDown(instance.dispose);
    final api = instance.api, parts = instance.parts;
    final focused = <DateTime>[];
    api.bindFocusHandler(focused.add);

    expect(parts.heading.resolve(null).text, 'March 2026');
    expect(parts.previous.resolve(null).disabled, isFalse);
    final grid = parts.grid.resolve(0);
    expect(grid.label, 'March 2026');
    expect(grid.weeks.first.first, day(2026, 2, 23));
    expect(grid.weeks.every((week) => week.length == 7), isTrue);
    expect(parts.weekday.resolve(0), (
      weekday: 1,
      label: 'Mon',
      name: 'Monday',
    ));
    expect(parts.weekdays.resolve(null).positions, hasLength(7));
    expect(parts.monthSelect.resolve(null).value, 3);
    expect(parts.yearSelect.resolve(null).value, 2026);

    final selected = parts.day.resolve(CalendarDayProps(day(2026, 3, 12)));
    expect(selected.selected, isTrue);
    expect(selected.tabStop, isTrue);
    expect(selected.label, contains('12'));
    expect(parts.day.resolve(CalendarDayProps(day(2026, 3, 10))).today, isTrue);
    expect(
      parts.day.resolve(CalendarDayProps(day(2026, 3, 13))).pickable,
      isFalse,
    );
    final outside = parts.day.resolve(CalendarDayProps(day(2026, 2, 23)));
    expect((outside.outside, outside.tabStop), (true, false));

    selected.navigate(CalendarKey.right);
    expect(controller.focused, day(2026, 3, 13));
    expect(focused, [day(2026, 3, 13)]);
    parts.day
        .resolve(CalendarDayProps(day(2026, 3, 13)))
        .navigate(CalendarKey.pageDown);
    expect(controller.month, day(2026, 4, 1));
    expect(instance.parts.next.resolve(null).disabled, isTrue);
    expect(focused.last, day(2026, 4, 13));

    // Focus that lands on another day follows it.
    parts.day.resolve(CalendarDayProps(day(2026, 4, 2))).didFocus();
    expect(controller.focused, day(2026, 4, 2));
    expect(
      parts.day.resolve(CalendarDayProps(day(2026, 4, 2))).press(),
      isTrue,
    );
    expect(controller.value, [day(2026, 4, 2)]);
    expect(instance.context.state, ['2026-04-02']);

    expect(parts.monthSelect.resolve(null).choose(2), isTrue);
    expect(controller.month, day(2026, 2, 1));
    parts.previous.resolve(null).press();
    expect(controller.month, day(2026, 2, 1));
    api.focus(day(2026, 2, 20));
    expect(focused.last, day(2026, 2, 20));
  });

  test('range days preview, cancel and report their range position', () {
    final instance = calendarPrimitive.create(
      SdkCalendarOptions.declarative(
        mode: CalendarMode.range,
        today: day(2026, 5, 1),
        defaultMonth: day(2026, 5, 1),
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    CalendarDayState at(int d) =>
        parts.day.resolve(CalendarDayProps(day(2026, 5, d)));
    expect(at(4).press(), isTrue);
    expect(at(4).anchor, isTrue);
    at(7).hover();
    expect(
      (at(4).rangeStart, at(5).rangeMiddle, at(7).rangeEnd),
      (true, true, true),
    );
    expect(at(5).preview, isTrue);
    expect(at(7).cancel(), isTrue);
    expect(at(5).selected, isFalse);
    expect(at(4).press(), isTrue);
    expect(at(6).press(), isTrue);
    expect(instance.api.value, [day(2026, 5, 4), day(2026, 5, 6)]);
    expect(at(5).preview, isFalse);
    expect(parts.grid.resolve(0).multiselectable, isTrue);
  });

  test(
    'declarative options own the value and month and rebuild for layout',
    () {
      final changes = <List<DateTime>>[], months = <DateTime>[];
      var options = SdkCalendarOptions.declarative(
        value: [day(2026, 1, 5)],
        today: day(2026, 1, 1),
        onValueChange: (change) => changes.add(change.value),
        onMonthChange: (change) => months.add(change.value),
      );
      final instance = calendarPrimitive.create(options);
      addTearDown(instance.dispose);
      final api = instance.api, parts = instance.parts;
      final first = api.controller;
      expect(instance.context.state, ['2026-01-05']);

      // The owner keeps the selection until it passes a new value.
      expect(
        parts.day.resolve(CalendarDayProps(day(2026, 1, 9))).press(),
        isTrue,
      );
      expect(changes, [
        [day(2026, 1, 9)],
      ]);
      expect(api.value, [day(2026, 1, 5)]);
      options = SdkCalendarOptions.declarative(
        value: [day(2026, 1, 9)],
        today: day(2026, 1, 1),
        disabled: true,
        onValueChange: (change) => changes.add(change.value),
        onMonthChange: (change) => months.add(change.value),
      );
      instance.updateOptions(options);
      expect(identical(api.controller, first), isTrue);
      expect(instance.context.state, ['2026-01-09']);
      expect(parts.root.resolve(null).disabled, isTrue);
      expect(parts.next.resolve(null).disabled, isTrue);

      instance.updateOptions(
        SdkCalendarOptions.declarative(
          value: [day(2026, 1, 9)],
          today: day(2026, 1, 1),
          months: 2,
          onMonthChange: (change) => months.add(change.value),
        ),
      );
      expect(identical(api.controller, first), isFalse);
      expect(api.value, [day(2026, 1, 9)]);
      expect(parts.heading.resolve(null).text, contains('February'));
      expect(parts.grid.resolve(1).month, day(2026, 2, 1));
      parts.next.resolve(null).press();
      expect(months, [day(2026, 2, 1)]);
      expect(api.controller.month, day(2026, 2, 1));
    },
  );

  test('agents read and set the observed selection', () async {
    final registry = ObservationRegistry();
    final controller = CalendarController(
      today: day(2026, 6, 1),
      mode: CalendarMode.multiple,
    );
    final instance = calendarPrimitive.create(
      SdkCalendarOptions(controller: controller),
      observer: registry,
      label: 'Dates',
    );
    addTearDown(instance.dispose);
    final result = await registry.act([
      AgentStep('Dates', 'setValue', [
        ['2026-06-03', '2026-06-01'],
      ]),
    ]);
    expect(result.status, AgentStatus.completed);
    expect(controller.value, [day(2026, 6, 1), day(2026, 6, 3)]);
    expect(instance.context.state, ['2026-06-01', '2026-06-03']);
    expect(
      (await registry.act([AgentStep('Dates', 'next')])).status,
      AgentStatus.completed,
    );
    expect(controller.month, day(2026, 7, 1));
  });
}
