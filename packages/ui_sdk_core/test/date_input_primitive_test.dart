import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a date input edits, steps and moves between segments', () {
    final focused = <DatePart>[];
    final changes = <String?>[];
    final instance = dateInputPrimitive.create(
      SdkDateInputOptions.declarative(
        id: 'due',
        name: 'due',
        defaultValue: '2026-03-04',
        onValueChange: (change) => changes.add(change.value),
      ),
    );
    addTearDown(instance.dispose);
    instance.api.bindFocusHandler(focused.add);
    final parts = instance.parts;
    expect(parts.root.resolve(null).segments, [
      DatePart.month,
      DatePart.day,
      DatePart.year,
    ]);
    final day = parts.segment.resolve(DatePart.day);
    expect(day.id, 'due-day');
    expect(day.text, '04');
    expect(day.edit('12'), isTrue);
    expect(focused, [DatePart.year]);
    expect(instance.context.state, '2026-03-12');
    expect(parts.segment.resolve(DatePart.month).key('ArrowUp'), isTrue);
    expect(instance.context.state, '2026-04-12');
    expect(parts.segment.resolve(DatePart.month).key('ArrowRight'), isTrue);
    expect(focused.last, DatePart.day);
    expect(parts.hiddenInput.resolve(null).value, '2026-04-12');
    expect(changes, ['2026-03-12', '2026-04-12']);
    instance.api.reset();
    expect(instance.context.state, '2026-03-04');
  });

  test('a time input edits hours and minutes; agents set and clear', () {
    final instance = timeInputPrimitive.create(
      const SdkTimeInputOptions.declarative(id: 'at', hourCycle: HourCycle.h24),
    );
    addTearDown(instance.dispose);
    expect(instance.parts.root.resolve(null).segments, [
      DatePart.hour,
      DatePart.minute,
    ]);
    final agent = timeInputPrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(agent['setValue']!(['09:30']), isTrue);
    expect(instance.parts.segment.resolve(DatePart.hour).text, '09');
    expect(agent['clear']!([]), isTrue);
    expect(instance.context.state, isNull);
  });
}
