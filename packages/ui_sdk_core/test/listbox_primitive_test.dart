import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  Future<void> mount(
    PrimitiveInstance<SdkListboxOptions, List<String>, ListboxApi, ListboxParts>
    instance,
    List<(String, String, bool)> items,
  ) async {
    for (final (value, label, disabled) in items) {
      instance.mountPart('item').update(const {}, {
        'value': value,
        'label': label,
        'disabled': disabled,
      }, const {});
    }
    await Future<void>.delayed(Duration.zero);
  }

  test(
    'a listbox registers items, selects by press and key, and types ahead',
    () async {
      final changes = <(List<String>, ListboxReason)>[];
      final focused = <String>[];
      final instance = listboxPrimitive.create(
        SdkListboxOptions.declarative(
          defaultValue: const ['b'],
          onValueChange: (change) => changes.add((change.value, change.reason)),
        ),
      );
      addTearDown(instance.dispose);
      instance.api.bindFocusHandler(focused.add);
      await mount(instance, [
        ('a', 'Apple', false),
        ('b', 'Banana', false),
        ('c', 'Cherry', true),
        ('d', 'Date', false),
      ]);
      final parts = instance.parts;
      expect(instance.context.state, ['b']);
      expect(parts.root.resolve(null).active, 'b');
      expect(parts.item.resolve(const ListboxItemProps('c')).disabled, isTrue);

      expect(parts.root.resolve(null).key('ArrowDown'), isTrue);
      expect(instance.context.state, ['d'], reason: 'Skips disabled items.');
      expect(focused, ['d']);
      expect(parts.root.resolve(null).key('a'), isTrue);
      expect(instance.context.state, ['a']);
      parts.item.resolve(const ListboxItemProps('b')).press();
      expect(changes.last.$1, ['b']);
      expect(changes.last.$2, ListboxReason.itemPress);
      expect(parts.itemIndicator.resolve('b').selected, isTrue);
      parts.item.resolve(const ListboxItemProps('d')).focused();
      expect(parts.root.resolve(null).active, 'd');
      expect(instance.context.state, ['b'], reason: 'Focus does not select.');
    },
  );

  test('a multiple listbox toggles and resets for its form', () async {
    final instance = listboxPrimitive.create(
      const SdkListboxOptions.declarative(
        multiple: true,
        name: 'fruit',
        defaultValue: ['a'],
      ),
    );
    addTearDown(instance.dispose);
    await mount(instance, [('a', 'A', false), ('b', 'B', false)]);
    final parts = instance.parts;
    parts.item.resolve(const ListboxItemProps('b')).press();
    expect(parts.formInput.resolve(null).values, ['a', 'b']);
    expect(instance.api.reset(), isTrue);
    expect(instance.context.state, ['a']);
    instance.context.setFormDisabled(true);
    parts.item.resolve(const ListboxItemProps('b')).press();
    expect(instance.context.state, ['a']);
  });
}
