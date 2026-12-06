import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of upstream resize-draw.test.ts. The upstream sheet binds a surface
/// and a box to `createResize`; Dart drives the same `ResizeController` the
/// Jaspr and Flutter resize surfaces call (`beginDrawing` for a press on empty
/// space, `beginDrag` for the box's se handle).
void main() {
  const first = (x: 0.0, y: 0.0, width: 40.0, height: 40.0);

  ResizeController sheet({
    CanvasRect? bounds,
    bool disabled = false,
    ({ResizeBox box, List<SnapGuide> guides}) Function(
      ResizeDraft proposal,
      DragModifiers modifiers,
    )?
    snap,
    void Function(ResizeDraft?)? onDraftChange,
  }) => ResizeController(
    initial: const {'first': first},
    limits: bounds == null ? null : (_) => ResizeLimits(bounds: bounds),
    disabled: disabled ? (_) => true : null,
    snap: snap,
    onDraftChange: onDraftChange,
  );

  void draw(
    ResizeController c,
    CanvasPoint from,
    CanvasPoint to, {
    bool shift = false,
  }) {
    c.beginDrawing('drawn', from, from);
    c.updateDrag(to, modifiers: DragModifiers(shift: shift));
    c.endDrag();
  }

  test(
    'a drag on empty space draws a new box from the press to the pointer',
    () {
      final c = sheet();
      draw(c, (x: 100, y: 100), (x: 160, y: 130));
      expect(c.boxes['drawn'], (x: 100, y: 100, width: 60, height: 30));
    },
  );

  test('a box drawn up and to the left grows from the press that way', () {
    final c = sheet();
    draw(c, (x: 100, y: 100), (x: 70, y: 60));
    expect(c.boxes['drawn'], (x: 70, y: 60, width: 30, height: 40));
  });

  test('Shift keeps a drawn box square, and bounds keep it inside', () {
    final c = sheet(bounds: (left: 0, top: 0, right: 150, bottom: 400));
    draw(c, (x: 100, y: 100), (x: 180, y: 120), shift: true);
    expect(c.boxes['drawn'], (x: 100, y: 100, width: 50, height: 50));
  });

  test('Shift follows the longer side of a drawn box', () {
    final c = sheet();
    draw(c, (x: 100, y: 100), (x: 120, y: 180), shift: true);
    expect(c.boxes['drawn'], (x: 100, y: 100, width: 80, height: 80));
    draw(c, (x: 200, y: 200), (x: 260, y: 200), shift: true);
    expect(c.boxes['drawn'], (x: 200, y: 200, width: 60, height: 60));
  });

  test('a disabled key draws nothing', () {
    final c = sheet(disabled: true);
    draw(c, (x: 100, y: 100), (x: 160, y: 140));
    expect(c.boxes.keys, ['first']);
  });

  test("a press that doesn't move draws nothing", () {
    final c = sheet();
    draw(c, (x: 100, y: 100), (x: 100, y: 100));
    expect(c.boxes.keys, ['first']);
  });

  test('a resize uses the box snap returns', () {
    final c = sheet(
      snap: (next, _) => (
        box: (next.box.width - 100).abs() < 8
            ? (
                x: next.box.x,
                y: next.box.y,
                width: 100.0,
                height: next.box.height,
              )
            : next.box,
        guides: const <SnapGuide>[],
      ),
    );
    c.beginDrag('first', ResizeHandle.se, (x: 40, y: 40));
    c.updateDrag((x: 96, y: 50));
    c.endDrag();
    expect(c.boxes['first'], (x: 0, y: 0, width: 100, height: 50));
  });

  test(
    'onDraftChange hears a resize start, each step, then null before the drop commits',
    () {
      final heard = <double?>[];
      final c = sheet(onDraftChange: (draft) => heard.add(draft?.box.width));
      c.beginDrag('first', ResizeHandle.se, (x: 40, y: 40));
      c.updateDrag((x: 60, y: 60));
      c.endDrag();
      expect(heard, [40, 60, null]);
    },
  );
}
