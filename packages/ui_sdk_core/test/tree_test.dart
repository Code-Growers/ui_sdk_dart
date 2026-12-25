import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'reveal waits for a controlled expansion and lands only on the latest requested item',
    () {
      final highlights = <(String, int)>[];
      var veto = true;
      final requests = <List<String>>[];
      final tree = TreeController(
        treeFromPaths(['a/nested/one', 'b/two']),
        controlledExpansion: true,
        automatic: true,
        onExpand: (event) {
          requests.add(event.value);
          if (veto) event.cancel();
        },
        onHighlight: (value, index) => highlights.add((value, index)),
      );
      expect(tree.reveal('a/nested/one'), false);
      expect(requests.single, ['a', 'a/nested']);
      tree.syncExpanded(requests.single);
      expect(highlights, isEmpty);
      tree.syncExpanded([]);
      veto = false;
      expect(tree.reveal('a/nested/one'), true);
      expect(tree.reveal('b/two'), true);
      expect(tree.focusRequest, 0);
      tree.syncExpanded(requests.last);
      // Both reveals ran in one tick, so the second keeps the first's branches.
      expect(highlights, [('b/two', 4)]);
      expect(tree.active, 'b/two');
      expect(tree.selected, isEmpty);
      expect(tree.reveal('b/two'), true);
      expect(tree.focusRequest, 2);
      expect(tree.reveal('missing'), false);
    },
  );

  test(
    'tree typeahead searches whole prefixes and gives Space back after 500 ms',
    () {
      final tree = TreeController([
        TreeItem('c', 'Current'),
        TreeItem('apple', 'Apple'),
        TreeItem('aa', ' Åarhus '),
        TreeItem('j', 'New Jersey'),
        TreeItem('y', 'New York'),
      ], checkable: true);
      for (final (ms, key, active) in [
        (0, 'a', 'apple'),
        (10, 'a', 'aa'),
        (20, 'a', 'apple'),
        (600, 'n', 'j'),
        (610, 'e', 'j'),
        (620, 'w', 'j'),
        (630, ' ', 'j'),
        (640, 'y', 'y'),
      ]) {
        expect(tree.key(key, elapsed: Duration(milliseconds: ms)), true);
        expect(tree.active, active);
      }
      expect(tree.checked, isEmpty);
      tree.key(' ', elapsed: const Duration(milliseconds: 1140));
      expect(tree.checked, ['y']);
    },
  );

  test(
    'recursive expansion preserves sibling branches, follows new children and honors vetoes',
    () {
      final changes = <TreeReason>[];
      var veto = true;
      final c = TreeController(
        treeFromPaths(['a/nested/leaf', 'b/nested/leaf']),
        expanded: ['b'],
        onExpand: (event) {
          changes.add(event.reason);
          if (veto) event.cancel();
        },
      );
      c.focus('a');
      expect(c.key('ArrowRight', alt: true), true);
      expect(c.expanded, ['b']);
      c.replaceItems(
        treeFromPaths(['a/new/leaf', 'a/nested/leaf', 'b/nested/leaf']),
      );
      expect(changes, [TreeReason.navigation]);
      veto = false;
      c.toggleBranch('a', recursive: true);
      expect(c.expanded, ['a', 'a/new', 'a/nested', 'b']);
      c.replaceItems(
        treeFromPaths(['a/new/leaf', 'a/late/leaf', 'b/nested/leaf']),
      );
      expect(c.expanded, ['a', 'a/new', 'a/late', 'b']);
      expect(changes.last, TreeReason.indicatorPress);
      expect(c.key('ArrowRight', alt: true, rtl: true), true);
      expect(c.expanded, ['b']);
      expect(c.active, 'a');
      c.replaceItems(treeFromPaths(['a/other/leaf', 'b/nested/leaf']));
      expect(c.expanded, ['b']);
    },
  );

  test(
    'late current follows the latest request and respects expansion ownership',
    () {
      final requests = <List<String>>[];
      final items = [
        TreeItem('first', 'First', children: [TreeItem('a', 'A')]),
        TreeItem('second', 'Second', children: [TreeItem('b', 'B')]),
      ];
      final tree = TreeController(
        [],
        current: 'a',
        controlledExpansion: true,
        onExpand: (event) => requests.add(event.value),
      );
      tree.setCurrent('b');
      tree.replaceItems(items);
      expect(requests, [
        ['second'],
      ]);
      expect(tree.expanded, isEmpty);
      tree.syncExpanded(requests.single);
      expect(tree.visible, contains('b'));
      tree.replaceItems([]);
      tree.setCurrent(null);
      tree.replaceItems(items);
      expect(tree.expanded, isEmpty);
      expect(requests, hasLength(1));
      final controlled = TreeController(
        items,
        current: 'a',
        controlledExpansion: true,
      );
      expect(controlled.expanded, isEmpty);
    },
  );

  test(
    'agent Tree list actions take one key and validate before writing',
    () async {
      final changes = <String>[];
      final tree = TreeController(
        [
          TreeItem('docs', 'Docs', children: [TreeItem('readme', 'Read me')]),
        ],
        mode: TreeMode.multiple,
        checkable: true,
        onExpand: (_) => changes.add('expand'),
        onSelect: (_) => changes.add('select'),
        onCheck: (_) => changes.add('check'),
      );
      final registry = ObservationRegistry();
      registry.attach('tree', label: 'Files', actions: tree.observationActions);
      Future<AgentStatus> write(String action, Object? input) async =>
          (await registry.act([
            AgentStep('Files', action, [input]),
          ])).status;
      expect(await write('setExpanded', 'Docs'), AgentStatus.completed);
      expect(await write('setValue', 'Read me'), AgentStatus.completed);
      expect(await write('setChecked', 'readme'), AgentStatus.completed);
      for (final action in ['setExpanded', 'setValue', 'setChecked']) {
        for (final invalid in [
          true,
          3,
          {'value': 'docs'},
          ['docs', false],
        ]) {
          expect(await write(action, invalid), AgentStatus.refused);
        }
      }
      expect(changes, ['expand', 'select', 'check']);
      expect(tree.expanded, ['docs']);
      expect(tree.selected, ['readme']);
      expect(tree.checkState('readme'), CheckState.checked);
    },
  );

  test(
    'agent Tree writes resolve unique known labels even inside collapsed branches',
    () async {
      final controller = TreeController([
        TreeItem(
          'folder',
          'Project',
          children: [TreeItem('readme', 'Read me')],
        ),
        TreeItem('duplicate-1', 'Repeated'),
        TreeItem('duplicate-2', 'Repeated'),
      ], checkable: true);
      final registry = ObservationRegistry();
      registry.attach(
        'tree',
        label: 'Files',
        actions: controller.observationActions,
      );
      Future<AgentStatus> act(String action, List<Object?> args) async =>
          (await registry.act([AgentStep('Files', action, args)])).status;

      expect(
        await act('setChecked', [
          ['READ ME'],
        ]),
        AgentStatus.completed,
      );
      expect(controller.expanded, isEmpty);
      expect(controller.checkState('readme'), CheckState.checked);
      expect(
        await act('setExpanded', [
          ['Project'],
        ]),
        AgentStatus.completed,
      );
      expect(controller.expanded, contains('folder'));
      expect(await act('expand', ['Project']), AgentStatus.completed);
      expect(
        await act('setChecked', [
          ['Read me'],
        ]),
        AgentStatus.completed,
      );
      expect(controller.checkState('readme'), CheckState.checked);
      expect(
        await act('setChecked', [
          ['Repeated'],
        ]),
        AgentStatus.refused,
      );
      expect(
        await act('setExpanded', [
          ['Read me'],
        ]),
        AgentStatus.refused,
      );
      expect(controller.checkState('readme'), CheckState.checked);
      expect(await act('collapse', ['Project']), AgentStatus.completed);
      expect(await act('collapse', ['Project']), AgentStatus.completed);
      expect(
        await act('setChecked', [
          ['readme'],
        ]),
        AgentStatus.completed,
      );
    },
  );

  final roots = [
    TreeItem(
      'a',
      'Alpha',
      children: [
        TreeItem('x', 'Example'),
        TreeItem('d', 'Disabled', disabled: true),
      ],
    ),
    TreeItem('b', 'Beta'),
  ];
  test('vetoes discard acknowledged tree selection, checks and expansion', () {
    late final TreeController c;
    var veto = true;
    c = TreeController(
      roots,
      checkable: true,
      mode: TreeMode.multiple,
      controlledChecks: true,
      controlledExpansion: true,
      controlledSelection: true,
      onCheck: (event) {
        c.syncChecked(event.value);
        if (veto) event.cancel();
      },
      onExpand: (event) {
        c.syncExpanded(event.value);
        if (veto) event.cancel();
      },
      onSelect: (event) {
        c.syncSelected(event.value);
        if (veto) event.cancel();
      },
    );
    expect(c.setSelected(['b']), false);
    expect(c.setExpanded(['a']), false);
    expect(c.toggleCheck('x'), false);
    expect(c.selected, isEmpty);
    expect(c.checked, isEmpty);
    expect(c.isExpanded('a'), false);
    veto = false;
    expect(c.setSelected(['b']), true);
    expect(c.setExpanded(['a']), true);
    expect(c.toggleCheck('x'), true);
    expect(c.selected, ['b']);
    expect(c.checked, ['x']);
    expect(c.isExpanded('a'), true);
  });
  test('only visible items participate in navigation and ranges', () {
    final tree = TreeController(
      roots,
      mode: TreeMode.multiple,
      focusableWhenDisabled: false,
    );
    tree.key('ArrowRight');
    tree.key('ArrowRight');
    expect(tree.active, 'x');
    tree.key('ArrowDown', shift: true);
    expect(tree.selected, ['x', 'b']);
    tree.focus('x');
    tree.setExpanded([]);
    expect(tree.active, 'a');
    tree.key('b');
    expect(tree.active, 'b');
    tree.focus('a');
    tree.key('ArrowLeft', rtl: true);
    expect(tree.isExpanded('a'), isTrue);
  });
  test('disabled leaves keep their state and canceled writes are atomic', () {
    final tree = TreeController(
      roots,
      checkable: true,
      onExpand: (change) => change.cancel(),
    );
    tree.toggleCheck('a');
    expect(tree.checked, ['x']);
    expect(tree.checkState('a'), CheckState.mixed);
    tree.toggleCheck('a');
    expect(tree.checked, isEmpty);
    expect(tree.toggleBranch('a'), isFalse);
    expect(tree.visible, ['a', 'b']);
  });
  test('each strategy reports the correct checked values', () {
    for (final strategy in TreeCheckStrategy.values) {
      final tree = TreeController(
        [
          TreeItem('p', 'Parent', children: [TreeItem('c', 'Child')]),
        ],
        strategy: strategy,
        checkable: true,
      );
      tree.toggleCheck('p');
      expect(tree.checked, switch (strategy) {
        TreeCheckStrategy.leaf => ['c'],
        TreeCheckStrategy.branch => ['p', 'c'],
        _ => ['p'],
      });
      expect(
        tree.checkState('c'),
        strategy == TreeCheckStrategy.independent
            ? CheckState.unchecked
            : CheckState.checked,
      );
    }
  });

  test('a very long path keeps its last segments in one level', () {
    final path = List.filled(50000, 'a').join('/');
    final c = TreeController(treeFromPaths([path, 'a/b']));
    var depth = 1;
    var node = c.roots.single;
    expect(node.children!.map((n) => n.value), ['a/a', 'a/b']);
    while (node.children != null) {
      node = node.children!.first;
      depth++;
    }
    expect(depth, 256);
    expect(node.value, path);
    expect(node.label, path.substring(255 * 2));
    c.dispose();
  });
}
