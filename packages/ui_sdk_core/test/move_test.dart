import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'a scaled group drag previews guides and commits once after its draft ends',
    () {
      const guide = (x1: 100.0, y1: 0.0, x2: 100.0, y2: 120.0);
      final history = <Object?>[];
      late MoveController c;
      c = MoveController(
        initial: {'a': (x: 0, y: 3), 'b': (x: 5, y: 0), 'fixed': (x: 3, y: 9)},
        group: (_) => ['a', 'b', 'fixed'],
        disabled: (key) => key == 'fixed',
        bounds: (key) =>
            key == 'b' ? (left: 0, top: 0, right: 80, bottom: 80) : null,
        scale: () => 2,
        step: 5,
        snap: (offset, keys, modifiers) => modifiers.alt
            ? offset
            : MoveOffset(100, offset.dy, guides: [guide]),
        onDraftChange: (d) => history.add(d == null ? c.positions['a'] : d.dx),
        onChange: (e) => history.add(e.reason),
      );
      expect(c.beginDrag('a', (x: 10, y: 10)), isTrue);
      expect(c.updateDrag((x: 12, y: 10)), isFalse);
      c.updateDrag((x: 200, y: 44));
      expect(c.draft!.guides, [guide]);
      expect(c.draft!.dy, 17);
      expect(c.draft!.keys, ['a', 'b']);
      expect(c.positions['a'], (x: 0, y: 3));
      expect(c.endDrag(), isTrue);
      expect(history, [0, 100, (x: 0, y: 3), MoveReason.drag]);
      expect(c.positions, {
        'a': (x: 100, y: 20),
        'b': (x: 80, y: 15),
        'fixed': (x: 3, y: 9),
      });
    },
  );

  test('modifier bypasses snapping and Escape discards the draft', () {
    final c = MoveController(
      snap: (p, keys, m) => m.alt ? p : const MoveOffset(20, 20),
    );
    c.beginDrag('x', (x: 0, y: 0));
    c.updateDrag((x: 5, y: 6), modifiers: const DragModifiers(alt: true));
    expect(c.draft!.dx, 5);
    expect(c.handleKey('x', 'Escape'), isTrue);
    expect(c.draft, isNull);
    expect(c.positions, isEmpty);
  });

  test(
    'keyboard nudges respect vetoes and negative grid ties match the web',
    () {
      var veto = true;
      final c = MoveController(
        initial: {'a': (x: 2.5, y: 0)},
        step: 5,
        onChange: (e) {
          if (veto) e.cancel();
        },
      );
      expect(c.handleKey('a', 'ArrowLeft'), isFalse);
      expect(c.handleKey('a', 'ArrowLeft', alt: true), isTrue);
      expect(c.positions['a'], (x: 2.5, y: 0));
      veto = false;
      c.handleKey('a', 'ArrowLeft', alt: true, shift: true);
      expect(c.positions['a'], (x: -45, y: 0));
    },
  );
}
