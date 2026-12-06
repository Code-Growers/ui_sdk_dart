import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream combobox-popup-input.test.ts. Upstream tells from the
/// DOM whether the input sits in the popup; Dart renderers say so with
/// `edit(searching:)` (Jaspr and Flutter pass it for `inputInPopup`).
void main() {
  const items = [SelectOption('jp', 'Japan'), SelectOption('de', 'Germany')];

  test(
    'deleting the search in a popup keeps the selection after focus leaves',
    () {
      final changes = <List<String>>[];
      final c = ComboboxController(
        items,
        initial: ['jp'],
        onChange: (change) => changes.add(change.value),
      );
      c.pressTrigger();
      c.edit('ger', searching: true);
      c.edit('', searching: true);
      expect(c.formValue, 'jp');
      c.dismiss(reason: SuggestionReason.focusOut);
      expect(c.isOpen, isFalse);
      expect(c.formValue, 'jp');
      expect(changes, isEmpty);
    },
  );

  test(
    'deleting the text in an input outside the popup clears the selection',
    () {
      final c = ComboboxController(items, initial: ['jp']);
      c.edit('');
      c.dismiss(reason: SuggestionReason.focusOut);
      expect(c.formValue, isNull);
    },
  );

  test(
    'deleting the text in an input a sheet moved into its header clears the selection',
    () {
      // A sheet's header input mirrors the field's own input, which shows the value.
      final c = ComboboxController(items, initial: ['jp']);
      c.pressTrigger();
      c.edit('');
      expect(c.formValue, isNull);
    },
  );

  test('the primitive input passes searching through to the controller', () {
    final instance = comboboxPrimitive.create(
      const SdkComboboxOptions.declarative(
        id: 'c',
        items: items,
        defaultValue: ['jp'],
      ),
    );
    addTearDown(instance.dispose);
    instance.parts.input.resolve(null).edit('', searching: true);
    expect(instance.context.state, ['jp']);
    instance.parts.input.resolve(null).edit('');
    expect(instance.context.state, isEmpty);
  });
}
