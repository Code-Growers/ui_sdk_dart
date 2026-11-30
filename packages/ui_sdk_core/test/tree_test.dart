import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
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
}
