import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream tree.test.ts cases that the core
/// [TreeController] owns. Upstream drives a DOM stand-in; here keys go to
/// [TreeController.key] for the focused row, and presses to
/// [TreeController.press]. A lazy branch is one with an empty child list.
List<TreeItem> files() => [
  TreeItem(
    'src',
    'src',
    children: [
      TreeItem('index.ts', 'index.ts'),
      TreeItem(
        'lib',
        'lib',
        children: [
          TreeItem('util.ts', 'util.ts'),
          TreeItem('math.ts', 'math.ts'),
        ],
      ),
    ],
  ),
  TreeItem('docs', 'docs', children: [TreeItem('intro.md', 'intro.md')]),
  TreeItem('README.md', 'README.md'),
];

void main() {
  group('server markup', () {
    test('data gives every item its level and place among its siblings', () {
      final c = TreeController(files(), expanded: ['src']);
      final window = TreeWindow(c);
      addTearDown(window.dispose);
      final lib = window.rows.firstWhere((r) => r.item.value == 'lib');
      expect((lib.level, lib.position, lib.siblings), (2, 2, 2));
      expect(c.isExpanded('lib'), isFalse);
      expect(lib.item.branch, isTrue);
      final readme = window.rows.firstWhere((r) => r.item.value == 'README.md');
      expect((readme.item.branch, readme.position), (false, 3));
    });

    test(
      'the current item takes the stop, and its ancestors start expanded',
      () {
        final c = TreeController(
          files(),
          current: 'util.ts',
          mode: TreeMode.none,
        );
        expect(c.expanded, ['src', 'lib']);
        expect(c.active, 'util.ts');
        expect(c.current, 'util.ts');
        expect(c.selected, isEmpty);
      },
    );

    test(
      'a selected item hidden in a collapsed branch leaves the stop on the first item',
      () {
        final c = TreeController(files(), selected: ['util.ts']);
        expect(c.active, 'src');
      },
    );
  });

  group('selection', () {
    test("one item's value is a string, and many are a list", () {
      final single = <ValueChange<List<String>, TreeReason>>[];
      final one = TreeController(files(), onSelect: single.add);
      one.press('README.md');
      expect(single.last.value, ['README.md']);
      expect(single.last.reason, TreeReason.itemPress);
      expect(one.isSelected('README.md'), isTrue);

      final many = <ValueChange<List<String>, TreeReason>>[];
      final multi = TreeController(
        files(),
        mode: TreeMode.multiple,
        expandOnPress: false,
        onSelect: many.add,
      );
      multi.press('src');
      multi.press('README.md');
      expect(many.last.value, ['src', 'README.md']);
    });

    test(
      'Shift extends over the items that show, and Ctrl+A selects them all',
      () {
        final c = TreeController(
          files(),
          mode: TreeMode.multiple,
          expanded: ['src'],
        );
        c.focus('src');
        c.key('ArrowDown', shift: true);
        c.key('ArrowDown', shift: true);
        expect(c.selected, ['src', 'index.ts', 'lib']);
        c.key('a', modifier: true);
        expect(c.selected, ['src', 'index.ts', 'lib', 'docs', 'README.md']);
      },
    );

    test('with `activation: "automatic"`, focus selects', () {
      final c = TreeController(files(), automatic: true);
      c.focus('src');
      c.key('ArrowDown');
      expect(c.selected, ['docs']);
    });

    test(
      'with `activation: "automatic"`, Right into a branch, Left out of it and typing select too',
      () {
        final c = TreeController(files(), automatic: true, expanded: ['src']);
        c.focus('src');
        c.key('ArrowRight');
        expect(c.active, 'index.ts');
        expect(c.selected, ['index.ts']);
        c.key('ArrowLeft');
        expect(c.active, 'src');
        expect(c.selected, ['src']);
        c.key('R', shift: true);
        expect(c.active, 'README.md');
        expect(c.selected, ['README.md']);
      },
    );

    test(
      'with `activation: "automatic"`, collapsing a loading branch forgets the key press that stepped into it',
      () async {
        final done = Completer<Iterable<TreeItem>>();
        final c = TreeController(
          [TreeItem('remote', 'remote', children: const [])],
          automatic: true,
          loadChildren: (_, _) => done.future,
        );
        c.focus('remote');
        c.key('ArrowRight');
        c.key('ArrowRight');
        final before = c.selected;
        c.collapse('remote');
        c.expand('remote');
        done.complete([TreeItem('child', 'child')]);
        await pumpEventQueue();
        expect(c.selected, before);
      },
    );

    test(
      'with `activation: "automatic"`, the child of a loading branch keeps the '
      'key press that stepped into it',
      () async {
        final done = Completer<Iterable<TreeItem>>();
        final events = <Object?>[];
        final c = TreeController(
          [TreeItem('remote', 'remote', children: const [])],
          automatic: true,
          loadChildren: (_, _) => done.future,
          onSelect: (change) => events.add(change.event),
        );
        c.focus('remote');
        const right = (key: 'ArrowRight');
        c.key('ArrowRight', event: right);
        c.key('ArrowRight', event: right);
        done.complete([TreeItem('child', 'child')]);
        await pumpEventQueue();
        expect(c.selected, ['child']);
        expect(events.last, right);
      },
    );

    test('`mode: "none"` writes no aria-selected and selects nothing', () {
      final c = TreeController(files(), mode: TreeMode.none);
      c.press('README.md');
      expect(c.selected, isEmpty);
      expect(c.isSelected('README.md'), isFalse);
    });
  });

  group('keyboard', () {
    test('Right expands, then steps in; Left steps out, then collapses', () {
      final c = TreeController(files());
      c.focus('src');
      c.key('ArrowRight');
      expect(c.expanded, ['src']);
      expect(c.active, 'src');
      c.key('ArrowRight');
      expect(c.active, 'index.ts');
      c.key('ArrowLeft');
      expect(c.active, 'src');
      c.key('ArrowLeft');
      expect(c.expanded, isEmpty);
    });

    test("a key on a child never reaches its parent's handler", () {
      final actions = <String>[];
      final c = TreeController(
        files(),
        expanded: ['src'],
        onAction: actions.add,
      );
      c.focus('index.ts');
      c.key('Enter');
      expect(actions, ['index.ts']);
      c.press('index.ts');
      expect(actions, ['index.ts', 'index.ts']);
    });

    test('onAction hears how its item was chosen', () {
      final sources = <ChangeSource>[];
      final c = TreeController(
        files(),
        expanded: ['src'],
        onActionWithDetails: (_, details) => sources.add(details.source),
      );
      c.focus('index.ts');
      c.key('Enter');
      withChangeSource(ChangeSource.agent, () => c.press('index.ts'));
      expect(sources, [ChangeSource.programmatic, ChangeSource.agent]);
    });

    test(
      'Up and Down skip items in collapsed branches; Home and End reach the ends',
      () {
        final c = TreeController(files(), expanded: ['src']);
        c.focus('src');
        c.key('ArrowDown');
        c.key('ArrowDown');
        c.key('ArrowDown');
        expect(c.active, 'docs');
        c.key('End');
        expect(c.active, 'README.md');
        c.key('Home');
        expect(c.active, 'src');
      },
    );

    test(
      '`*` expands every sibling branch, and Alt+Right everything in one',
      () {
        final c = TreeController(files());
        c.focus('src');
        c.key('*');
        expect(c.expanded, ['src', 'docs']);
        c.collapseAll();
        c.key('ArrowRight', alt: true);
        expect(c.expanded, ['src', 'lib']);
        c.key('ArrowLeft', alt: true);
        expect(c.expanded, isEmpty);
      },
    );

    test("typeahead matches labels, never a branch's children", () {
      final c = TreeController(files(), expanded: ['src']);
      c.focus('src');
      c.key('r', elapsed: Duration.zero);
      expect(c.active, 'README.md');
      c.key('Home');
      c.key('u', elapsed: const Duration(seconds: 1));
      expect(c.active, 'src');
    });

    test('right to left swaps Left and Right', () {
      final c = TreeController(files());
      c.focus('src');
      c.key('ArrowLeft', rtl: true);
      expect(c.expanded, ['src']);
    });
  });

  group('checkboxes', () {
    test('a branch shows mixed while only some of it is checked', () {
      final c = TreeController(
        files(),
        checkable: true,
        mode: TreeMode.none,
        checked: ['util.ts'],
      );
      expect(c.checkState('lib'), CheckState.mixed);
      expect(c.checkState('util.ts'), CheckState.checked);
      expect(c.checkState('docs'), CheckState.unchecked);
    });

    test(
      "Space checks the focused item, and checking a branch checks what's in it",
      () {
        final changes = <ValueChange<List<String>, TreeReason>>[];
        final c = TreeController(
          files(),
          checkable: true,
          mode: TreeMode.none,
          onCheck: changes.add,
        );
        c.focus('src');
        c.key(' ');
        expect(changes.last.value, ['index.ts', 'util.ts', 'math.ts']);
        expect(c.checkState('lib'), CheckState.checked);
        expect(c.selected, isEmpty);
      },
    );

    test('disabled items keep their check', () {
      final c = TreeController(
        [
          TreeItem(
            'a',
            'A',
            children: [TreeItem('b', 'B', disabled: true), TreeItem('c', 'C')],
          ),
        ],
        checkable: true,
        mode: TreeMode.none,
      );
      c.toggleCheck('a');
      expect(c.checked, ['c']);
      expect(c.checkState('a'), CheckState.mixed);
    });
  });

  group('loading children', () {
    test('a branch with no children loads them, then expands', () async {
      final done = Completer<Iterable<TreeItem>>();
      final requested = <String>[];
      final c = TreeController(
        [TreeItem('remote', 'remote', children: const [])],
        loadChildren: (value, _) {
          requested.add(value);
          return done.future;
        },
      );
      c.press('remote');
      expect(requested, ['remote']);
      expect(c.loading('remote'), isTrue);
      expect(c.expanded, isEmpty);
      done.complete([TreeItem('child', 'child')]);
      await pumpEventQueue();
      expect(c.expanded, ['remote']);
      expect(c.loading('remote'), isFalse);
    });

    test(
      'a failed load marks the branch, and the next expand tries again',
      () async {
        var calls = 0;
        final c = TreeController(
          [TreeItem('remote', 'remote', children: const [])],
          loadChildren: (_, _) async {
            if (calls++ == 0) throw StateError('offline');
            return [TreeItem('child', 'child')];
          },
        );
        c.expand('remote');
        await pumpEventQueue();
        expect(c.loadError('remote'), isA<StateError>());
        expect(c.expanded, isEmpty);
        c.expand('remote');
        await pumpEventQueue();
        expect(calls, 2);
        expect(c.expanded, ['remote']);
        expect(c.loadError('remote'), isNull);
      },
    );
  });

  group('controller', () {
    test('expands, collapses, reveals and focuses from outside', () {
      final c = TreeController(files());
      c.expandAll();
      expect(c.expanded, ['src', 'lib', 'docs']);
      c.collapseAll();
      c.reveal('math.ts');
      expect(c.expanded, ['src', 'lib']);
      expect(c.active, 'math.ts');
      c.collapse('src');
      expect(c.isExpanded('src'), isFalse);
    });
  });
}
