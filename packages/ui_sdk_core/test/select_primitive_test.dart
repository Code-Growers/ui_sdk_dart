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
}
