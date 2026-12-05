import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream group-labels.test.ts cases. Groups point at
/// their label only while one is in the page.
void main() {
  Future<void> flush() => Future<void>.delayed(Duration.zero);

  MountedPrimitivePart bindLabel(PrimitiveInstance instance, String group) =>
      instance.mountPart('group-label')
        ..update(const {}, {'id': group, 'group': group}, const {});

  final lists =
      <
        (
          String,
          PrimitiveInstance Function(),
          String? Function(PrimitiveInstance, String),
        )
      >[
        (
          'listbox',
          () => listboxPrimitive.create(const SdkListboxOptions.declarative()),
          (i, g) => (i.parts as ListboxParts).group.resolve(g).labelledBy,
        ),
        (
          'select',
          () => selectPrimitive.create(
            const SdkSelectOptions.declarative(id: 's', items: []),
          ),
          (i, g) => (i.parts as SelectParts).group.resolve(g).labelledBy,
        ),
        (
          'combobox',
          () => comboboxPrimitive.create(
            const SdkComboboxOptions.declarative(id: 'c', items: []),
          ),
          (i, g) => (i.parts as ComboboxParts).group.resolve(g).labelledBy,
        ),
        (
          'trigger menu',
          () => triggerMenuPrimitive.create(
            SdkTriggerMenuOptions.declarative(
              id: 't',
              editor: TokenInputController(),
              triggers: const [],
            ),
          ),
          (i, g) => (i.parts as TriggerMenuParts).group.resolve(g).labelledBy,
        ),
      ];

  for (final (name, create, labelledBy) in lists) {
    test('a $name group without a label has no aria-labelledby', () async {
      final instance = create();
      addTearDown(instance.dispose);
      await flush();
      expect(labelledBy(instance, 'fruit'), isNull);
    });

    test(
      'a $name group is named by its label while the label is in the page',
      () async {
        final instance = create();
        addTearDown(instance.dispose);
        final label = bindLabel(instance, 'fruit');
        await flush();
        expect(labelledBy(instance, 'fruit'), isNotNull);
        expect(labelledBy(instance, 'herbs'), isNull);
        label.dispose();
        await flush();
        expect(labelledBy(instance, 'fruit'), isNull);
      },
    );
  }

  test(
    'a label bound again before its old cleanup keeps its group named',
    () async {
      final instance = listboxPrimitive.create(
        const SdkListboxOptions.declarative(),
      );
      addTearDown(instance.dispose);
      String? named() => instance.parts.group.resolve('fruit').labelledBy;
      final first = bindLabel(instance, 'fruit');
      await flush();
      final second = bindLabel(instance, 'fruit');
      first.dispose();
      await flush();
      expect(named(), isNotNull);
      second.dispose();
      await flush();
      expect(named(), isNull);
    },
  );

  test(
    'menu groups and radio groups are named only by a label in the page',
    () async {
      final instance = menuPrimitive.create(
        const SdkMenuOptions.declarative(id: 'm', items: []),
      );
      addTearDown(instance.dispose);
      expect(instance.parts.group.resolve('view').labelledBy, isNull);
      expect(instance.parts.group.resolve('sort').labelledBy, isNull);
      bindLabel(instance, 'view');
      bindLabel(instance, 'sort');
      await flush();
      expect(
        instance.parts.group.resolve('view').labelledBy,
        instance.parts.groupLabel.resolve('view').id,
      );
      expect(
        instance.parts.group.resolve('sort').labelledBy,
        instance.parts.groupLabel.resolve('sort').id,
      );
    },
  );

  test('labels that bind together change the state once', () async {
    final instance = listboxPrimitive.create(
      const SdkListboxOptions.declarative(),
    );
    addTearDown(instance.dispose);
    var changes = 0;
    instance.context.addListener(() => changes++);
    for (final group in ['fruit', 'herbs', 'nuts']) {
      bindLabel(instance, group);
    }
    await flush();
    expect(changes, 1);
  });
}
