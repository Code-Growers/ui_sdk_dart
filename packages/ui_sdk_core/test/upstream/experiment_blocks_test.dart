import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream experiment-blocks.test.ts cases for
/// nearestInDirection, spatialMove, createMove's moveBy and bindLayer.
/// Strings stand in for elements.

SpatialRect box(double left, double top, [double size = 10]) =>
    (left: left, top: top, right: left + size, bottom: top + size);

void main() {
  group('nearestInDirection', () {
    final cards = [
      (key: 'right', rect: box(100, 0)),
      (key: 'far-right-aligned', rect: box(300, 0)),
      (key: 'down-right', rect: box(60, 80)),
      (key: 'left', rect: box(-100, 0)),
    ];

    test('goes to the nearest box straight ahead', () {
      expect(nearestInDirection(box(0, 0), cards, (1, 0)), 'right');
      expect(nearestInDirection(box(0, 0), cards, (-1, 0)), 'left');
    });

    test('prefers the cone ahead over a closer box off to the side', () {
      expect(nearestInDirection(box(0, 0), cards, (0, 1)), 'down-right');
      expect(
        nearestInDirection(
          box(0, 0),
          [(key: 'a', rect: box(40, 60)), (key: 'b', rect: box(5, 120))],
          (0, 1),
        ),
        'b',
      );
    });

    test('returns undefined when nothing lies that way', () {
      expect(nearestInDirection(box(0, 0), cards, (0, -1)), isNull);
    });
  });

  group('spatialMove and createMove', () {
    ({
      MoveController move,
      RovingFocus<void, String> roving,
      String? Function() focused,
      List<ValueChange<Map<String, CanvasPoint>, MoveReason>> changes,
    })
    setup() {
      final changes = <ValueChange<Map<String, CanvasPoint>, MoveReason>>[];
      final move = MoveController(
        initial: {'a': (x: 0, y: 0), 'b': (x: 200, y: 0), 'c': (x: 20, y: 150)},
        step: 10,
        largeStep: 50,
        onChange: changes.add,
      );
      String? focused;
      final roving = RovingFocus<void, String>(
        focusElement: (el) {
          focused = el;
          return true;
        },
        move: spatialMove(
          rect: (el, key) {
            final at = move.positions[key]!;
            return box(at.x, at.y, 50);
          },
        ),
      );
      for (final key in ['a', 'b', 'c']) {
        roving.bind(key, key, null);
      }
      return (
        move: move,
        roving: roving,
        focused: () => focused,
        changes: changes,
      );
    }

    test('arrows go to the nearest card on screen', () {
      final s = setup();
      s.roving.keydown('a', const RovingKey('ArrowDown'));
      expect(s.focused(), 'c');
      s.roving.keydown('c', const RovingKey('ArrowRight'));
      expect(s.focused(), 'b');
    });

    test('moveBy moves a group and reports imperative', () {
      final s = setup();
      s.move.moveBy(['a', 'c'], 5, -5);
      expect(s.move.positions, {
        'a': (x: 5.0, y: -5.0),
        'b': (x: 200.0, y: 0.0),
        'c': (x: 25.0, y: 145.0),
      });
      expect(s.changes.first.reason, MoveReason.imperative);
    });
  });

  group('bindLayer', () {
    test('Escape and an outside press ask the topmost layer to close', () {
      final stack = LayerStack();
      final outer = <LayerDismissReason>[], inner = <LayerDismissReason>[];
      final offOuter = bindLayer(
        stack: stack,
        contains: (target) => target == 'outer',
        onDismiss: outer.add,
      );
      final offInner = bindLayer(
        stack: stack,
        contains: (target) => target == 'inner',
        onDismiss: inner.add,
      );
      expect(stack.escape(), isTrue);
      expect(inner, [LayerDismissReason.escapeKey]);
      expect(outer, isEmpty);
      offInner();
      stack.pointerDown('outside');
      expect(outer, [LayerDismissReason.outsidePress]);
      offOuter();
    });

    test(
      'a modal layer swallows the click of the press that closed it, even as the last layer',
      () {
        final stack = LayerStack();
        var clicked = 0;
        void pressOutside() {
          stack.pointerDown('outside');
          if (!stack.click()) clicked++;
        }

        // Closing removes the layer at once, as a framework unmounting it does.
        late final void Function() off;
        off = bindLayer(
          stack: stack,
          modal: true,
          contains: (target) => target == 'panel',
          onDismiss: (_) => off(),
        );
        pressOutside();
        expect(clicked, 0);
        expect(stack.isEmpty, isTrue);
        // The next press is the page's again.
        pressOutside();
        expect(clicked, 1);
      },
    );
  });
}
