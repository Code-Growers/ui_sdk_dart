import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream controlled-lists.test.ts cases. Upstream
/// drives a data-backed listbox; the Dart listbox reads its items from mounted
/// parts, so the data list is exercised through the typed select primitive.
void main() {
  test('a data list changed in place reaches the instance as a new list', () {
    final items = [
      const SelectOption('a', 'Alpha'),
      const SelectOption('b', 'Beta'),
    ];
    final options = SdkSelectOptions.declarative(id: 'l', items: items);
    final instance = selectPrimitive.create(options);
    addTearDown(instance.dispose);
    items[1] = const SelectOption('b', 'Changed', disabled: true);
    instance.updateOptions(SdkSelectOptions.declarative(id: 'l', items: items));
    final option = instance.api.controller.options[1];
    expect(option.disabled, isTrue);
    expect(option.label, 'Changed');
    expect(instance.parts.item.resolve('b').disabled, isTrue);
  });

  test(
    'a data list handed over with nothing changed in it keeps its identity',
    () {
      final items = [
        const SelectOption('a', 'Alpha'),
        const SelectOption('b', 'Beta'),
      ];
      final instance = selectPrimitive.create(
        SdkSelectOptions.declarative(id: 'l', items: items),
      );
      addTearDown(instance.dispose);
      final before = instance.api.controller.options;
      instance.updateOptions(
        SdkSelectOptions.declarative(id: 'l', items: items),
      );
      instance.updateOptions(
        SdkSelectOptions.declarative(id: 'l', items: items),
      );
      expect(identical(instance.api.controller.options, before), isTrue);
    },
  );
}
