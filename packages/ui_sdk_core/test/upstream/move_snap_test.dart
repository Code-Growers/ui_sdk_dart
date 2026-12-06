import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of upstream move-snap.test.ts. The upstream board binds pointer events
/// to `createMove`; Dart drives the same `MoveController` the Jaspr and
/// Flutter move items call (`beginDrag`, `updateDrag`, `endDrag`,
/// `handleKey`).
void main() {
  test(
    'a drag moves by the offset snap returns, and its draft carries the guides',
    () {
      const guide = (x1: 100.0, y1: 0.0, x2: 100.0, y2: 50.0);
      final c = MoveController(
        initial: const {'a': (x: 0, y: 0)},
        snap: (offset, keys, modifiers) => (offset.dx - 100).abs() < 8
            ? MoveOffset(100, offset.dy, guides: const [guide])
            : offset,
      );
      c.beginDrag('a', (x: 0, y: 0));
      c.updateDrag((x: 95, y: 20));
      final draft = c.draft!;
      expect(draft.keys, ['a']);
      expect((draft.dx, draft.dy), (100, 20));
      expect(draft.guides, [guide]);
      c.endDrag();
      expect(c.positions['a'], (x: 100, y: 20));
    },
  );

  test('snap gets the pointer move, so a held key can turn it off', () {
    final c = MoveController(
      initial: const {'a': (x: 0, y: 0)},
      snap: (offset, keys, modifiers) => modifiers.alt
          ? offset
          : MoveOffset((offset.dx / 50).round() * 50.0, offset.dy),
    );
    c.beginDrag('a', (x: 0, y: 0));
    c.updateDrag((x: 95, y: 0), modifiers: const DragModifiers(alt: true));
    c.endDrag();
    expect(c.positions['a'], (x: 95, y: 0));
  });

  test(
    'onDraftChange hears a drag start, every step, then null before the drop commits',
    () {
      final heard = <String>[];
      late MoveController c;
      c = MoveController(
        initial: const {'a': (x: 0, y: 0)},
        onDraftChange: (draft) {
          final at = c.positions['a']!;
          heard.add(
            draft != null
                ? '${draft.dx.round()},${draft.dy.round()}'
                : 'end at ${at.x.round()},${at.y.round()}',
          );
        },
      );
      c.beginDrag('a', (x: 0, y: 0));
      c.updateDrag((x: 10, y: 0));
      c.updateDrag((x: 30, y: 5));
      c.endDrag();
      expect(heard, ['0,0', '10,0', '30,5', 'end at 0,0']);
      expect(c.positions['a'], (x: 30, y: 5));
    },
  );

  test('onDraftChange hears null when Escape puts the items back', () {
    final heard = <MoveDraft?>[];
    final c = MoveController(
      initial: const {'a': (x: 0, y: 0)},
      onDraftChange: heard.add,
    );
    c.beginDrag('a', (x: 0, y: 0));
    c.updateDrag((x: 40, y: 0));
    expect(c.handleKey('a', 'Escape'), isTrue);
    expect(heard.last, isNull);
    expect(c.positions['a'], (x: 0, y: 0));
  });
}
