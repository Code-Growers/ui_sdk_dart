import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'the control types, steps and commits, and buttons repeat while held',
    () async {
      final commits = <(double?, NumberInputReason)>[];
      final events = <NumberFormEvent>[];
      final registry = ObservationRegistry();
      final instance = numberInputPrimitive.create(
        SdkNumberInputOptions.declarative(
          defaultValue: 5,
          min: 0,
          max: 10,
          name: 'qty',
          onValueCommit: (value, reason) => commits.add((value, reason)),
        ),
        observer: registry,
        label: 'Quantity',
      );
      addTearDown(instance.dispose);
      final api = instance.api, parts = instance.parts;
      var focused = 0;
      api.bindFocusHandler(() => focused++);
      api.bindFormEventHandler(events.add);

      final control = parts.control.resolve(null);
      expect(control.text, '5');
      expect(control.accepts('5a'), isFalse);
      control.type('7');
      expect(api.value, 7);
      control.commit();
      // The commit names the interaction that began the edit.
      expect(commits.last, (7, NumberInputReason.inputChange));
      expect(control.key('ArrowUp'), isTrue);
      control.keyUp();
      expect((api.value, commits.last.$2), (8, NumberInputReason.stepKey));

      // A single press steps and commits; the maximum disables increment.
      expect(parts.increment.resolve(false).press(), isTrue);
      expect(parts.increment.resolve(false).press(), isTrue);
      expect(api.value, 10);
      expect(parts.increment.resolve(false).disabled, isTrue);
      expect(parts.decrement.resolve(true).disabled, isTrue);

      // Holding repeats until release.
      parts.decrement.resolve(false).pressStart();
      expect(api.value, 9);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      parts.decrement.resolve(false).pressEnd();
      final held = api.value!;
      expect(held, lessThan(9));
      expect(commits.last, (held, NumberInputReason.decrementPress));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(api.value, held, reason: 'Release stops the repeat.');

      // Scrubbing moves one step per two pixels and commits at the end.
      final scrub = parts.scrubArea.resolve(2);
      expect(scrub.start(), isTrue);
      expect(parts.scrubAreaCursor.resolve(null).visible, isTrue);
      parts.scrubArea.resolve(2).move(4);
      expect(api.value, held + 2);
      parts.scrubArea.resolve(2).end();
      expect(commits.last, (held + 2, NumberInputReason.scrub));
      expect(parts.scrubAreaCursor.resolve(null).visible, isFalse);
      expect(events, contains(NumberFormEvent.change));
      expect(parts.hiddenInput.resolve(null).value, '${(held + 2).toInt()}');

      Future<AgentStatus> act(
        String action, [
        List<Object?> args = const [],
      ]) async =>
          (await registry.act([AgentStep('Quantity', action, args)])).status;
      expect(await act('setValue', [3]), AgentStatus.completed);
      expect(api.value, 3);
      expect(await act('increment'), AgentStatus.completed);
      expect(api.value, 4);
      expect(await act('setValue', [42]), AgentStatus.refused);

      expect(api.reset(), isTrue);
      expect(api.value, 5);
      instance.context.setFormDisabled(true);
      expect(
        api.controller.isDisabled,
        isTrue,
        reason: 'The fieldset locks it.',
      );
      expect(parts.increment.resolve(false).press(), isFalse);
      instance.context.setFormDisabled(false);
      expect(api.controller.isDisabled, isFalse);
      api.focus();
      expect(focused, 1);
    },
  );

  test('wheel steps only when enabled and a controlled value waits', () {
    final requested = <double?>[];
    SdkNumberInputOptions options(double value) =>
        SdkNumberInputOptions.declarative(
          value: value,
          wheel: true,
          step: 0.5,
          onValueChange: (change) => requested.add(change.value),
        );
    final instance = numberInputPrimitive.create(options(1));
    addTearDown(instance.dispose);
    final control = instance.parts.control.resolve(null);
    expect(control.wheel(-10), isTrue);
    expect(requested, [1.5]);
    expect(instance.api.value, 1);
    expect(control.wheel(-10, deltaX: 40), isFalse);
    expect(control.wheel(-10, ctrl: true), isFalse);
    instance.updateOptions(options(1.5));
    expect(instance.context.state, 1.5);
    expect(instance.parts.control.resolve(null).text, '1.5');
  });
}
