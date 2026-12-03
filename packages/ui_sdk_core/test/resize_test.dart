import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('edge size keys use limits, preserve anchors and respect shortcuts', () {
    const initial = (x: 0.0, y: 100.0, width: 300.0, height: 80.0);
    final c = ResizeController(
      initial: {'lane': initial},
      largeStep: 12,
      limits: (_) => const ResizeLimits(
        min: (width: 100, height: 40),
        max: (width: 600, height: 200),
      ),
    );
    bool press(ResizeHandle h, String key) => c.handleKey('lane', h, key);
    expect(press(ResizeHandle.s, 'Home'), true);
    expect(c.box('lane')!.height, 40);
    expect(press(ResizeHandle.n, 'End'), true);
    expect(c.box('lane'), (x: 0, y: -60, width: 300, height: 200));
    expect(press(ResizeHandle.w, 'Home'), true);
    expect(c.box('lane')!.x, 200);
    expect(press(ResizeHandle.w, 'PageUp'), true);
    expect(c.box('lane')!.x, 188);
    expect(press(ResizeHandle.e, 'PageDown'), true);
    expect(c.box('lane')!.width, 100);
    c.syncBoxes({'lane': initial});
    expect(press(ResizeHandle.n, 'PageUp'), true);
    expect(c.box('lane')!.y, 88);
    expect(press(ResizeHandle.s, 'PageDown'), true);
    expect(c.box('lane')!.height, 104);
    expect(press(ResizeHandle.se, 'PageUp'), false);
    expect(press(ResizeHandle.move, 'Home'), false);
    expect(
      c.handleKey(
        'lane',
        ResizeHandle.s,
        'End',
        modifiers: const DragModifiers(control: true),
      ),
      false,
    );
    final free = ResizeController(initial: {'lane': initial});
    expect(free.handleKey('lane', ResizeHandle.w, 'End'), false);
    expect(free.box('lane'), initial);
  });

  test(
    'a draw grows from its press in all four directions at the canvas scale',
    () {
      final c = ResizeController(scale: () => 2);
      for (final (dx, dy, handle) in [
        (1, 1, ResizeHandle.se),
        (-1, 1, ResizeHandle.sw),
        (1, -1, ResizeHandle.ne),
        (-1, -1, ResizeHandle.nw),
      ]) {
        final key = handle.name;
        expect(c.beginDrawing(key, (x: 100, y: 80), (x: 20, y: 40)), isTrue);
        expect(c.updateDrag((x: 21, y: 40)), isFalse);
        c.updateDrag((x: 20 + 40.0 * dx, y: 40 + 60.0 * dy));
        expect(c.draft!.handle, handle);
        expect(c.boxes.containsKey(key), isFalse);
        final shown = c.box(key);
        c.endDrag();
        expect(c.boxes[key], shown);
        expect(shown, (
          x: dx < 0 ? 80 : 100,
          y: dy < 0 ? 50 : 80,
          width: 20,
          height: 30,
        ));
      }
    },
  );

  test(
    'Shift drawing uses the longer side, fits bounds and honors disabled keys',
    () {
      final c = ResizeController(
        disabled: (key) => key == 'locked',
        limits: (_) => const ResizeLimits(
          bounds: (left: 0, top: 0, right: 150, bottom: 400),
        ),
      );
      expect(c.beginDrawing('locked', (x: 0, y: 0), (x: 0, y: 0)), isFalse);
      c.beginDrawing('square', (x: 100, y: 100), (x: 100, y: 100));
      c.updateDrag((
        x: 120,
        y: 180,
      ), modifiers: const DragModifiers(shift: true));
      expect(c.box('square'), (x: 100, y: 100, width: 50, height: 50));
      c.endDrag(cancel: true);
      expect(c.boxes, isEmpty);
      c.beginDrawing('empty', (x: 0, y: 0), (x: 0, y: 0));
      expect(c.endDrag(), isFalse);
    },
  );

  test('snapped preview clears before one rounded, vetoable commit', () {
    const initial = (x: 0.0, y: 0.0, width: 40.0, height: 40.0);
    const guide = (x1: 100.0, x2: 100.0, y1: 0.0, y2: 80.0);
    final heard = <Object?>[];
    var veto = false;
    late ResizeController c;
    c = ResizeController(
      initial: {'a': initial},
      step: 5,
      snap: (proposal, modifiers) => (
        box: (x: 0, y: 0, width: 101, height: proposal.box.height),
        guides: [guide],
      ),
      onDraftChange: (d) => heard.add(d?.box.width),
      onChange: (e) {
        heard.add(e.reason);
        if (veto) e.cancel();
      },
    );
    c.beginDrag('a', ResizeHandle.se, (x: 40, y: 40));
    c.updateDrag((x: 96, y: 51));
    expect(c.draft!.guides, [guide]);
    expect(c.boxes['a'], initial);
    expect(c.endDrag(), isTrue);
    expect(heard, [40, 101, null, BoxResizeReason.drag]);
    expect(c.boxes['a'], (x: 0, y: 0, width: 100, height: 50));
    veto = true;
    expect(c.handleKey('a', ResizeHandle.e, 'ArrowUp'), isFalse);
    expect(c.handleKey('a', ResizeHandle.e, 'ArrowRight'), isTrue);
    expect(c.boxes['a']!.width, 100);
  });

  test('an aspect-locked edge grows about its center within the bounds', () {
    const limits = ResizeLimits(
      bounds: (left: 0, top: 0, right: 250, bottom: 100),
      aspect: 2,
    );
    const box = (x: 30.0, y: 10.0, width: 80.0, height: 40.0);
    expect(resizeBox(box, ResizeHandle.e, 190, 0, limits: limits), (
      x: 30,
      y: 0,
      width: 120,
      height: 60,
    ));
    expect(resizeBox(box, ResizeHandle.nw, -20, -10, limits: limits), (
      x: 10,
      y: 0,
      width: 100,
      height: 50,
    ));
    expect(resizeBox(box, ResizeHandle.move, -60, 200, limits: limits), (
      x: 0,
      y: 60,
      width: 80,
      height: 40,
    ));
  });
}
