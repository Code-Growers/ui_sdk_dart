import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream fieldset.test.ts cases: `setFormDisabled` is
/// how a disabled fieldset around a control reaches it.
void main() {
  final cases =
      <(String, void Function(bool), bool Function(), void Function())>[];

  final checkbox = checkboxPrimitive.create(
    const SdkCheckboxOptions.declarative(),
  );
  cases.add((
    'Checkbox',
    checkbox.api.setFormDisabled,
    () => checkbox.parts.root.resolve(null).disabled,
    checkbox.dispose,
  ));
  final group = checkboxGroupPrimitive.create(
    const SdkCheckboxGroupOptions.declarative(),
  );
  cases.add((
    'Checkbox Group',
    group.api.setFormDisabled,
    () => group.parts.group.resolve(null).disabled,
    group.dispose,
  ));
  final radio = radioGroupPrimitive.create(
    const SdkRadioGroupOptions.declarative(),
  );
  cases.add((
    'Radio Group',
    radio.api.setFormDisabled,
    () => radio.parts.group.resolve(null).disabled,
    radio.dispose,
  ));
  final number = numberInputPrimitive.create(
    const SdkNumberInputOptions.declarative(),
  );
  cases.add((
    'Number Input',
    number.api.setFormDisabled,
    () => number.parts.root.resolve(null).disabled,
    number.dispose,
  ));
  final slider = sliderPrimitive.create(const SdkSliderOptions.declarative());
  cases.add((
    'Slider',
    slider.api.setFormDisabled,
    () => slider.parts.root.resolve(null).disabled,
    slider.dispose,
  ));

  for (final (name, setFormDisabled, disabled, dispose) in cases) {
    test(
      'a disabled fieldset disables $name, and enabling it enables it again',
      () {
        addTearDown(dispose);
        setFormDisabled(true);
        expect(disabled(), isTrue);
        setFormDisabled(false);
        expect(disabled(), isFalse);
      },
    );
  }

  // Ported from fieldset-live.test.ts.
  test(
    "an agent can't change a toggle group inside a disabled toolbar",
    () async {
      final registry = ObservationRegistry();
      final controller = ToggleGroupController(const [
        ToggleItem('bold', 'Bold'),
        ToggleItem('italic', 'Italic'),
      ]);
      addTearDown(controller.dispose);
      final group = toggleGroupPrimitive.create(
        ToggleGroupOptions(controller: controller),
        observer: registry,
        label: 'Format',
      );
      addTearDown(group.dispose);
      final toolbar = ToolbarController([
        controller.asToolbarGroup('Format'),
      ], disabled: true);
      final seen = registry.snapshot();
      expect(seen, hasLength(1));
      expect(seen.single.actions, isEmpty);
      final outcome = await registry.act([
        AgentStep(seen.single.ref, 'setValue', const [
          ['bold'],
        ]),
      ]);
      expect(outcome.status, isNot(AgentStatus.completed));
      expect(controller.value, isEmpty);
      expect(group.api.disabled, isTrue);
      toolbar.replaceParts(const []);
      expect(registry.snapshot().single.actions, isNotEmpty);
    },
  );
}
