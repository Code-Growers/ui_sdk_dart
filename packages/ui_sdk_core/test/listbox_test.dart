import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

const items = [
  SelectOption('a', 'Alpha'),
  SelectOption('b', 'Bravo', disabled: true),
  SelectOption('c', 'Charlie'),
  SelectOption('d', 'Delta'),
  SelectOption('e', 'Echo'),
];
void main() {
  test('controlled selection and highlight survive option replacement', () {
    final highlights = <String?>[], requests = <List<String>>[];
    final c = ListboxController(
      const [SelectOption('a', 'A'), SelectOption('b', 'B')],
      controlled: true,
      onChange: (e) => requests.add(e.value),
      onHighlight: (v, _) => highlights.add(v),
    );
    c.press('b');
    expect(c.value, isEmpty);
    expect(requests.single, ['b']);
    expect(highlights, ['b']);
    c.syncValue(['b']);
    c.replaceOptions(const [SelectOption('b', 'B'), SelectOption('a', 'A')]);
    expect(c.active, 'b');
    c.replaceOptions(const [SelectOption('a', 'A')]);
    expect(c.value, isEmpty);
    expect(highlights, ['b', 'a']);
  });

  test('manual shift range shrinks without losing unrelated selection', () {
    final c = ListboxController(items, multiple: true)
      ..press('e')
      ..press('a');
    c.handleKey('ArrowDown', shift: true);
    c.handleKey('ArrowDown', shift: true);
    expect(c.value, ['a', 'c', 'd', 'e']);
    c.handleKey('ArrowUp', shift: true);
    expect(c.value, ['a', 'c', 'e']);
    c.handleKey('a', modifier: true);
    expect(c.value, ['a', 'c', 'd', 'e']);
    c.handleKey('a', modifier: true);
    expect(c.value, isEmpty);
  });
  test('automatic selection and typeahead respect disabled items and veto', () {
    final c = ListboxController(
      items,
      onChange: (e) {
        if (e.value.contains('d')) e.cancel();
      },
    );
    c.handleKey('ArrowDown');
    expect(c.value, ['c']);
    c.handleKey('d');
    expect(c.active, 'd');
    expect(c.value, ['c']);
    c.handleKey('ArrowDown', modifier: true);
    expect(c.active, 'e');
    expect(c.value, ['c']);
  });
}
