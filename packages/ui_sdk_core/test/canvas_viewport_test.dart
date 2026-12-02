import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('pinch follows the fingers and lifting one continues the pan', () {
    final c = CanvasViewportController()
      ..bindSurface(() => (left: 20, top: 10, right: 420, bottom: 310));
    final g = CanvasViewportGesture(c);
    g.down(1, (x: 100, y: 80));
    g.down(2, (x: 200, y: 80));
    final center = c.toCanvas((x: 150, y: 80));
    g.move(2, (x: 300, y: 80));
    expect(c.view.zoom, 2);
    expect(c.toScreen(center), (x: 200, y: 80));
    expect(g.up(2), isFalse);
    g.move(1, (x: 104, y: 81));
    expect(c.toScreen(center), (x: 204, y: 81));
    expect(g.up(1), isTrue);
    g.down(3, (x: 20, y: 20));
    g.move(3, (x: 21, y: 20));
    expect(g.up(3), isFalse);
    expect(g.active, isFalse);
  });

  test('zoom keeps the pointer over its canvas point as the surface moves', () {
    var left = 20.0;
    final c = CanvasViewportController()
      ..bindSurface(() => (left: left, right: left + 400, top: 40, bottom: 340))
      ..panBy(10, -5);
    const pointer = (x: 110.0, y: 135.0);
    final anchor = c.toCanvas(pointer);
    expect(c.zoomBy(10, at: pointer), isTrue);
    expect(c.view.zoom, 4);
    expect(c.toScreen(anchor), pointer);
    left += 50;
    expect(c.toScreen(anchor), (x: 160, y: 135));
    expect(c.rectOf((left: 70, top: 40, right: 470, bottom: 340)), c.visible);
  });

  test('fit and reveal honor uniform and asymmetric screen-space padding', () {
    final c = CanvasViewportController()
      ..bindSurface(() => (left: 10, top: 20, right: 410, bottom: 320));
    c.fit(
      (left: 0, top: 0, right: 200, bottom: 100),
      padding: const ViewportPadding(bottom: 100),
      maxZoom: 4,
    );
    expect(c.view, (x: 0, y: 0, zoom: 2));
    c.fit((
      left: 0,
      top: 0,
      right: 300,
      bottom: 200,
    ), padding: const ViewportPadding.all(50));
    expect(c.view, (x: 50, y: 50, zoom: 1));
    c.setViewport((x: 0, y: 0, zoom: 1));
    const rect = (left: 0.0, top: 260.0, right: 40.0, bottom: 290.0);
    const pad = ViewportPadding(bottom: 60);
    expect(c.reveal(rect, padding: pad), isTrue);
    expect(c.view, (x: 0, y: -50, zoom: 1));
    expect(c.reveal(rect, padding: pad), isFalse);
  });

  test(
    'controlled viewport changes can be accepted or vetoed synchronously',
    () {
      late CanvasViewportController c;
      var veto = true;
      final reasons = <ViewportReason>[];
      c = CanvasViewportController(
        controlled: true,
        onChange: (event) {
          reasons.add(event.reason);
          c.syncViewport(event.value);
          if (veto) event.cancel();
        },
      );
      expect(c.panBy(20, 10, reason: ViewportReason.drag), isFalse);
      expect(c.view, (x: 0, y: 0, zoom: 1));
      veto = false;
      expect(c.panBy(20, 10, reason: ViewportReason.drag), isTrue);
      expect(c.view, (x: 20, y: 10, zoom: 1));
      expect(reasons, [ViewportReason.drag, ViewportReason.drag]);
    },
  );
}
