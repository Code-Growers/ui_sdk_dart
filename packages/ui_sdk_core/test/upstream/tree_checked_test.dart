import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream tree-checked.test.ts cases. Upstream refuses
/// items through a `checkable` callback; Dart refuses disabled items.
void main() {
  // fruit: apple, berries (straw, blue), lemon. veg: carrot. nuts loads later.
  List<TreeItem> items({Set<String> refused = const {}}) {
    TreeItem item(String v, [List<TreeItem>? children]) =>
        TreeItem(v, v, children: children, disabled: refused.contains(v));
    return [
      item('fruit', [
        item('apple'),
        item('berries', [item('straw'), item('blue')]),
        item('lemon'),
      ]),
      item('veg', [item('carrot')]),
      item('nuts', []),
    ];
  }

  TreeController tree(
    Iterable<String> checked, {
    TreeCheckStrategy strategy = TreeCheckStrategy.leaf,
    Set<String> refused = const {},
  }) => TreeController(
    items(refused: refused),
    checkable: true,
    mode: TreeMode.none,
    strategy: strategy,
    checked: checked,
  );

  List<String> toggle(
    Iterable<String> checked,
    String key, {
    TreeCheckStrategy strategy = TreeCheckStrategy.leaf,
    Set<String> refused = const {},
  }) {
    final c = tree(checked, strategy: strategy, refused: refused);
    c.toggleCheck(key);
    return c.checked;
  }

  group('treeCheckedStates', () {
    test(
      'a branch is checked when all its leaves are, and mixed when some are',
      () {
        final c = tree(['straw', 'blue', 'apple']);
        expect(c.checkState('berries'), CheckState.checked);
        expect(c.checkState('fruit'), CheckState.mixed);
        expect(c.checkState('lemon'), CheckState.unchecked);
        expect(c.checkState('veg'), CheckState.unchecked);
      },
    );

    test('a branch in the value stands for everything in it', () {
      final c = tree(['fruit']);
      for (final key in [
        'fruit',
        'apple',
        'berries',
        'straw',
        'blue',
        'lemon',
      ]) {
        expect(c.checkState(key), CheckState.checked, reason: key);
      }
    });

    test('independent checks never cascade', () {
      final c = tree(['fruit'], strategy: TreeCheckStrategy.independent);
      expect(c.checkState('fruit'), CheckState.checked);
      expect(c.checkState('apple'), CheckState.unchecked);
    });

    test("a branch whose children haven't loaded checks like a leaf", () {
      expect(tree(['nuts']).checkState('nuts'), CheckState.checked);
    });
  });

  group('toggleTreeChecked', () {
    test(
      'checking a branch checks everything in it, reported per strategy',
      () {
        expect(toggle([], 'berries'), ['straw', 'blue']);
        expect(toggle([], 'berries', strategy: TreeCheckStrategy.branch), [
          'berries',
          'straw',
          'blue',
        ]);
        expect(toggle([], 'berries', strategy: TreeCheckStrategy.trunk), [
          'berries',
        ]);
        // Checking the last leaf makes the whole branch the trunk.
        expect(
          toggle(
            ['apple', 'berries'],
            'lemon',
            strategy: TreeCheckStrategy.trunk,
          ),
          ['fruit'],
        );
      },
    );

    test(
      'pressing a mixed branch checks everything in it, and a checked one unchecks it',
      () {
        expect(toggle(['apple', 'carrot'], 'fruit'), [
          'apple',
          'straw',
          'blue',
          'lemon',
          'carrot',
        ]);
        expect(toggle(['fruit'], 'fruit'), isEmpty);
      },
    );

    test("refused items keep their state and shield what's under them", () {
      const refused = {'berries', 'lemon'};
      expect(toggle(['lemon'], 'fruit', refused: refused), ['apple', 'lemon']);
      expect(toggle([], 'berries', refused: refused), isEmpty);
    });

    test(
      'a branch held mixed by a refused leaf still unchecks what it can',
      () {
        final c = tree([], refused: {'lemon'});
        c.toggleCheck('fruit');
        expect(c.checked, ['apple', 'straw', 'blue']);
        expect(c.checkState('fruit'), CheckState.mixed);
        c.toggleCheck('fruit');
        expect(c.checked, isEmpty);
      },
    );

    test('independent checks toggle one item', () {
      expect(
        toggle(['fruit'], 'apple', strategy: TreeCheckStrategy.independent),
        ['fruit', 'apple'],
      );
      expect(
        toggle(
          ['fruit', 'apple'],
          'fruit',
          strategy: TreeCheckStrategy.independent,
        ),
        ['apple'],
      );
    });
  });
}
