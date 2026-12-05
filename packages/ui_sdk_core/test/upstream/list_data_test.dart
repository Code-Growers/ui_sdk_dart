// Ported from upstream packages/core/test/listbox.test.ts: the cases over
// list data with separators, and navigation with and without skipDisabled.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

const separator = ListSeparator<void>();
const fruits = <ListEntry<void>>[
  ListItem('apple', 'Apple'),
  ListItem('banana', 'Banana', keywords: ['yellow']),
  separator,
  ListGroup('Berries', [
    ListItem('blueberry', 'Blueberry'),
    ListItem('cherry', 'Cherry', disabled: true),
  ]),
  ListItem('Éclair', 'Éclair'),
];

List<String> keys(List<ListEntry<void>> data) => [
  for (final entry in data)
    switch (entry) {
      ListItem(:final key) => key,
      ListSeparator() => '|',
      ListGroup(:final label, :final items) =>
        '$label(${items.map((i) => i.key).join(',')})',
    },
];

ListItem<void> item(String key, {bool disabled = false}) =>
    ListItem(key, key, disabled: disabled);

void main() {
  group('filtering', () {
    test('separators stay only between kept entries', () {
      final result = filterListData(fruits, 'a', mode: ListFilterMode.contains);
      expect(result.last, isNot(isA<ListSeparator<void>>()));
      expect(result.first, isNot(isA<ListSeparator<void>>()));
      // The separator waits for the next kept entry, so it stays here.
      expect(keys(result), ['apple', 'banana', '|', 'Éclair']);
      expect(keys(filterListData(fruits, 'e', mode: ListFilterMode.contains)), [
        'apple',
        // Banana matches through its keyword "yellow".
        'banana',
        '|',
        'Berries(blueberry,cherry)',
        'Éclair',
      ]);
    });

    test(
      'a separator whose entries after it were all filtered out goes too',
      () {
        final fruit = <ListEntry<void>>[
          item('Apple'),
          separator,
          item('Banana'),
          separator,
          item('Cherry'),
        ];
        expect(
          keys(filterListData(fruit, 'apple', mode: ListFilterMode.contains)),
          ['Apple'],
        );
        final doubled = <ListEntry<void>>[
          separator,
          item('Apple'),
          separator,
          separator,
          item('Avocado'),
        ];
        expect(
          keys(filterListData(doubled, 'a', mode: ListFilterMode.contains)),
          ['Apple', '|', 'Avocado'],
        );
      },
    );

    test("flattening keeps order and each item's group", () {
      final flat = flattenListData(fruits);
      expect(flat.map((e) => e.item.key), [
        'apple',
        'banana',
        'blueberry',
        'cherry',
        'Éclair',
      ]);
      expect(flat[2].group, same(flat[3].group));
      expect(flat[3].item.disabled, isTrue);
    });

    test('textMatches folds case and accents, and an empty query matches', () {
      expect(textMatches('Éclair', 'ecl', ListFilterMode.startsWith), isTrue);
      expect(textMatches('Éclair', 'lair', ListFilterMode.startsWith), isFalse);
      expect(textMatches('Éclair', '  ', ListFilterMode.startsWith), isTrue);
    });
  });

  group('navigation over data', () {
    ListNavigator<void> make({
      bool loop = true,
      String query = '',
      bool skipDisabled = false,
    }) => ListNavigator(
      data: () => fruits,
      query: () => query,
      loop: () => loop,
      skipDisabled: skipDisabled,
    );

    test('moves through every item, disabled ones included, and wraps, without '
        'skipDisabled', () {
      final list = make();
      list.move(1);
      expect(list.highlighted, 'apple');
      list.move(0, last: true);
      expect(list.highlighted, 'Éclair');
      list.move(1);
      expect(list.highlighted, 'apple');
      list.move(-1);
      list.move(-1);
      expect(list.highlighted, 'cherry');
    });

    test('stops at the ends without loop', () {
      final list = make(loop: false)..move(0, last: true);
      list.move(1);
      expect(list.highlighted, 'Éclair');
    });

    test('with skipDisabled, steps pass over disabled items', () {
      final list = make(skipDisabled: true)..move(0, last: true);
      list.move(-1);
      expect(list.highlighted, 'blueberry');
      list.move(1);
      expect(list.highlighted, 'Éclair');
    });

    test('with skipDisabled, a step from a disabled item counts from where it '
        'sits', () {
      final list = make(loop: false, skipDisabled: true);
      list.highlighted = 'cherry';
      list.move(-1);
      expect(list.highlighted, 'blueberry');
      list.highlighted = 'cherry';
      list.move(1);
      expect(list.highlighted, 'Éclair');
    });

    test('with skipDisabled and no loop, a step past the end from a disabled '
        'item stays on it', () {
      final list = ListNavigator<void>(
        data: () => [
          item('a', disabled: true),
          item('b'),
          item('c'),
          item('d', disabled: true),
        ],
        loop: () => false,
        skipDisabled: true,
      );
      list.highlighted = 'd';
      list.move(1);
      expect(list.highlighted, 'd');
      list.move(10);
      expect(list.highlighted, 'd');
      list.move(-1);
      expect(list.highlighted, 'c');
      list.highlighted = 'a';
      list.move(-1);
      expect(list.highlighted, 'a');
      list.move(-10);
      expect(list.highlighted, 'a');
    });

    test('with skipDisabled and nothing enabled, steps land nowhere', () {
      final list = ListNavigator<void>(
        data: () => [item('a', disabled: true), item('b', disabled: true)],
        skipDisabled: true,
      );
      list.move(1);
      list.move(0, last: true);
      expect(list.highlighted, isNull);
    });

    test('typeahead skips disabled items', () {
      final list = make();
      expect(list.search('c', null), isNull);
      list.resetTyping();
      expect(list.search('b', 'banana')?.key, 'blueberry');
    });

    test('typeahead from a disabled item finds the next match after it', () {
      final list = ListNavigator<void>(
        data: () => const [
          ListItem('apple', 'Apple'),
          ListItem('avocado', 'Avocado', disabled: true),
          ListItem('banana', 'Banana'),
          ListItem('apricot', 'Apricot'),
        ],
      );
      expect(list.search('a', 'avocado')?.key, 'apricot');
    });

    test('moves only through items that match the query', () {
      final list = make(query: 'berry')..move(0, first: true);
      expect(list.highlighted, 'blueberry');
      expect(list.items, hasLength(1));
    });
  });
}
