import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the controller side of the pinned upstream
/// highlight-from-code.test.ts cases.
void main() {
  const items = [
    SelectOption('backlog', 'Backlog'),
    SelectOption('todo', 'Todo', disabled: true),
    SelectOption('done', 'Done'),
  ];

  test('a combobox highlights an item from code once its list is open', () {
    final heard = <String?>[];
    final c = ComboboxController(
      items,
      onHighlight: (value, _) => heard.add(value),
    );
    expect(c.highlight('done'), isFalse);
    c.show();
    expect(c.highlight('done'), isTrue);
    expect(c.active, 'done');
    expect(heard.last, 'done');
    expect(c.highlight('todo'), isFalse);
    expect(c.highlight('missing'), isFalse);
    expect(c.highlight(null), isTrue);
    expect(c.active, isNull);
  });

  test(
    'a combobox highlights only the items its query shows, and no action',
    () {
      final c = ComboboxController(items, initialOpen: true);
      c.setQuery('Back');
      expect(c.highlight('done'), isFalse);
      expect(c.highlight('backlog'), isTrue);
    },
  );

  test("an autocomplete highlights a suggestion from code once it's open", () {
    final c = AutocompleteController(const [
      SelectOption('Apple', 'Apple'),
      SelectOption('Banana', 'Banana'),
      SelectOption('Cherry', 'Cherry'),
    ], initialOpen: true);
    expect(c.highlight('Cherry'), isTrue);
    expect(c.active, 'Cherry');
  });

  test(
    'a listbox highlights an option from code, or gives it the tab stop while focus is outside',
    () {
      // The tab stop and DOM focus belong to the renderer; the controller
      // moves the active option and never selects.
      final list = ListboxController(items, automatic: false);
      list.highlight('done');
      expect(list.active, 'done');
      list.highlight('todo');
      expect(list.active, 'done');
      expect(list.value, isEmpty);
    },
  );
}
