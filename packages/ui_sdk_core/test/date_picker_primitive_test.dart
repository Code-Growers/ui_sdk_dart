import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a date picker types, opens, picks a day and resets', () {
    final focused = <DateTime>[];
    final instance = datePickerPrimitive.create(
      SdkDatePickerOptions.declarative(
        id: 'due',
        name: 'due',
        defaultValue: [DateTime(2026, 3, 4)],
        presets: [
          DatePickerPreset('Christmas', [DateTime(2026, 12, 25)]),
        ],
      ),
    );
    addTearDown(instance.dispose);
    instance.api.bindFocusHandler(focused.add);
    final parts = instance.parts;
    expect(instance.context.state, ['2026-03-04']);
    expect(parts.hiddenInput.resolve(false).value, '2026-03-04');
    expect(parts.input.resolve(false).id, 'due-value-0');

    parts.trigger.resolve(null).press();
    expect(parts.root.resolve(null).open, isTrue);
    final grid = parts.grid.resolve(0);
    expect(isoDay(grid.month), "2026-03-01");
    final day = parts.day.resolve(CalendarDayProps(DateTime(2026, 3, 9)));
    expect(day.press(), isTrue);
    expect(instance.context.state, ['2026-03-09']);
    expect(parts.root.resolve(null).open, isFalse, reason: 'closeOnSelect');

    expect(parts.preset.resolve(0).press(), isTrue);
    expect(instance.context.state, ['2026-12-25']);

    instance.api.reset();
    expect(instance.context.state, ['2026-03-04']);
    final agent = datePickerPrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(
      agent['setValue']!([
        ['2026-01-02'],
      ]),
      isTrue,
    );
    expect(instance.context.state, ['2026-01-02']);
    expect(agent['clear']!([]), isTrue);
    expect(instance.context.state, isEmpty);
  });
}
