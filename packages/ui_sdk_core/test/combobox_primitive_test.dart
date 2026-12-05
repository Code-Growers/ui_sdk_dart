import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  const items = [
    SelectOption('ada', 'Ada'),
    SelectOption('alan', 'Alan'),
    SelectOption('grace', 'Grace'),
  ];

  test('a combobox filters while typing and chooses with keys', () {
    final changes = <List<String>>[];
    final instance = comboboxPrimitive.create(
      SdkComboboxOptions.declarative(
        id: 'who',
        items: items,
        name: 'who',
        autoHighlight: ComboboxAutoHighlight.whileTyping,
        onValueChange: (change) => changes.add(change.value),
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    parts.input.resolve(null).edit('a');
    expect(parts.input.resolve(null).open, isTrue);
    expect(
      [for (final o in parts.viewport.resolve(null).rows) o.value],
      ['ada', 'alan', 'grace'],
    );
    parts.input.resolve(null).edit('al');
    expect(parts.input.resolve(null).activeId, 'who-option-alan');
    expect(parts.input.resolve(null).key('Enter'), isTrue);
    expect(changes.last, ['alan']);
    expect(instance.context.state, ['alan']);
    expect(parts.formInput.resolve(null).values, ['alan']);
    expect(parts.clear.resolve(null).hidden, isFalse);
    parts.clear.resolve(null).press();
    expect(instance.context.state, isEmpty);
  });

  test('an autocomplete reports its text and agents set it', () {
    final instance = autocompletePrimitive.create(
      const SdkAutocompleteOptions.declarative(id: 'q', items: items),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    parts.input.resolve(null).edit('gr');
    expect(instance.context.state, 'gr');
    expect(parts.input.resolve(null).open, isTrue);
    parts.item.resolve('grace').press();
    expect(instance.context.state, 'Grace');
    final agent = autocompletePrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(agent['setValue']!(['Ada']), isTrue);
    expect(instance.context.state, 'Ada');
  });

  test(
    'an agent lists a combobox\'s options and chooses one by label',
    () async {
      final registry = ObservationRegistry();
      final instance = comboboxPrimitive.create(
        SdkComboboxOptions.declarative(id: 'who', items: items),
        observer: registry,
        label: 'Who',
      );
      addTearDown(instance.dispose);
      final entry = registry.query(within: 'Who').single;
      expect(
        [for (final item in entry.items) item.label],
        ['Ada', 'Alan', 'Grace'],
      );
      final result = await registry.act([
        AgentStep('Who', 'setValue', ['Grace']),
      ]);
      expect(result.status, AgentStatus.completed);
      expect(instance.context.state, ['grace']);
    },
  );
}
