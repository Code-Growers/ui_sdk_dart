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
  test(
    'listbox typing prefers a literal repeated prefix and falls back to activation on an unmatched space',
    () {
      final list = ListboxController(const [
        SelectOption('x', 'Start'),
        SelectOption('a', 'Almond'),
        SelectOption('aa', ' Åarhus '),
      ], automatic: false);
      bool key(String value, int ms) =>
          list.handleKey(value, elapsed: Duration(milliseconds: ms));
      expect(key('a', 0), true);
      expect(list.active, 'a');
      expect(key('a', 100), true);
      expect(list.active, 'aa');
      expect(list.value, isEmpty);
      expect(key(' ', 200), true);
      expect(list.value, ['aa']);
      expect(key('a', 800), true);
      expect(list.active, 'a');
    },
  );

  test(
    'listbox and select resolve a whole selection by keys and unique labels',
    () async {
      const choices = [
        SelectOption('a', 'Café'),
        SelectOption('b', 'Same'),
        SelectOption('c', 'Same'),
        SelectOption('d', 'a'),
        SelectOption('e', 'Locked', disabled: true),
      ];
      final list = ListboxController(choices, multiple: true);
      final select = SelectController(choices, multiple: true);
      for (final (actions, read) in [
        (list.observationActions(), () => list.value),
        (select.observationActions(), () => select.selectedValues),
      ]) {
        Future<bool> set(Object? input) async =>
            await actions['setValue']!([input]);
        expect(await set('a'), isTrue);
        expect(read(), ['a']);
        expect(await set(['cafe', 'b']), isTrue);
        expect(read(), ['a', 'b']);
        for (final bad in [
          ['d', 'Sáme'],
          ['d', 'Missing'],
          ['d', 'Locked'],
          ['a', 'café'],
          [true],
        ]) {
          expect(await set(bad), isFalse);
          expect(read(), ['a', 'b']);
        }
        expect(await set([]), isTrue);
        expect(read(), isEmpty);
      }
    },
  );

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
