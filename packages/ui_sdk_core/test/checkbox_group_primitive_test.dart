import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('grouped checkboxes and a parent share the group selection', () async {
    final changes = <List<String>>[];
    final group = checkboxGroupPrimitive.create(
      SdkCheckboxGroupOptions.declarative(
        defaultValue: const ['apple'],
        name: 'fruit',
        onValueChange: (change) => changes.add(change.value),
      ),
    );
    addTearDown(group.dispose);
    final api = group.api;
    PrimitiveInstance<
      SdkCheckboxOptions,
      Object,
      CheckApi<CheckState>,
      CheckboxParts
    >
    box(String value, {bool parent = false, bool disabled = false}) {
      final box = checkboxPrimitive.create(
        SdkCheckboxOptions.declarative(
          group: api,
          value: value,
          parent: parent,
          disabled: disabled,
        ),
      );
      addTearDown(box.dispose);
      return box;
    }

    final all = box('all', parent: true);
    final apple = box('apple'), pear = box('pear');
    final plum = box('plum', disabled: true);
    await Future<void>.delayed(Duration.zero);
    expect(api.members, ['apple', 'pear', 'plum']);
    expect(apple.api.checked, CheckState.checked);
    expect(all.api.checked, CheckState.mixed);
    expect(all.context.state, 'indeterminate');
    expect(apple.parts.input.resolve(null).name, 'fruit');
    expect(all.parts.input.resolve(null).name, isNull);

    expect(pear.api.press(), isTrue);
    expect(api.value, ['apple', 'pear']);
    expect(pear.api.checked, CheckState.checked);
    expect(plum.api.press(), isFalse);
    // The parent checks every enabled value, then clears them.
    expect(all.api.press(), isFalse, reason: 'All enabled values are on.');
    expect(apple.api.press(), isTrue);
    expect(all.api.press(), isTrue);
    // Values keep the members' order, as upstream's document order does.
    expect(api.value, ['apple', 'pear']);
    expect(all.api.checked, CheckState.mixed, reason: 'Plum stays off.');
    plum.updateOptions(
      SdkCheckboxOptions.declarative(group: api, value: 'plum'),
    );
    expect(all.api.press(), isTrue);
    expect(api.value, ['apple', 'pear', 'plum']);
    expect(all.api.checked, CheckState.checked);
    expect(all.api.press(), isTrue);
    expect(api.value, isEmpty);
    expect(changes, [
      ['apple', 'pear'],
      ['pear'],
      ['apple', 'pear'],
      ['apple', 'pear', 'plum'],
      <String>[],
    ]);

    expect(api.reset(), isTrue);
    expect(api.value, ['apple']);
    expect(apple.api.reset(), isFalse, reason: 'The group resets.');
    group.context.setFormDisabled(true);
    expect(pear.api.disabled, isTrue);
    expect(pear.api.press(), isFalse);
    expect(group.parts.groupInput.resolve(null).checked, isTrue);
  });

  test(
    'a controlled group waits for its owner and agents set values',
    () async {
      final requested = <List<String>>[];
      final registry = ObservationRegistry();
      late PrimitiveInstance<
        SdkCheckboxGroupOptions,
        List<String>,
        CheckboxGroupApi,
        CheckboxGroupParts
      >
      group;
      SdkCheckboxGroupOptions options(List<String> value) =>
          SdkCheckboxGroupOptions.declarative(
            value: value,
            allValues: const ['a', 'b'],
            onValueChange: (change) => requested.add(change.value),
          );
      group = checkboxGroupPrimitive.create(
        options(const []),
        observer: registry,
        label: 'Letters',
      );
      addTearDown(group.dispose);
      final b = checkboxPrimitive.create(
        SdkCheckboxOptions.declarative(group: group.api, value: 'b'),
      );
      addTearDown(b.dispose);
      expect(b.api.press(), isTrue);
      expect(requested, [
        ['b'],
      ]);
      expect(b.api.checked, CheckState.unchecked);
      group.updateOptions(options(const ['b']));
      expect(b.api.checked, CheckState.checked);
      expect(group.api.parentState, CheckState.mixed);

      group.updateOptions(options(const ['a', 'b']));
      Future<AgentStatus> act(String action, Object? arg) async =>
          (await registry.act([
            AgentStep('Letters', action, [arg]),
          ])).status;
      group.updateOptions(
        SdkCheckboxGroupOptions.declarative(
          defaultValue: const [],
          allValues: const ['a', 'b'],
        ),
      );
      expect(await act('setValue', ['a']), AgentStatus.completed);
      expect(group.api.value, ['a']);
      expect(await act('setAll', true), AgentStatus.completed);
      expect(group.api.value, ['a', 'b']);
      expect(await act('setValue', 'nope'), AgentStatus.refused);
    },
  );
}
