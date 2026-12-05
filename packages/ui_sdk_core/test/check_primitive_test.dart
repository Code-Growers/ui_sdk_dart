import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a declarative checkbox presses, resets and reports mixed state', () {
    final changes = <CheckState>[];
    final instance = checkboxPrimitive.create(
      SdkCheckboxOptions.declarative(
        defaultChecked: CheckState.mixed,
        name: 'terms',
        value: 'yes',
        required: true,
        onCheckedChange: (change) => changes.add(change.value),
      ),
    );
    addTearDown(instance.dispose);
    final api = instance.api, parts = instance.parts;
    var pressed = 0;
    api.bindPressHandler(() => pressed++);

    var root = parts.root.resolve(null);
    expect((root.mixed, root.on, root.required), (true, false, true));
    expect(instance.context.state, 'indeterminate');
    expect(parts.indicator.resolve(false).present, isTrue);
    final input = parts.input.resolve(null);
    expect((input.name, input.value, input.mixed), ('terms', 'yes', true));

    // Pressing an indeterminate checkbox checks it.
    expect(root.press(), isTrue);
    expect(api.checked, CheckState.checked);
    expect(instance.context.state, true);
    expect(pressed, 1);
    expect(parts.root.resolve(null).press(), isTrue);
    expect(parts.indicator.resolve(false).present, isFalse);
    expect(parts.indicator.resolve(true).present, isTrue);
    expect(changes, [CheckState.checked, CheckState.unchecked]);

    expect(api.reset(), isTrue);
    expect(api.checked, CheckState.mixed);
    expect(pressed, 2, reason: 'A reset is not a press.');
  });

  test('a controlled switch waits for its owner and respects locks', () {
    final requested = <bool>[];
    var options = SdkSwitchOptions.declarative(
      checked: false,
      onCheckedChange: (change) => requested.add(change.value),
    );
    final instance = switchPrimitive.create(options);
    addTearDown(instance.dispose);
    final api = instance.api, parts = instance.parts;
    expect(parts.root.resolve(null).press(), isTrue);
    expect(requested, [true]);
    expect(api.checked, isFalse);
    instance.updateOptions(
      SdkSwitchOptions.declarative(
        checked: true,
        readOnly: true,
        onCheckedChange: (change) => requested.add(change.value),
      ),
    );
    expect(api.checked, isTrue);
    expect(parts.thumb.resolve(null).on, isTrue);
    expect(parts.root.resolve(null).readOnly, isTrue);
    expect(parts.root.resolve(null).press(), isFalse);
    instance.updateOptions(
      SdkSwitchOptions.declarative(checked: true, disabled: true),
    );
    expect(parts.thumb.resolve(null).disabled, isTrue);
    expect(api.setChecked(false), isFalse);
    instance.context.setFormDisabled(false);
    instance.updateOptions(const SdkSwitchOptions.declarative(checked: true));
    instance.context.setFormDisabled(true);
    expect(parts.input.resolve(null).disabled, isTrue);
    expect(api.press(), isFalse);
    expect(requested, [true]);
  });

  test('a supplied controller drives focus and agents set the value', () async {
    final registry = ObservationRegistry();
    final controller = CheckboxController();
    final instance = checkboxPrimitive.create(
      SdkCheckboxOptions(controller: controller),
      observer: registry,
      label: 'Terms',
    );
    addTearDown(instance.dispose);
    var focused = 0;
    instance.api.bindFocusHandler(() => focused++);
    controller.focus();
    instance.api.focus();
    expect(focused, 2);

    Future<AgentStatus> set(Object? value) async => (await registry.act([
      AgentStep('Terms', 'setChecked', [value]),
    ])).status;
    expect(await set('indeterminate'), AgentStatus.completed);
    expect(controller.value, CheckState.mixed);
    expect(await set(true), AgentStatus.completed);
    expect(instance.context.state, true);
    expect(await set('yes'), AgentStatus.invalidArgument);

    controller.readOnly = true;
    controller.notifyListeners();
    // A read-only checkbox offers no action.
    expect(await set(false), AgentStatus.unavailable);
    expect(controller.value, CheckState.checked);
  });
}
