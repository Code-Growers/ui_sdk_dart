import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  const items = [
    SelectOption('a', 'Apple'),
    SelectOption('b', 'Banana'),
    SelectOption('c', 'Cherry', disabled: true),
  ];

  test('a select opens from its trigger, moves, chooses and resets', () {
    final changes = <List<String>>[];
    final instance = selectPrimitive.create(
      SdkSelectOptions.declarative(
        id: 'fruit',
        items: items,
        placeholder: 'Pick one',
        name: 'fruit',
        defaultValue: const ['a'],
        onValueChange: (change) => changes.add(change.value),
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    expect(parts.value.resolve(null).text, 'Apple');
    final trigger = parts.trigger.resolve(null);
    expect((trigger.id, trigger.listId), ('fruit-trigger', 'fruit-listbox'));
    expect(trigger.key('ArrowDown'), isTrue);
    expect(parts.trigger.resolve(null).open, isTrue);
    expect(parts.trigger.resolve(null).key('ArrowDown'), isTrue);
    expect(parts.trigger.resolve(null).activeId, 'fruit-option-b');
    expect(parts.trigger.resolve(null).key('Enter'), isTrue);
    expect(changes.last, ['b']);
    expect(instance.context.state, ['b']);
    expect(parts.trigger.resolve(null).open, isFalse);
    expect(parts.formInput.resolve(null).values, ['b']);

    parts.item.resolve('c').press();
    expect(instance.context.state, ['b']);
    expect(instance.api.reset(), isTrue);
    expect(instance.context.state, ['a']);
    parts.clear.resolve(null).press();
    expect(parts.value.resolve(null).placeholder, isTrue);
    expect(parts.value.resolve(null).text, 'Pick one');
  });

  test('agents set select values', () {
    final instance = selectPrimitive.create(
      const SdkSelectOptions.declarative(id: 's', items: items),
    );
    addTearDown(instance.dispose);
    final agent = selectPrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(agent['setValue']!(['Banana']), isTrue);
    expect(instance.context.state, ['b']);
  });

  test('an agent lists a select\'s options and chooses one by label', () async {
    final registry = ObservationRegistry();
    final instance = selectPrimitive.create(
      SdkSelectOptions.declarative(id: 'fruit', items: items),
      observer: registry,
      label: 'Fruit',
    );
    addTearDown(instance.dispose);
    final entry = registry.query(within: 'Fruit').single;
    expect(
      [for (final item in entry.items) item.label],
      ['Apple', 'Banana', 'Cherry'],
    );
    final result = await registry.act([
      AgentStep('Fruit', 'setValue', ['Banana']),
    ]);
    expect(result.status, AgentStatus.completed);
    expect(instance.context.state, ['b']);
    expect(
      (await registry.act([
        AgentStep('Fruit', 'setValue', ['Cherry']),
      ])).status,
      AgentStatus.refused,
    );
  });

  test('select-all parts cover the whole list and each named group', () {
    final instance = selectPrimitive.create(
      SdkSelectOptions.declarative(
        id: 'fruit',
        items: const [
          SelectOption('a', 'Apple', group: 'Red'),
          SelectOption('c', 'Cherry', group: 'Red', disabled: true),
          SelectOption('b', 'Banana', group: 'Yellow'),
        ],
        multiple: true,
        defaultOpen: true,
        selectAllLabel: 'All',
        groupSelectAllLabel: (group) => 'All $group',
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    final keys = [
      for (final row in parts.viewport.resolve(null).rows)
        if (row is SelectAllOption) row.value,
    ];
    expect(keys, hasLength(3));
    final [all, red, yellow] = [
      for (final key in keys) parts.selectAll.resolve(key),
    ];
    expect((all.label, all.group), ('All', null));
    expect((red.label, red.group), ('All Red', 'Red'));
    expect((yellow.label, yellow.group), ('All Yellow', 'Yellow'));
    expect(all.id, 'fruit-option-${Uri.encodeComponent(keys.first)}');
    red.press();
    expect(instance.context.state, ['a']);
    expect(parts.selectAll.resolve(keys[1]).checked, isTrue);
    final whole = parts.selectAll.resolve(keys.first);
    expect((whole.checked, whole.indeterminate), (false, true));
    whole.highlight();
    expect(parts.selectAll.resolve(keys.first).active, isTrue);
    expect(parts.trigger.resolve(null).activeId, whole.id);
    whole.press();
    expect(instance.context.state, ['a', 'b']);
    expect(instance.api.controller.isOpen, isTrue, reason: 'It stays open.');
    parts.selectAll.resolve(keys.first).press();
    expect(instance.context.state, isEmpty);
  });

  test('a disabled select keeps its select-all part from choosing', () {
    final instance = selectPrimitive.create(
      const SdkSelectOptions.declarative(
        id: 'fruit',
        items: items,
        multiple: true,
        disabled: true,
        selectAllLabel: 'All',
      ),
    );
    addTearDown(instance.dispose);
    final key = instance.api.controller.listRows.first.value;
    final all = instance.parts.selectAll.resolve(key);
    expect(all.disabled, isTrue);
    all.press();
    expect(instance.context.state, isEmpty);
  });
}
