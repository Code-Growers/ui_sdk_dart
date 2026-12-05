import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream page-keys.test.ts cases. The scroll picker
/// case has no Dart counterpart; see the parity report.
void main() {
  final letters = 'abcdefghijkl'.split('');
  final options = [for (final l in letters) SelectOption(l, l)];

  test(
    "a combobox's page keys stop at the ends, and its arrows still wrap",
    () {
      final c = ComboboxController(options);
      expect(c.handleKey('ArrowUp'), isTrue);
      expect(c.active, 'l');
      c.handleKey('PageDown');
      expect(c.active, 'l');
      c.handleKey('PageUp');
      c.handleKey('PageUp');
      expect(c.active, 'a');
      c.handleKey('ArrowUp');
      expect(c.active, 'l');
    },
  );

  test("a listbox's page keys move a page, and stop at the ends", () {
    final c = ListboxController(options);
    c.handleKey('Home');
    expect(c.active, 'a');
    c.handleKey('PageDown');
    expect(c.active, 'k');
    c.handleKey('PageDown');
    expect(c.active, 'l');
    c.handleKey('PageUp');
    c.handleKey('PageUp');
    expect(c.active, 'a');
  });
}
