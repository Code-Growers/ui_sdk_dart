import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream tree-collection.test.ts cases. Upstream builds
/// its collection from flat parent-keyed nodes; Dart trees take nested
/// [TreeItem] data, so the same shape is written nested here.
void main() {
  List<TreeItem> nodes() => [
    TreeItem(
      'src',
      'src',
      children: [
        TreeItem('src/a.ts', 'a.ts'),
        TreeItem(
          'src/lib',
          'lib',
          children: [TreeItem('src/lib/b.ts', 'b.ts')],
        ),
      ],
    ),
    TreeItem('README.md', 'README.md'),
    TreeItem('docs', 'docs', children: []),
  ];

  group('createTreeCollection', () {
    test('knows parents, children, levels and positions', () {
      final instance = treePrimitive.create(
        SdkTreeOptions.declarative(id: 't', items: nodes()),
      );
      addTearDown(instance.dispose);
      final c = instance.api.controller;
      expect(c.roots.map((i) => i.value), ['src', 'README.md', 'docs']);
      expect(c.item('src').children!.map((i) => i.value), [
        'src/a.ts',
        'src/lib',
      ]);
      final item = instance.parts.item.resolve;
      expect(item('src/lib/b.ts').level, 3);
      expect((item('src/lib').position, item('src/lib').siblings), (2, 2));
      expect((item('docs').position, item('docs').siblings), (3, 3));
      // Revealing a row opens exactly its ancestors.
      c.reveal('src/lib/b.ts');
      expect(c.expanded, ['src', 'src/lib']);
      expect(c.observationItems().map((i) => i.value), [
        'src',
        'src/a.ts',
        'src/lib',
        'src/lib/b.ts',
        'README.md',
        'docs',
      ]);
    });

    test('a node listed as a branch is one before its children are known', () {
      final c = TreeController(nodes());
      expect(c.item('docs').branch, isTrue);
      expect(c.item('src').branch, isTrue);
      expect(c.item('README.md').branch, isFalse);
    });

    test(
      'only expanded branches show their children, and the answer is kept for the same list',
      () {
        final c = TreeController(nodes(), expanded: ['src']);
        expect(c.visible, ['src', 'src/a.ts', 'src/lib', 'README.md', 'docs']);
        // A branch under a collapsed one stays hidden, even when it's expanded.
        c.setExpanded(['src/lib']);
        expect(c.visible, ['src', 'README.md', 'docs']);
        c.setExpanded(['src', 'src/lib']);
        expect(c.visible, contains('src/lib/b.ts'));
      },
    );

    test('unknown keys answer without throwing', () {
      final c = TreeController(nodes());
      expect(c.containsItem('nope'), isFalse);
      expect(c.isExpanded('nope'), isFalse);
      expect(c.isSelected('nope'), isFalse);
      expect(c.checkState('nope'), CheckState.unchecked);
      expect(c.expand('nope'), isFalse);
      expect(c.collapse('nope'), isFalse);
      expect(c.toggleBranch('nope'), isFalse);
      expect(c.revealBranch('nope'), isFalse);
      expect(c.reveal('nope'), isFalse);
    });
  });

  group('tree data', () {
    List<TreeItem> items() => [
      TreeItem('a', 'A', children: [TreeItem('a1', 'A1')]),
      TreeItem('b', 'B', children: []),
      TreeItem('c', 'C'),
    ];

    test('lists data as nodes, with an empty children list as a branch', () {
      final c = TreeController(items());
      expect(c.observationItems().map((i) => i.value), ['a', 'a1', 'b', 'c']);
      expect(c.item('b').branch, isTrue);
      expect(c.item('c').branch, isFalse);
    });

    test(
      'lists the rows that show with their levels, for a flat rendering',
      () {
        final c = TreeController(items(), expanded: ['a']);
        final window = TreeWindow(c);
        addTearDown(window.dispose);
        String? parent(String v) =>
            c.roots.any((r) => r.value == v) ? null : 'a';
        expect(
          [
            for (final (i, row) in window.rows.indexed)
              [row.item.value, parent(row.item.value), row.level, i],
          ],
          [
            ['a', null, 1, 0],
            ['a1', 'a', 2, 1],
            ['b', null, 1, 2],
            ['c', null, 1, 3],
          ],
        );
      },
    );
  });

  group('treeFromPaths', () {
    test('builds folders first, with full paths as values', () {
      final items = treeFromPaths([
        'README.md',
        'src/index.ts',
        'src/lib/util.ts',
        'docs/',
        'src/app.ts',
      ]);
      expect(items.map((i) => i.value), ['src', 'docs', 'README.md']);
      final src = items[0];
      expect(src.label, 'src');
      expect(src.children!.map((i) => i.value), [
        'src/lib',
        'src/index.ts',
        'src/app.ts',
      ]);
      final util = src.children![0].children!.single;
      expect(
        (util.value, util.label, util.children),
        ('src/lib/util.ts', 'util.ts', null),
      );
      expect((items[1].value, items[1].label), ('docs', 'docs'));
      expect(items[1].children, isEmpty);
    });

    test('a path listed twice is one item', () {
      final items = treeFromPaths(['a.ts', 'a.ts']);
      expect(items.map((i) => (i.value, i.label, i.children)), [
        ('a.ts', 'a.ts', null),
      ]);
    });
  });
}
