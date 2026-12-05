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
}
