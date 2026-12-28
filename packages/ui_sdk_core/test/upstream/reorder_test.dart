import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream reorder.test.ts cases that do not need a DOM.
/// Upstream drives `createReorder` through keydown events; Dart drives the
/// same contract through `ReorderController.handleKey`.
void main() {
  const four = ['a', 'b', 'c', 'd'];
  const six = ['a', 'b', 'c', 'd', 'e', 'f'];

  group('createReorder with the keyboard', () {
    test(
      'Space picks an item up, arrows move it, and Space drops it in one change',
      () {
        final changes = <ReorderChange>[];
        final c = ReorderController(initial: four, onChange: changes.add);
        expect(c.handleKey('b', ' '), isTrue);
        expect(c.draft?.key, 'b');
        expect(c.draft?.pointer, isFalse);
        c.handleKey('b', 'ArrowDown');
        c.handleKey('b', 'ArrowDown');
        expect(c.order, ['a', 'c', 'd', 'b']);
        expect(changes, isEmpty);
        c.handleKey('b', ' ');
        expect(changes, hasLength(1));
        expect(changes.single.value, ['a', 'c', 'd', 'b']);
        expect(changes.single.reason, ReorderReason.moveKey);
        expect(c.value, ['a', 'c', 'd', 'b']);
        expect(c.draft, isNull);
      },
    );

    test('Home and End move the item to either end, and arrows stop there', () {
      final c = ReorderController(initial: four);
      c.handleKey('c', ' ');
      c.handleKey('c', 'Home');
      expect(c.order, ['c', 'a', 'b', 'd']);
      c.handleKey('c', 'ArrowUp');
      expect(c.order, ['c', 'a', 'b', 'd']);
      c.handleKey('c', 'End');
      expect(c.order, ['a', 'b', 'd', 'c']);
      c.handleKey('c', 'ArrowDown');
      expect(c.order, ['a', 'b', 'd', 'c']);
    });

    test('Escape puts the item back and changes nothing', () {
      final changes = <ReorderChange>[];
      final c = ReorderController(initial: four, onChange: changes.add);
      c.handleKey('a', ' ');
      c.handleKey('a', 'ArrowDown');
      expect(c.handleKey('a', 'Escape'), isTrue);
      expect(c.order, four);
      expect(c.draft, isNull);
      expect(changes, isEmpty);
    });

    test('arrows move focus between items until one is picked up', () {
      final c = ReorderController(initial: four);
      expect(c.focusTarget('a', 'ArrowDown'), 'b');
      expect(c.draft, isNull);
    });

    test(
      'other keys are swallowed while an item is up, so focus stays on it',
      () {
        final c = ReorderController(initial: four);
        c.handleKey('a', ' ');
        expect(c.handleKey('a', 'ArrowRight'), isTrue);
        expect(
          c.handleKey(
            'a',
            'ArrowDown',
            input: const ActionInput(control: true),
          ),
          isTrue,
        );
        expect(c.order, four);
        expect(c.draft?.key, 'a');
      },
    );

    test(
      'horizontal lists move with Left and Right, swapped right to left',
      () {
        final c = ReorderController(
          initial: four,
          orientation: ReorderOrientation.horizontal,
        );
        c.handleKey('a', ' ', rtl: true);
        c.handleKey('a', 'ArrowLeft', rtl: true);
        expect(c.order, ['b', 'a', 'c', 'd']);
      },
    );

    test("a disabled item can't be picked up, but others move past it", () {
      final c = ReorderController(
        initial: ['a', 'b', 'c'],
        disabled: (key) => key == 'b',
      );
      expect(c.handleKey('b', ' '), isFalse);
      expect(c.draft, isNull);
      c.handleKey('a', ' ');
      c.handleKey('a', 'ArrowDown');
      c.handleKey('a', ' ');
      expect(c.order, ['b', 'a', 'c']);
    });

    test('an item enabled after it binds can be picked up', () {
      final disabled = {'b'};
      final c = ReorderController(
        initial: ['a', 'b', 'c'],
        disabled: disabled.contains,
      );
      expect(c.handleKey('b', ' '), isFalse);
      disabled.clear();
      expect(c.handleKey('b', ' '), isTrue);
      expect(c.draft?.key, 'b');
    });

    test('a canceled change puts the item back', () {
      final c = ReorderController(initial: four, onChange: (e) => e.cancel());
      c.handleKey('a', ' ');
      c.handleKey('a', 'ArrowDown');
      c.handleKey('a', ' ');
      expect(c.value, four);
      expect(c.draft, isNull);
      expect(c.order, four);
    });

    test(
      'a controlled list shows the dropped order until its new value arrives, without the old one between',
      () async {
        late ReorderController c;
        c = ReorderController(
          initial: four,
          controlled: true,
          onChange: (e) => scheduleMicrotask(() => c.syncOrder(e.value)),
        );
        c.handleKey('a', ' ');
        c.handleKey('a', 'ArrowDown');
        final rendered = <List<String>>[];
        c.addListener(() => rendered.add(c.order));
        c.handleKey('a', ' ');
        await pumpEventQueue();
        expect(c.value, ['b', 'a', 'c', 'd']);
        expect(c.draft, isNull);
        expect(rendered, isNotEmpty);
        expect(rendered.every((order) => order.first == 'b'), isTrue);
      },
    );

    test(
      'a controlled list whose new value also drops an item lets go of the dropped one',
      () async {
        late ReorderController c;
        c = ReorderController(
          initial: four,
          controlled: true,
          onChange: (e) => scheduleMicrotask(
            () => c.syncOrder(e.value.where((key) => key != 'd')),
          ),
        );
        c.handleKey('a', ' ');
        c.handleKey('a', 'ArrowDown');
        c.handleKey('a', ' ');
        await pumpEventQueue();
        expect(c.draft, isNull);
        expect(c.order, ['b', 'a', 'c']);
      },
    );
  });

  group('the pure pieces', () {
    CanvasRect row(double top) =>
        (left: 0, top: top, right: 100, bottom: top + 40);

    test(
      'dropIndex counts the middles the pointer has passed, backwards right to left',
      () {
        // Middles at 20, 60 and 100.
        final rows = [row(0), row(40), row(80)];
        expect(
          reorderDropIndex(rows, (x: 0, y: 70), ReorderOrientation.vertical),
          2,
        );
        expect(
          reorderDropIndex(rows, (x: 0, y: 0), ReorderOrientation.vertical),
          0,
        );
        // Right to left, middles at 300, 200 and 100 in list order.
        final tiles = <CanvasRect>[
          (left: 250, top: 0, right: 350, bottom: 40),
          (left: 150, top: 0, right: 250, bottom: 40),
          (left: 50, top: 0, right: 150, bottom: 40),
        ];
        expect(
          reorderDropIndex(
            tiles,
            (x: 150, y: 0),
            ReorderOrientation.horizontal,
            rtl: true,
          ),
          2,
        );
      },
    );

    test('movedTo returns the same array when the item is already there', () {
      final c = ReorderController(initial: ['a', 'b', 'c']);
      expect(c.move('a', 0), isFalse);
      expect(c.move('a', 5), isTrue);
      expect(c.value, ['b', 'c', 'a']);
    });

    test('movedTo moves several keys as one block in list order', () {
      List<String> moved(List<String> order, List<String> keys, int index) {
        final c = ReorderController(initial: order, group: (_) => keys);
        c.grab(keys.first);
        c.moveTo(index);
        return c.order;
      }

      final order = ['a', 'b', 'c', 'd', 'e'];
      expect(moved(order, ['d', 'b'], 0), ['b', 'd', 'a', 'c', 'e']);
      expect(moved(order, ['a', 'c'], 3), ['b', 'd', 'e', 'a', 'c']);
      expect(moved(['a', 'b', 'c'], ['b', 'c'], 1), ['a', 'b', 'c']);
    });

    test(
      'gridDropIndex goes after rows above the pointer and the passed middles on its row',
      () {
        // Two rows of three 100 by 40 tiles.
        final rects = <CanvasRect>[
          for (var i = 0; i < 6; i++)
            (
              left: (i % 3) * 100,
              top: (i ~/ 3) * 40,
              right: (i % 3) * 100 + 100,
              bottom: (i ~/ 3) * 40 + 40,
            ),
        ];
        int at(double x, double y, {bool rtl = false}) => reorderDropIndex(
          rects,
          (x: x, y: y),
          ReorderOrientation.grid,
          rtl: rtl,
        );
        expect(at(10, 10), 0);
        expect(at(160, 10), 2);
        expect(at(10, 50), 3);
        expect(at(290, 70), 6);
        expect(at(0, 200), 6);
        expect(at(140, 10, rtl: true), 2);
      },
    );

    test('columnsOf counts the items on the first row', () {
      List<CanvasRect> tops(List<double> values) => [
        for (final top in values) (left: 0, top: top, right: 1, bottom: top),
      ];
      expect(reorderGridColumns(tops([0, 0, 0, 40, 40])), 3);
      expect(reorderGridColumns(tops([0, 40, 80])), 1);
      expect(reorderGridColumns(tops([])), 1);
    });
  });

  group('createReorder with groups', () {
    test('Escape puts the whole group back where each item was', () {
      final c = ReorderController(initial: six, group: (_) => ['a', 'f']);
      c.handleKey('a', ' ');
      c.handleKey('a', 'ArrowDown');
      c.handleKey('a', 'Escape');
      expect(c.value, six);
      expect(c.draft, isNull);
      expect(c.order, six);
    });
  });

  test(
    'an item the owner removes mid-drag stays removed when the drag drops',
    () {
      final changes = <ReorderChange>[];
      final c = ReorderController(
        initial: four,
        controlled: true,
        onChange: changes.add,
      );
      c.grab('a', pointer: true);
      c.moveTo(1);
      expect(c.draft?.key, 'a');
      c.syncOrder(['a', 'b', 'c']);
      c.drop();
      expect(changes, hasLength(1));
      expect(changes.single.value, ['b', 'a', 'c']);
    },
  );

  test(
    'an order the owner changes mid-move stays when the item drops where it was',
    () {
      final changes = <ReorderChange>[];
      final c = ReorderController(
        initial: ['a', 'b', 'c'],
        controlled: true,
        onChange: changes.add,
      );
      c.grab('a');
      c.syncOrder(['b', 'a', 'c']);
      expect(c.order, ['b', 'a', 'c']);
      c.drop();
      expect(changes, isEmpty);
    },
  );

  test(
    'an order the owner changes mid-move keeps the moved item where the user put it',
    () {
      final changes = <ReorderChange>[];
      final c = ReorderController(
        initial: four,
        controlled: true,
        onChange: changes.add,
      );
      c.grab('a');
      c.moveTo(1);
      c.syncOrder(['d', 'c', 'b', 'a', 'e']);
      c.drop();
      expect(changes.single.value, ['d', 'a', 'c', 'b', 'e']);
    },
  );

  group('a pointer drag', () {
    // Lays out the stationary items as their list shows them, and moves the
    // block as a renderer does.
    ({List<String> Function(double x, double y) to, ReorderController list})
    drag(
      String key, {
      required List<String> order,
      required CanvasPoint from,
      int columns = 1,
      Map<String, CanvasRect> gliding = const {},
      bool rtl = false,
    }) {
      final list = ReorderController(
        initial: order,
        orientation: columns == 1
            ? ReorderOrientation.vertical
            : ReorderOrientation.grid,
      );
      CanvasRect box(String item) {
        final at = list.order.indexOf(item);
        final column = at % columns;
        final left = 100.0 * (rtl ? columns - 1 - column : column);
        final top = 40.0 * (at ~/ columns);
        return gliding[item] ??
            (left: left, top: top, right: left + 100, bottom: top + 40);
      }

      final position = ReorderDragPosition(box: box(key), origin: from);
      list.grab(key, pointer: true);
      return (
        list: list,
        to: (x, y) {
          list.moveTo(
            position.indexAt(
              [
                for (final item in list.order)
                  if (item != key) box(item),
              ],
              (x: x, y: y),
              list.orientation,
              index: list.order.indexOf(key),
              rtl: rtl,
            ),
          );
          return list.order;
        },
      );
    }

    test(
      "a drag moves past an item once its leading edge passes the item's middle, wherever it was grabbed",
      () {
        const order = ['a', 'b', 'c', 'd'];
        final up = drag('b', order: order, from: (x: 10, y: 79));
        expect(up.to(10, 60), order);
        expect(up.to(10, 58), ['b', 'a', 'c', 'd']);
        final down = drag('b', order: order, from: (x: 10, y: 41));
        expect(down.to(10, 60), order);
        expect(down.to(10, 62), ['a', 'c', 'b', 'd']);
      },
    );

    test(
      "an item still gliding to its new place doesn't send the dragged item back until the pointer turns",
      () {
        final a = drag(
          'a',
          order: ['a', 'b', 'c', 'd'],
          from: (x: 10, y: 20),
          gliding: {'b': (left: 0, top: 40, right: 100, bottom: 80)},
        );
        expect(a.to(10, 41), ['b', 'a', 'c', 'd']);
        expect(a.to(10, 42), ['b', 'a', 'c', 'd']);
        expect(a.to(10, 30), ['a', 'b', 'c', 'd']);
      },
    );

    test('a tile dragged up a row and along it goes back to that row', () {
      final d = drag(
        'd',
        order: ['a', 'b', 'c', 'd', 'e', 'f'],
        columns: 3,
        from: (x: 50, y: 60),
      );
      expect(d.to(160, 60), ['a', 'b', 'c', 'e', 'd', 'f']);
      expect(d.to(260, 20), ['a', 'b', 'd', 'c', 'e', 'f']);
    });

    test(
      "a tile dragged by its corner takes a neighbor's place once its edge passes the neighbor's middle",
      () {
        final b = drag(
          'b',
          order: ['a', 'b'],
          columns: 2,
          from: (x: 199, y: 1),
        );
        expect(b.to(150, 1), ['a', 'b']);
        expect(b.to(148, 1), ['b', 'a']);
        // In a right to left grid the second tile sits on the left.
        final rtl = drag(
          'b',
          order: ['a', 'b'],
          columns: 2,
          from: (x: 1, y: 1),
          rtl: true,
        );
        expect(rtl.to(50, 1), ['a', 'b']);
        expect(rtl.to(52, 1), ['b', 'a']);
      },
    );

    test('content that scrolls under a still pointer counts as turning', () {
      const boxes = [(left: 0.0, top: 40.0, right: 100.0, bottom: 80.0)];
      final position = ReorderDragPosition(
        box: (left: 0, top: 0, right: 100, bottom: 40),
        origin: (x: 10, y: 20),
      );
      int at(double y, int index, {double scrolled = 0}) => position.indexAt(
        boxes,
        (x: 10, y: y),
        ReorderOrientation.vertical,
        index: index,
        scrolled: (x: 0, y: scrolled),
      );
      expect(at(41, 0), 1);
      expect(at(41, 1), 1);
      expect(at(41, 1, scrolled: -10), 0);
    });
  });
}
