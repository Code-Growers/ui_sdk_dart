import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream auto-scroll.test.ts that run without a DOM. Finding the
/// scroller under the pointer, and keeping the one a drag was last over while
/// the pointer is past its edge, is the renderers' `targetsAt`: Jaspr's
/// auto_scroll_browser_test "a held drag uses sticky insets and ignores
/// preview, siblings and side space" and Flutter's auto_scroll_test "a held
/// drag uses sticky insets, continues into blank space and stops over another
/// target" cover those cases. Here a renderer that has kept the list hands it
/// to the shared frame loop.
class _List extends DragAutoScroller<String> {
  _List({super.inset, super.onScroll});

  double top = 300;
  final frames = <void Function()>[];

  // A list 200px tall at 100px from the top of the viewport, holding 700px of rows.
  @override
  Iterable<AutoScrollTarget<String>> targetsAt(CanvasPoint point) => [
    (
      scroller: 'list',
      bounds: (left: 0, top: 100, right: 200, bottom: 300),
      horizontal: false,
      vertical: true,
    ),
  ];

  @override
  CanvasPoint? positionOf(String scroller) => (x: 0, y: top);

  @override
  void scrollBy(String scroller, double x, double y) =>
      top = (top + y).clamp(0, 500);

  @override
  int scheduleFrame(void Function() run) {
    frames.add(run);
    return frames.length;
  }

  @override
  void cancelFrame(int frame) => frames.clear();

  void nextFrame() {
    final due = [...frames];
    frames.clear();
    for (final run in due) {
      run();
    }
  }
}

void main() {
  test("a drag held past the list's edge keeps scrolling it at full speed", () {
    final scroll = _List();
    scroll.update(100, 200);
    scroll.nextFrame();
    scroll.update(100, -20);
    scroll.nextFrame();
    expect(scroll.top, 282);
    scroll.nextFrame();
    expect(scroll.top, 264);
    scroll.stop();
  });

  test(
    'onScroll hears how far each scroller has gone since the drag began',
    () {
      final heard = <List<AutoScrollDistance<String>>>[];
      final scroll = _List(onScroll: heard.add);
      scroll.update(100, 100);
      scroll.nextFrame();
      scroll.nextFrame();
      expect(heard.last, [(scroller: 'list', x: 0.0, y: -36.0)]);
      scroll.stop();
    },
  );

  test('an inset moves the edge past a sticky header', () {
    final plain = _List();
    plain.update(100, 180);
    plain.nextFrame();
    plain.stop();
    expect(plain.top, 300);
    final inset = _List(
      inset: (el) => el == 'list' ? const ViewportPadding(top: 40) : null,
    );
    inset.update(100, 180);
    inset.nextFrame();
    inset.stop();
    expect(inset.top, lessThan(300));
  });
}
