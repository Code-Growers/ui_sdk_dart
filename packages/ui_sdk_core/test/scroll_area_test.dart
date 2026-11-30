import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('thumb geometry maps between track and content offsets', () {
    const m = ScrollAreaMetrics(content: 1000, viewport: 100, offset: 450);
    expect(m.thumb(100), (size: 16.0, offset: 42.0));
    expect(m.atPoint(50, 100), 450);
    expect(m.dragged(450, 42, 100), 900);
    expect(m.pageAt(90, 100), 538);
  });
  test('following releases on reverse scroll and resumes at end', () {
    final c = ScrollAreaController(stickToEnd: true);
    final moves = <double>[];
    void move(ScrollAreaAxis a, double offset) => moves.add(offset);
    c.attach(move);
    void measure(double offset, double content, {bool scrolled = false}) =>
        c.measure(
          const ScrollAreaMetrics(),
          ScrollAreaMetrics(offset: offset, content: content, viewport: 100),
          scrolled: scrolled,
        );
    measure(0, 400);
    expect(moves, [300]);
    measure(300, 400, scrolled: true);
    measure(200, 400, scrolled: true);
    measure(200, 500);
    expect(c.sticking, isFalse);
    expect(moves, [300]);
    measure(400, 500, scrolled: true);
    measure(400, 600);
    expect(moves, [300, 500]);
    c.detach(move);
  });
}
