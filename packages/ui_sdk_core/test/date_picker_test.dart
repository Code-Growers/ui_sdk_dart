import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'owner-driven date picker sessions keep only their own request reason',
    () {
      final picker = DatePickerController(
        today: DateTime.utc(2026, 1, 1),
        controlledOpen: false,
      );
      picker.setOpen(true, reason: DatePopupReason.triggerPress);
      picker.syncOpen(true);
      expect(picker.lastOpenReason, DatePopupReason.triggerPress);
      picker.setOpen(false, reason: DatePopupReason.outsidePress);
      picker.syncOpen(false);
      expect(picker.lastOpenReason, DatePopupReason.outsidePress);
      picker.syncOpen(true);
      expect(picker.lastOpenReason, DatePopupReason.imperative);
    },
  );
  test(
    'a typed range start can finish in the calendar and a picked start in the editor',
    () {
      final start = DateTime.utc(2026, 10, 20),
          end = DateTime.utc(2026, 10, 23);
      final events = <List<DateTime>>[];
      final picker = DatePickerController(
        range: true,
        today: start,
        minDays: 2,
        onChange: (event) => events.add(event.value),
      );
      picker.edit(0, 'Oct 20');
      picker.commit(0);
      expect(picker.calendar.anchor, start);
      expect(picker.text(0), '10/20/2026');
      expect(picker.invalid(0), false);
      expect(events, isEmpty);
      picker.calendar.press(end);
      expect(picker.value, [start, end]);
      expect(events, [
        [start, end],
      ]);
      picker.clear();
      picker.calendar.press(start);
      expect(picker.text(0), '10/20/2026');
      expect(picker.text(1), '');
      picker.edit(1, 'Oct 23');
      picker.commit(1);
      expect(picker.value, [start, end]);
      expect(picker.calendar.anchor, isNull);
      picker.edit(1, '');
      picker.commit(1);
      expect(picker.value, isEmpty);
      expect(picker.calendar.anchor, start);
      expect(picker.text(0), '10/20/2026');
      expect(picker.invalid(1), false);
    },
  );

  test('a controlled date reveals the accepted value on owner writeback', () {
    final old = DateTime.utc(2026, 11, 14),
        requested = DateTime.utc(2026, 12, 25);
    for (final held in [old, requested, DateTime.utc(2027, 3, 1)]) {
      late final DatePickerController picker;
      picker = DatePickerController(
        initial: [old],
        controlled: true,
        onChange: (_) => picker.setValue([old]),
      );
      expect(picker.setValue([requested]), true);
      expect(picker.calendar.focused, old);
      picker.syncValue([held]);
      expect(picker.value, [held]);
      expect(picker.calendar.focused, held);
      expect(picker.calendar.month, DateTime.utc(held.year, held.month));
      expect(picker.text(0), picker.textFormat.format(held));
    }
  });

  test('a value callback may echo, replace or put back the requested date', () {
    final old = DateTime.utc(2026, 11, 14),
        requested = DateTime.utc(2026, 12, 25);
    for (final held in [old, requested, DateTime.utc(2027, 1, 5)]) {
      late final DatePickerController picker;
      final notified = <DateTime>[];
      picker = DatePickerController(
        initial: [old],
        onChange: (event) {
          notified.add(event.value.single);
          if (event.value.single == requested) picker.setValue([held]);
        },
      );
      picker.setValue([requested]);
      expect(picker.value, [held]);
      expect(picker.calendar.focused, held);
      expect(picker.calendar.month, DateTime.utc(held.year, held.month));
      expect(notified, [requested, if (held != old && held != requested) held]);
    }
  });

  test('synchronous owner writes wait for the value callback veto', () {
    final old = DateTime.utc(2026, 11, 14),
        replacement = DateTime.utc(2027, 1, 5);
    var veto = true;
    late final DatePickerController picker;
    picker = DatePickerController(
      initial: [old],
      controlled: true,
      onChange: (event) {
        picker.syncValue([replacement]);
        if (veto) event.cancel();
      },
    );
    final request = [DateTime.utc(2026, 12, 25)];
    expect(picker.setValue(request), false);
    expect(picker.value, [old]);
    expect(picker.calendar.focused, old);
    veto = false;
    expect(picker.setValue(request), true);
    expect(picker.value, [replacement]);
    expect(picker.calendar.focused, replacement);
  });

  test(
    'reopening returns to the selection, today or the first available default-month day',
    () {
      final today = DateTime.utc(2026, 1, 10),
          selected = DateTime.utc(2025, 10, 5);
      for (final (picker, expected) in [
        (DatePickerController(today: today), today),
        (DatePickerController(today: today, initial: [selected]), selected),
        (
          DatePickerController(
            today: today,
            initialMonth: DateTime.utc(2025, 10),
            unavailable: (day) => day.day <= 2,
          ),
          DateTime.utc(2025, 10, 3),
        ),
      ]) {
        picker.setOpen(true);
        expect(picker.calendar.focused, expected);
        picker.calendar.move(CalendarKey.pageUp);
        picker.calendar.move(CalendarKey.left);
        expect(picker.calendar.focused, isNot(expected));
        picker.setOpen(false, reason: DatePopupReason.escapeKey);
        picker.setOpen(true);
        expect(picker.calendar.focused, expected);
        expect(
          picker.calendar.month,
          DateTime.utc(expected.year, expected.month),
        );
      }
    },
  );

  test('owner updates made by an open callback respect a later veto', () {
    bool veto = true;
    late final DatePickerController picker;
    picker = DatePickerController(
      controlledOpen: false,
      onOpenChange: (e) {
        picker.syncOpen(e.value);
        if (veto) e.cancel();
      },
    );
    late final SdkMenuController menu;
    menu = SdkMenuController(
      [],
      controlledOpen: false,
      onOpenChange: (e) {
        menu.syncOpen(e.value);
        if (veto) e.cancel();
      },
    );
    late final SelectController select;
    select = SelectController(
      [const SelectOption('a', 'A')],
      controlledOpen: false,
      onOpenChange: (e) {
        select.syncOpen(e.value);
        if (veto) e.cancel();
      },
    );
    for (final allow in [false, true]) {
      veto = !allow;
      picker.setOpen(true);
      menu.setOpen(true);
      select.open();
      expect([picker.isOpen, menu.open, select.isOpen], [allow, allow, allow]);
    }
  });

  test(
    'typed range commits only after both endpoints and obeys blocked days',
    () {
      final c = DatePickerController(
        range: true,
        unavailable: (d) => d.day == 13,
      );
      c.edit(0, '2025-03-12');
      c.commit(0);
      expect(c.value, isEmpty);
      c.edit(1, '2025-03-14');
      expect(c.commit(1), isFalse);
      expect(c.invalid(1), isTrue);
      c.edit(1, '2025-03-12');
      expect(c.commit(1), isTrue);
      expect(c.value.length, 2);
    },
  );
  test(
    'calendar selection synchronizes fields and closes after the second date',
    () {
      final reasons = <DatePickerReason>[];
      final c = DatePickerController(
        range: true,
        onChange: (e) => reasons.add(e.reason),
      )..setOpen(true);
      c.calendar.press(DateTime.utc(2024, 2, 29));
      expect(c.isOpen, isTrue);
      c.calendar.press(DateTime.utc(2024, 3, 2));
      expect(c.isOpen, isFalse);
      expect(c.text(0), '02/29/2024');
      expect(c.text(1), '03/02/2024');
      expect(reasons, [DatePickerReason.itemPress]);
    },
  );
  test('invalid dates stay drafts and callbacks can cancel changes', () {
    final c = DatePickerController(
      initial: [DateTime.utc(2024, 1, 1)],
      onChange: (e) => e.cancel(),
    );
    c.edit(0, '2024-02-31');
    expect(c.commit(0), isFalse);
    expect(c.invalid(0), isTrue);
    c.edit(0, '2024-02-29');
    expect(c.commit(0), isFalse);
    expect(c.text(0), '01/01/2024');
  });
}
