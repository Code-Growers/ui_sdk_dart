import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream combobox-enter-closed.test.ts cases. The
/// value handleKey returns is whether the renderer prevents the key's default.
void main() {
  void keepClosed(ValueChange<bool, SuggestionReason> change) {
    if (change.value) change.cancel();
  }

  test(
    'Enter adds typed text as a chip while the app keeps the list closed',
    () {
      final c = ComboboxController(
        const [],
        multiple: true,
        allowCustomValue: true,
        onOpenChange: keepClosed,
      );
      c.edit('alpha');
      expect(c.isOpen, isFalse);
      expect(c.handleKey('Enter'), isTrue);
      expect(c.selected, ['alpha']);
      expect(c.query, '');
    },
  );

  test('Enter in an empty closed chip field is left to the form', () {
    final c = ComboboxController(
      const [],
      multiple: true,
      allowCustomValue: true,
    );
    expect(c.handleKey('Enter'), isFalse);
  });

  test(
    'Enter adds the typed text, not a suggestion nobody saw, while the list is kept closed',
    () {
      final c = ComboboxController(
        const [SelectOption('alpha', 'alpha'), SelectOption('alps', 'alps')],
        multiple: true,
        allowCustomValue: true,
        autoHighlight: true,
        onOpenChange: keepClosed,
      );
      c.edit('al');
      expect(c.isOpen, isFalse);
      c.handleKey('Enter');
      expect(c.selected, ['al']);
    },
  );
}
