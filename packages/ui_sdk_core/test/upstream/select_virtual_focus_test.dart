import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream select-virtual-focus.test.ts cases through
/// the typed primitive's trigger, which keeps focus and reports the
/// highlighted option as its active descendant.
void main() {
  const items = [
    SelectOption('a', 'Alpha'),
    SelectOption('b', 'Beta', disabled: true),
    SelectOption('c', 'Gamma'),
    SelectOption('d', 'Delta'),
  ];

  PrimitiveInstance<SdkSelectOptions, List<String>, SelectApi, SelectParts>
  open({List<String> defaultValue = const []}) {
    final instance = selectPrimitive.create(
      SdkSelectOptions.declarative(
        id: 's',
        items: items,
        defaultValue: defaultValue,
      ),
    );
    addTearDown(instance.dispose);
    return instance;
  }

  test('arrow keys move the highlight while focus stays on the trigger', () {
    final instance = open(defaultValue: const ['a']);
    SelectTriggerState trigger() => instance.parts.trigger.resolve(null);
    expect(trigger().key('ArrowDown'), isTrue);
    expect(trigger().open, isTrue);
    expect(trigger().activeId, 's-option-a');
    // Beta is disabled, so the highlight skips it.
    expect(trigger().key('ArrowDown'), isTrue);
    expect(trigger().activeId, 's-option-c');
    expect(trigger().key('End'), isTrue);
    expect(trigger().activeId, 's-option-d');
    expect(trigger().key('Home'), isTrue);
    expect(trigger().activeId, 's-option-a');
    expect(trigger().key('g'), isTrue);
    expect(trigger().activeId, 's-option-c');
    expect(instance.context.state, ['a'], reason: 'Highlight does not choose.');
  });

  test(
    'Enter chooses the highlighted item and closes, with focus still on the trigger',
    () {
      final instance = open();
      SelectTriggerState trigger() => instance.parts.trigger.resolve(null);
      trigger().key('ArrowDown');
      trigger().key('ArrowDown');
      expect(trigger().key('Enter'), isTrue);
      expect(trigger().open, isFalse);
      expect(instance.context.state, ['c']);
      expect(trigger().activeId, isNull);
    },
  );

  test('Escape closes without choosing', () {
    final instance = open(defaultValue: const ['a']);
    SelectTriggerState trigger() => instance.parts.trigger.resolve(null);
    trigger().key('ArrowDown');
    trigger().key('ArrowDown');
    expect(trigger().key('Escape'), isTrue);
    expect(trigger().open, isFalse);
    expect(instance.context.state, ['a']);
  });

  test('Tab closes the list and focus moves on from the trigger', () {
    final reasons = <PopupReason>[];
    final instance = selectPrimitive.create(
      SdkSelectOptions.declarative(
        id: 's',
        items: items,
        onOpenChange: (change) => reasons.add(change.reason),
      ),
    );
    addTearDown(instance.dispose);
    SelectTriggerState trigger() => instance.parts.trigger.resolve(null);
    trigger().key('ArrowDown');
    expect(trigger().open, isTrue);
    expect(
      trigger().key('Tab'),
      isFalse,
      reason: 'The renderer leaves Tab to move focus on.',
    );
    expect(trigger().open, isFalse);
    expect(reasons.last, PopupReason.focusOut);
  });
}
