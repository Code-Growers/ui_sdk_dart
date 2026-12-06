import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

// Ports of the pinned upstream cases that read the optional parts upstream
// ships as features: listbox-rows.test.ts (select all), listbox.test.ts
// (create) and menu-headless.test.ts (radio items). Upstream registers each
// feature with `use` and reads `instance.part(slot)`; Dart reads the typed
// parts of the same primitive.
void main() {
  const fruits = [
    SelectOption('apple', 'Apple'),
    SelectOption('banana', 'Banana'),
    SelectOption('cherry', 'Cherry', disabled: true),
    SelectOption('orange', 'Orange'),
  ];

  String selectAllKey(List<SelectOption> rows) =>
      rows.whereType<SelectAllOption>().first.value;

  group('select all', () {
    test(
      'selects every item that matches and can be chosen, then clears them',
      () {
        final instance = comboboxPrimitive.create(
          const SdkComboboxOptions.declarative(
            id: 'c',
            items: fruits,
            multiple: true,
            selectAllLabel: 'All',
          ),
        );
        addTearDown(instance.dispose);
        instance.api.setOpen(true);
        final key = selectAllKey(instance.parts.viewport.resolve(null).rows);
        instance.parts.selectAll.resolve(key).press();
        expect(instance.context.state, ['apple', 'banana', 'orange']);
        instance.parts.selectAll.resolve(key).press();
        expect(instance.context.state, isEmpty);
      },
    );

    test(
      'covers only what the text matches, and keeps what else was selected',
      () {
        final instance = comboboxPrimitive.create(
          const SdkComboboxOptions.declarative(
            id: 'c',
            items: fruits,
            multiple: true,
            defaultValue: ['apple'],
            selectAllLabel: 'All',
          ),
        );
        addTearDown(instance.dispose);
        instance.api.setOpen(true);
        instance.parts.input.resolve(null).edit('an');
        final key = selectAllKey(instance.parts.viewport.resolve(null).rows);
        instance.parts.selectAll.resolve(key).press();
        expect(instance.context.state, ['apple', 'banana', 'orange']);
      },
    );

    test(
      'is indeterminate while some are selected, and disabled when choosing all would pass maxSelected',
      () {
        final instance = selectPrimitive.create(
          const SdkSelectOptions.declarative(
            id: 's',
            items: fruits,
            multiple: true,
            defaultValue: ['banana'],
            selectAllLabel: 'All',
          ),
        );
        addTearDown(instance.dispose);
        final key = selectAllKey(instance.parts.viewport.resolve(null).rows);
        ListSelectAllState state() => instance.parts.selectAll.resolve(key);
        expect((state().checked, state().indeterminate), (false, true));
        state().press();
        expect((state().checked, state().indeterminate), (true, false));
        final limited = comboboxPrimitive.create(
          const SdkComboboxOptions.declarative(
            id: 'c',
            items: fruits,
            multiple: true,
            maxSelected: 2,
            selectAllLabel: 'All',
          ),
        );
        addTearDown(limited.dispose);
        final limitedKey = selectAllKey(
          limited.parts.viewport.resolve(null).rows,
        );
        expect(limited.parts.selectAll.resolve(limitedKey).disabled, isTrue);
        limited.parts.selectAll.resolve(limitedKey).press();
        expect(limited.context.state, isEmpty);
      },
    );
  });

  test('the create option hides on an exact match and respects minLength', () {
    final instance = comboboxPrimitive.create(
      SdkComboboxOptions.declarative(
        id: 'c',
        items: fruits,
        createMinLength: 3,
        onCreate: (_) {},
      ),
    );
    addTearDown(instance.dispose);
    final input = instance.parts.input.resolve(null);
    input.edit('apple');
    expect(instance.parts.create.resolve(null).present, isFalse);
    input.edit('ki');
    expect(instance.parts.create.resolve(null).present, isFalse);
    input.edit('kiwi');
    expect(instance.parts.create.resolve(null).present, isTrue);
  });

  group('menu radio items', () {
    test(
      'choosing the selected radio item still closes a menu that closes on select',
      () async {
        final changes = <String>[];
        final instance = menuPrimitive.create(
          SdkMenuOptions.declarative(
            id: 'radio-close',
            items: const [
              MenuEntry(
                'personal',
                'Personal',
                kind: MenuEntryKind.radio,
                group: 'account',
                closeOnSelect: true,
              ),
            ],
            onValueChange: (_, change) => changes.add(change.value),
          ),
        );
        addTearDown(instance.dispose);
        instance.api.setOpen(true);
        instance.parts.radioItem.resolve('personal').press();
        await Future<void>.delayed(Duration.zero);
        expect(instance.context.state, isFalse);
        instance.api.setOpen(true);
        instance.parts.radioItem.resolve('personal').press();
        await Future<void>.delayed(Duration.zero);
        expect(instance.context.state, isFalse);
        expect(changes, ['personal']);
      },
    );

    test(
      'choosing the selected radio item keeps a menu open by default',
      () async {
        final instance = menuPrimitive.create(
          const SdkMenuOptions.declarative(
            id: 'radio-open',
            items: [
              MenuEntry(
                'name',
                'Name',
                kind: MenuEntryKind.radio,
                group: 'sort',
              ),
            ],
          ),
        );
        addTearDown(instance.dispose);
        instance.api.setOpen(true);
        instance.parts.radioItem.resolve('name').press();
        await Future<void>.delayed(Duration.zero);
        instance.parts.radioItem.resolve('name').press();
        await Future<void>.delayed(Duration.zero);
        expect(instance.context.state, isTrue);
      },
    );
  });
}
