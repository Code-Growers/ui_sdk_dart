import 'dart:async';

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

  group('feature parts', () {
    test('select-all toggles every enabled match and reads as mixed', () {
      final instance = comboboxPrimitive.create(
        const SdkComboboxOptions.declarative(
          id: 'who',
          items: [...items, SelectOption('off', 'Off', disabled: true)],
          multiple: true,
          defaultValue: ['ada'],
          defaultOpen: true,
          selectAllLabel: 'All',
        ),
      );
      addTearDown(instance.dispose);
      final parts = instance.parts;
      final key = parts.viewport
          .resolve(null)
          .rows
          .whereType<SelectAllOption>()
          .single
          .value;
      var all = parts.selectAll.resolve(key);
      expect(all.id, 'who-option-${Uri.encodeComponent(key)}');
      expect(all.label, 'All');
      expect(all.group, isNull);
      expect(
        (all.checked, all.indeterminate, all.disabled),
        (false, true, false),
      );
      all.highlight();
      expect(parts.selectAll.resolve(key).active, isTrue);
      expect(parts.input.resolve(null).activeId, all.id);
      all.press();
      expect(instance.context.state, ['ada', 'alan', 'grace']);
      all = parts.selectAll.resolve(key);
      expect((all.checked, all.indeterminate), (true, false));
      all.press();
      expect(instance.context.state, isEmpty);
    });

    test('select-all is disabled when choosing all would pass maxSelected', () {
      final instance = comboboxPrimitive.create(
        const SdkComboboxOptions.declarative(
          id: 'who',
          items: items,
          multiple: true,
          maxSelected: 2,
          defaultOpen: true,
          selectAllLabel: 'All',
        ),
      );
      addTearDown(instance.dispose);
      final parts = instance.parts;
      final key = parts.viewport.resolve(null).rows.first.value;
      expect(parts.selectAll.resolve(key).disabled, isTrue);
      parts.selectAll.resolve(key).press();
      expect(instance.context.state, isEmpty);
    });

    test(
      'the create part offers unmatched text and waits for onCreate',
      () async {
        final created = <String>[];
        final done = Completer<void>();
        final instance = comboboxPrimitive.create(
          SdkComboboxOptions.declarative(
            id: 'who',
            items: items,
            multiple: true,
            createMinLength: 2,
            createLabel: (query) => 'Add $query',
            onCreate: (query) {
              created.add(query);
              return done.future;
            },
          ),
        );
        addTearDown(instance.dispose);
        final parts = instance.parts;
        expect(parts.create.resolve(null).present, isFalse);
        parts.input.resolve(null).edit('k');
        expect(
          parts.create.resolve(null).present,
          isFalse,
          reason: 'Too short',
        );
        parts.input.resolve(null).edit('ada');
        expect(parts.create.resolve(null).present, isFalse, reason: 'A match');
        parts.input.resolve(null).edit(' kim ');
        var create = parts.create.resolve(null);
        expect(create.present, isTrue);
        expect(create.query, 'kim');
        expect(create.label, 'Add kim');
        create.highlight();
        create = parts.create.resolve(null);
        expect(create.active, isTrue);
        expect(parts.input.resolve(null).activeId, create.id);
        create.press();
        expect(created, ['kim']);
        expect(parts.create.resolve(null).pending, isTrue);
        parts.create.resolve(null).press();
        expect(created, ['kim'], reason: 'A pending creation asks once.');
        done.complete();
        await Future<void>.delayed(Duration.zero);
        expect(parts.create.resolve(null).pending, isFalse);
        expect(parts.input.resolve(null).text, '');
      },
    );

    test('chips name each value, remove it, and move between chips', () {
      final instance = comboboxPrimitive.create(
        const SdkComboboxOptions.declarative(
          id: 'who',
          items: items,
          multiple: true,
          defaultValue: ['ada', 'alan', 'grace'],
        ),
      );
      addTearDown(instance.dispose);
      final parts = instance.parts;
      final chips = parts.chips.resolve(null);
      expect(chips.id, 'who-chips');
      expect(chips.labelledBy, isNull, reason: 'No label part is bound.');
      final ada = parts.chip.resolve('ada');
      expect(ada.id, 'who-chip-ada');
      expect(
        (ada.value, ada.label, ada.disabled, ada.hidden),
        ('ada', 'Ada', false, false),
      );
      expect(parts.chipRemove.resolve('ada').disabled, isFalse);
      parts.chipRemove.resolve('ada').press();
      expect(instance.context.state, ['alan', 'grace']);

      final focused = <String?>[];
      final alan = parts.chip.resolve('alan');
      expect(alan.key('ArrowRight', rtl: false, focus: focused.add), isTrue);
      expect(alan.key('ArrowLeft', rtl: true, focus: focused.add), isTrue);
      expect(alan.key('Escape', rtl: false, focus: focused.add), isTrue);
      expect(alan.key('x', rtl: false, focus: focused.add), isFalse);
      expect(focused, ['grace', 'grace', null]);
      expect(alan.key('Delete', rtl: false, focus: focused.add), isTrue);
      expect(instance.context.state, ['grace']);
      expect(focused.last, 'grace');
      parts.chip.resolve('grace').remove();
      expect(instance.context.state, isEmpty);
    });

    test('the chips take the name of a bound label part', () async {
      final instance = comboboxPrimitive.create(
        const SdkComboboxOptions.declarative(
          id: 'who',
          items: items,
          multiple: true,
        ),
      );
      addTearDown(instance.dispose);
      final label = instance.mountPart('label')
        ..update(const {}, const {}, const {});
      await Future<void>.delayed(Duration.zero);
      expect(instance.parts.chips.resolve(null).labelledBy, 'who-label');
      label.dispose();
      expect(instance.parts.chips.resolve(null).labelledBy, isNull);
    });

    test('chips of a read-only combobox stay', () {
      final instance = comboboxPrimitive.create(
        const SdkComboboxOptions.declarative(
          id: 'who',
          items: items,
          multiple: true,
          readOnly: true,
          defaultValue: ['ada', 'alan'],
        ),
      );
      addTearDown(instance.dispose);
      final parts = instance.parts;
      expect(parts.chip.resolve('ada').disabled, isTrue);
      expect(parts.chipRemove.resolve('ada').disabled, isTrue);
      parts.chipRemove.resolve('ada').press();
      parts.chip.resolve('ada').remove();
      parts.chip.resolve('ada').key('Backspace', rtl: false, focus: (_) {});
      expect(instance.context.state, ['ada', 'alan']);
      expect(parts.chips.resolve(null).readOnly, isTrue);
    });

    test('the chips overflow counts the chips past those that fit', () {
      final instance = comboboxPrimitive.create(
        const SdkComboboxOptions.declarative(
          id: 'who',
          items: items,
          multiple: true,
          defaultValue: ['ada', 'alan', 'grace'],
        ),
      );
      addTearDown(instance.dispose);
      final parts = instance.parts;
      var notified = 0;
      instance.context.addListener(() => notified++);
      var overflow = parts.chipsOverflow.resolve(null);
      expect(
        (overflow.count, overflow.labels.join(), overflow.hidden),
        (0, '', true),
      );
      overflow.fit(1);
      expect(notified, 1);
      overflow = parts.chipsOverflow.resolve(null);
      expect(overflow.count, 2);
      expect(overflow.labels, ['Alan', 'Grace']);
      expect(overflow.hidden, isFalse);
      expect(parts.chip.resolve('ada').hidden, isFalse);
      expect(parts.chip.resolve('alan').hidden, isTrue);
      final focused = <String?>[];
      parts.chip
          .resolve('ada')
          .key('ArrowRight', rtl: false, focus: focused.add);
      expect(focused, [null], reason: 'Past the last visible chip: the input.');
      overflow.fit(null);
      expect(parts.chipsOverflow.resolve(null).hidden, isTrue);
      expect(parts.chip.resolve('grace').hidden, isFalse);
    });
  });
}
