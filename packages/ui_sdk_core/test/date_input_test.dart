import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'time editor preserves owner-controlled values across requests and syncs',
    () {
      final requests = <String?>[];
      final c = TimeInputController(
        initial: '16:35',
        hourCycle: HourCycle.h12,
        controlled: true,
        onChange: (e) => requests.add(e.value),
      );
      expect(c.text(DatePart.hour), '04');
      c.edit(DatePart.minute, '45');
      expect(requests, ['16:45']);
      expect(c.value, '16:35');
      c.syncValue('16:45');
      expect(c.text(DatePart.minute), '45');
      c.reset();
      expect(requests, ['16:45', '16:35']);
      expect(() => c.syncValue('25:00'), throwsArgumentError);
    },
  );
  test(
    'locale controls date order, separators, clock cycle and display digits',
    () {
      final c = DateInputController(locale: 'cs-CZ', initial: '2024-02-29');
      expect(c.parts, [DatePart.day, DatePart.month, DatePart.year]);
      expect(c.separatorAfter(0), contains('.'));
      final us = DateInputController(
        locale: 'en-US',
        timeOnly: true,
        initial: '20:45',
      );
      expect(us.hourCycle, HourCycle.h12);
      expect(us.text(DatePart.hour), '08');
      expect(us.text(DatePart.dayPeriod), 'PM');
      final ar = DateInputController(locale: 'ar-EG', initial: '2024-02-29');
      expect(ar.text(DatePart.day), '٢٩');
      ar.edit(DatePart.day, '٢٨');
      expect(ar.value, '2024-02-28');
    },
  );
  test(
    'a 12-hour editor preserves ISO time at midnight and noon and accepts period labels',
    () {
      final c = DateInputController(
        timeOnly: true,
        hourCycle: HourCycle.h12,
        initial: '00:15',
        amLabel: 'dop.',
        pmLabel: 'odp.',
      );
      expect(c.text(DatePart.hour), '12');
      expect(c.text(DatePart.dayPeriod), 'dop.');
      c.edit(DatePart.dayPeriod, 'o');
      expect(c.value, '12:15');
      c.edit(DatePart.hour, '01');
      expect(c.value, '13:15');
      c.step(DatePart.dayPeriod, 1);
      expect(c.value, '01:15');
      c.setValue('23:59');
      expect(c.text(DatePart.hour), '11');
      expect(c.number(DatePart.dayPeriod), 1);
      c.reset();
      expect(c.value, '00:15');
    },
  );
  test(
    'month edits clamp leap days and empty segments clear the ISO value',
    () {
      final c = DateInputController(initial: '2024-02-29');
      c.edit(DatePart.year, '2025');
      expect(c.value, '2025-02-28');
      c.edit(DatePart.month, '');
      expect(c.value, isNull);
      expect(c.setValue('2025-02-29'), isFalse);
      c.reset();
      expect(c.value, '2024-02-29');
    },
  );
  test(
    'time and date-time support independent stepping and date-only bounds',
    () {
      final c = DateInputController(
        initial: '2024-02-29T12:59',
        precision: DatePrecision.minute,
        max: '2024-02-29',
      );
      c.step(DatePart.minute, 1);
      expect(c.value, '2024-02-29T12:00');
      expect(c.invalid, isFalse);
      final t = DateInputController(
        timeOnly: true,
        precision: DatePrecision.second,
        initial: '23:59:59',
      );
      t.step(DatePart.hour, 1);
      expect(t.value, '00:59:59');
    },
  );
  test('edits can be vetoed without changing the segment buffer', () {
    final c = DateInputController(
      initial: '2024-02-29',
      onChange: (change) => change.cancel(),
    );
    expect(c.edit(DatePart.day, '28'), isFalse);
    expect(c.text(DatePart.day), '29');
  });
}
