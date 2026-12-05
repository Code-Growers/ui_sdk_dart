import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream select.test.ts cases.
void main() {
  const fruits = [
    SelectOption('apple', 'Apple'),
    SelectOption('banana', 'Banana'),
  ];

  group('select headless', () {
    test('clearing a read-only or disabled select keeps its value', () {
      final readOnly = SelectController(
        fruits,
        initial: 'apple',
        readOnly: true,
      );
      expect(readOnly.clear(), isFalse);
      expect(readOnly.selected, 'apple');
      final disabled = SelectController(
        fruits,
        initial: 'apple',
        disabled: true,
      );
      expect(disabled.clear(), isFalse);
      expect(disabled.selected, 'apple');
    });

    test('a canceled clear keeps the value', () {
      final reasons = <SelectReason>[];
      final c = SelectController(
        fruits,
        initial: 'banana',
        onChange: (change) {
          reasons.add(change.reason);
          change.cancel();
        },
      );
      expect(c.clear(), isFalse);
      expect(c.selected, 'banana');
      expect(reasons, [SelectReason.clear]);
    });
  });

  test('a controller hands its event to onValueChange', () {
    final changes = <Object?>[];
    final instance = selectPrimitive.create(
      SdkSelectOptions.declarative(
        id: 's',
        items: const [SelectOption('apple', 'Apple')],
        onValueChange: (change) => changes.add(change.event),
      ),
    );
    addTearDown(instance.dispose);
    final event = Object();
    instance.api.setValue(['apple'], event: event);
    expect(changes, [same(event)]);
  });
}
