import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream item-icon.test.ts "item icons" cases for the
/// list primitives.
void main() {
  final parts =
      <
        (
          String,
          PrimitiveInstance Function(),
          ItemIconState Function(PrimitiveInstance, ItemIconProps),
        )
      >[
        (
          'menu-item-icon',
          () => menuPrimitive.create(
            const SdkMenuOptions.declarative(id: 'm', items: []),
          ),
          (i, p) => (i.parts as MenuParts).itemIcon.resolve(p),
        ),
        (
          'select-item-icon',
          () => selectPrimitive.create(
            const SdkSelectOptions.declarative(id: 's', items: []),
          ),
          (i, p) => (i.parts as SelectParts).itemIcon.resolve(p),
        ),
        (
          'combobox-item-icon',
          () => comboboxPrimitive.create(
            const SdkComboboxOptions.declarative(id: 'c', items: []),
          ),
          (i, p) => (i.parts as ComboboxParts).itemIcon.resolve(p),
        ),
        (
          'autocomplete-item-icon',
          () => autocompletePrimitive.create(
            const SdkAutocompleteOptions.declarative(id: 'a', items: []),
          ),
          (i, p) => (i.parts as AutocompleteParts).itemIcon.resolve(p),
        ),
        (
          'command-item-icon',
          () => commandPrimitive.create(
            const SdkCommandOptions.declarative(id: 'k', items: []),
          ),
          (i, p) => (i.parts as CommandParts).itemIcon.resolve(p),
        ),
        (
          'trigger-menu-item-icon',
          () => triggerMenuPrimitive.create(
            SdkTriggerMenuOptions.declarative(
              id: 't',
              editor: TokenInputController(),
              triggers: const [],
            ),
          ),
          (i, p) => (i.parts as TriggerMenuParts).itemIcon.resolve(p),
        ),
      ];

  for (final (name, create, icon) in parts) {
    test('$name is hidden from assistive technology', () {
      final instance = create();
      addTearDown(instance.dispose);
      final state = icon(instance, (item: 'i', mirror: false));
      expect(state.slot, name);
      expect(state.hidden, isTrue);
    });

    test('$name says when it flips in right-to-left text', () {
      final instance = create();
      addTearDown(instance.dispose);
      expect(icon(instance, (item: 'i', mirror: true)).mirror, isTrue);
      expect(icon(instance, (item: 'i', mirror: false)).mirror, isFalse);
    });
  }

  group('value icons', () {
    const fruit = [
      SelectOption('apple', 'Apple'),
      SelectOption('pear', 'Pear'),
    ];

    test(
      "a select's value icon is present once the selected item's icon is known",
      () async {
        final instance = selectPrimitive.create(
          const SdkSelectOptions.declarative(
            id: 's',
            items: fruit,
            defaultValue: ['apple'],
          ),
        );
        addTearDown(instance.dispose);
        bool present() => instance.parts.valueIcon.resolve(null).present;
        expect(present(), isFalse);
        instance.api.icons.register('apple', 'apple icon');
        await Future<void>.delayed(Duration.zero);
        expect(present(), isTrue);
        instance.api.setValue(['pear']);
        expect(present(), isFalse);
      },
    );

    test(
      'a combobox shows no value icon while several items are selected',
      () async {
        final instance = comboboxPrimitive.create(
          const SdkComboboxOptions.declarative(
            id: 'c',
            items: fruit,
            multiple: true,
            defaultValue: ['apple'],
          ),
        );
        addTearDown(instance.dispose);
        bool present() => instance.parts.valueIcon.resolve(null).present;
        instance.api.icons.register('apple', 'apple icon');
        instance.api.icons.register('pear', 'pear icon');
        await Future<void>.delayed(Duration.zero);
        expect(present(), isTrue);
        instance.api.setValue(['apple', 'pear']);
        expect(present(), isFalse);
      },
    );

    // Ported from upstream combobox-value-icon-labels.test.tsx (#1942): Dart
    // has no hidden list to mount for a closed value; the icon shows as soon
    // as its item's icon is known, whether labels come from items or not.
    test(
      "a closed combobox shows its value's icon, also for a value set while closed",
      () async {
        final instance = comboboxPrimitive.create(
          const SdkComboboxOptions.declarative(
            id: 'c',
            items: fruit,
            defaultValue: ['pear'],
          ),
        );
        addTearDown(instance.dispose);
        ValueIconState icon() => instance.parts.valueIcon.resolve(null);
        instance.api.icons.register('apple', 'apple icon');
        instance.api.icons.register('pear', 'pear icon');
        await Future<void>.delayed(Duration.zero);
        expect(instance.api.controller.isOpen, isFalse);
        expect(icon().icon, 'pear icon');
        instance.api.setValue([]);
        expect(icon().present, isFalse);
        instance.api.setValue(['apple']);
        expect(instance.api.controller.isOpen, isFalse);
        expect(icon().icon, 'apple icon');
      },
    );

    test('an icon stays known after its item leaves, as what keep leaves', () {
      final icons = ItemIcons(() {});
      final unregister = icons.register('apple', 'live', (_) => 'copy');
      expect(icons.get('apple'), 'live');
      unregister();
      expect(icons.get('apple'), 'copy');
    });
  });
}
