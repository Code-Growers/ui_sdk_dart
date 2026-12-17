import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

const steps = [
  StepperItem('a', 'Address'),
  StepperItem('b', 'Billing'),
  StepperItem('c', 'Confirm'),
];
void main() {
  test(
    'declarative selection follows its owner and forwards focus requests',
    () {
      String? focused;
      SdkStepperOptions options(String? key) => SdkStepperOptions.declarative(
        items: steps,
        controlled: true,
        value: key,
        onFocus: (key) => focused = key,
      );
      final instance = stepperPrimitive.create(options(null));
      addTearDown(instance.dispose);
      instance.api.next();
      expect(instance.api.value, isNull);
      instance.updateOptions(options('b'));
      instance.api.focus();
      expect(focused, 'b');
      expect(instance.parts.panel.resolve('b').current, true);
    },
  );
  test(
    'an explicit source applies to controller calls but not callback writes',
    () {
      final sources = <ChangeSource>[];
      final other = StepperController(
        items: steps,
        onValueChange: (e) => sources.add(e.source),
      );
      final first = StepperController(
        items: steps,
        onValueChange: (e) {
          sources.add(e.source);
          other.next();
        },
      );
      withSource(ChangeSource.keyboard, () => first.next());
      expect(sources, [ChangeSource.keyboard, ChangeSource.programmatic]);
    },
  );
  test('implicit selection, linear jumps, button reasons and removal', () {
    final changes = <StepperReason>[];
    final c = StepperController(
      items: steps,
      onValueChange: (e) => changes.add(e.reason),
    );
    final instance = stepperPrimitive.create(SdkStepperOptions(controller: c));
    addTearDown(instance.dispose);
    expect(c.value, isNull);
    expect(c.current, 'a');
    expect(instance.parts.trigger.resolve('c').press(), false);
    expect(instance.parts.next.resolve(null).press(), true);
    expect(c.tabStop, 'b');
    expect(c.status('a'), StepperStatus.complete);
    expect(instance.parts.trigger.resolve('c').press(), true);
    expect(c.hasNext, false);
    c.updateItems(steps.take(2));
    expect(c.value, 'b');
    expect(instance.parts.previous.resolve(null).press(), true);
    expect(changes, [
      StepperReason.nextPress,
      StepperReason.itemPress,
      StepperReason.itemRemoved,
      StepperReason.previousPress,
    ]);
  });
  test(
    'completed and disabled steps allow jumps and disabled steps keep focus',
    () {
      final c = StepperController(
        items: [
          steps.first,
          const StepperItem('b', 'Billing', completed: true),
          const StepperItem('x', 'Extra', disabled: true),
          steps.last,
        ],
      );
      expect(c.focusTarget('b', 'ArrowRight'), 'x');
      expect(c.focusTarget('a', 'ArrowRight', rtl: true), 'c');
      expect(c.setValue('x'), false);
      expect(c.setValue('c'), true);
      expect(c.previous(), true);
      expect(c.value, 'b');
    },
  );
  test(
    'controlled echo waits for approval and a removed step has a stand-in',
    () {
      late StepperController c;
      c = StepperController(
        items: steps,
        controlled: true,
        linear: false,
        loop: false,
        orientation: StepperOrientation.vertical,
        onValueChange: (e) {
          c.syncValue(e.value);
          if (e.value == 'b') e.cancel();
        },
      );
      expect(c.focusTarget('a', 'ArrowUp'), isNull);
      expect(c.focusTarget('a', 'ArrowDown'), 'b');
      expect(c.next(), false);
      expect(c.value, isNull);
      expect(c.setValue('c'), true);
      c.updateItems(steps.take(2));
      expect(c.current, 'b');
      expect(c.value, 'c');
    },
  );
}
