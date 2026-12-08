import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'a grabbed group skips disabled members, moves together and commits once',
    () {
      final changes = <ReorderChange>[];
      final c = ReorderController(
        initial: ['a', 'b', 'c', 'd', 'e', 'f'],
        group: (_) => ['b', 'c', 'e'],
        disabled: (v) => v == 'c',
        onChange: changes.add,
      );
      expect(c.grab('c'), false);
      expect(c.handleKey('e', ' '), true);
      expect(c.order, ['a', 'c', 'd', 'b', 'e', 'f']);
      expect(
        c.message!.describe('Echo'),
        'Picked up 2 items, position 5 of 6.',
      );
      expect(c.value, ['a', 'b', 'c', 'd', 'e', 'f']);
      c.handleKey('e', 'ArrowDown');
      expect(changes, isEmpty);
      final raw = Object();
      withChangeSource(
        ChangeSource.keyboard,
        () => c.handleKey('e', 'Enter', input: ActionInput(event: raw)),
      );
      expect(changes.single.details.source, ChangeSource.keyboard);
      expect(changes.single.details.input.event, same(raw));
      expect(changes.single.reason, ReorderReason.moveKey);
      expect(c.value, ['a', 'c', 'd', 'f', 'b', 'e']);
      expect(c.draft, isNull);
      expect(c.move('e', 5), false);
      expect(c.move('e', 0), true);
      expect(changes.last.reason, ReorderReason.imperative);
    },
  );

  test(
    'controlled drops retain the preview until acknowledgment, veto or timeout',
    () async {
      var veto = false;
      late ReorderController c;
      c = ReorderController(
        initial: ['a', 'b', 'c'],
        controlled: true,
        onChange: (e) {
          if (veto) {
            c.syncOrder(e.value);
            e.cancel();
          }
        },
      );
      c.grab('a');
      c.moveTo(2);
      expect(c.drop(), true);
      expect(c.value, ['a', 'b', 'c']);
      expect(c.order, ['b', 'c', 'a']);
      c.syncOrder(['b', 'a']);
      expect(c.draft, isNull);
      c.grab('b');
      c.moveTo(1);
      c.drop();
      await Future<void>.delayed(Duration.zero);
      expect(c.draft, isNull);
      expect(c.order, ['a', 'b']);
      await Future<void>.delayed(const Duration(seconds: 1));
      expect(c.order, ['b', 'a']);
      veto = true;
      c.grab('b');
      c.moveTo(1);
      expect(c.drop(), false);
      expect(c.message!.type, ReorderEvent.cancel);
      expect(c.order, ['b', 'a']);
    },
  );

  test('a second drop starts from the preview while the first saves', () {
    final writes = <List<String>>[];
    final previews = <List<String>>[];
    late ReorderController c;
    c = ReorderController(
      initial: ['a', 'b', 'c'],
      controlled: true,
      onChange: (change) => writes.add(change.value),
      step: (commit) {
        commit();
        previews.add(c.order);
      },
    );
    addTearDown(c.dispose);

    c.grab('a');
    c.moveTo(2);
    expect(c.drop(), true);
    expect(c.draft, isNull);
    c.grab('b');
    c.moveTo(1);
    expect(c.drop(), true);
    expect(c.order, ['c', 'b', 'a']);

    expect(writes, [
      ['b', 'c', 'a'],
      ['c', 'b', 'a'],
    ]);
    c.syncOrder(writes.first);
    expect(c.order, writes.last);
    c.syncOrder(writes.last);
    expect(c.value, writes.last);
    expect(previews, [
      ['a', 'b', 'c'],
      ['b', 'c', 'a'],
      ['b', 'c', 'a'],
      ['b', 'c', 'a'],
      ['c', 'b', 'a'],
      ['c', 'b', 'a'],
    ]);
  });

  test('owner changes rebase a held block in the new source order', () {
    final c = ReorderController(
      initial: ['a', 'b', 'c', 'd'],
      group: (_) => ['a', 'b'],
    );
    c.grab('a', pointer: true);
    c.moveTo(1);
    c.syncOrder(['b', 'a', 'c', 'd', 'e']);
    expect(c.order, ['c', 'b', 'a', 'd', 'e']);
    c.syncOrder(['a', 'c', 'd', 'e']);
    expect(c.order, ['c', 'a', 'd', 'e']);
    c.drop();
    expect(c.value, ['c', 'a', 'd', 'e']);
    c.grab('a');
    c.syncOrder(['d', 'e', 'c', 'a']);
    expect(c.order, c.value);
    c.syncOrder(['d', 'e', 'c']);
    expect(c.draft, isNull);
    expect(c.drop(), false);
  });

  test(
    'grid and RTL keyboard moves preserve the draft at row limits and Tab cancels',
    () {
      final c = ReorderController(
        initial: ['a', 'b', 'c', 'd', 'e', 'f'],
        orientation: ReorderOrientation.grid,
      );
      bool key(String k) => c.handleKey('a', k, columns: 3, rtl: true);
      expect(key('ArrowDown'), false);
      key(' ');
      key('ArrowDown');
      key('ArrowDown');
      expect(c.order, ['b', 'c', 'd', 'a', 'e', 'f']);
      key('ArrowLeft');
      key('ArrowUp');
      expect(c.order, ['b', 'a', 'c', 'd', 'e', 'f']);
      expect(key('q'), true);
      key('End');
      expect(c.order.last, 'a');
      key('Home');
      expect(c.order.first, 'a');
      expect(key('Tab'), false);
      expect(c.message!.type, ReorderEvent.cancel);
      expect(c.draft, isNull);
    },
  );

  test(
    'pointer geometry counts crossed middles and rows in their physical order',
    () {
      final boxes = <CanvasRect>[
        (left: 0, top: 0, right: 10, bottom: 10),
        (left: 10, top: 0.5, right: 20, bottom: 10.5),
        (left: 0, top: 10, right: 10, bottom: 20),
      ];
      expect(reorderGridColumns(boxes), 2);
      expect(
        reorderDropIndex(boxes, (x: 1, y: 15), ReorderOrientation.grid),
        2,
      );
      expect(
        reorderDropIndex(boxes, (x: 6, y: 15), ReorderOrientation.grid),
        3,
      );
      expect(
        reorderDropIndex(
          boxes.take(2),
          (x: 15, y: 1),
          ReorderOrientation.horizontal,
          rtl: true,
        ),
        0,
      );
      expect(
        reorderDropIndex(
          boxes.take(2),
          (x: 14, y: 1),
          ReorderOrientation.horizontal,
          rtl: true,
        ),
        1,
      );
    },
  );
}
