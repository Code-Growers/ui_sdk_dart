import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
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
