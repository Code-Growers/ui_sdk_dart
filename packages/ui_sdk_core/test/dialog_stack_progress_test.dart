import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('stack progress counts open nested popups and tells ancestors', () {
    final outer = DialogController<void, void>(),
        inner = DialogController<void, void>(),
        innermost = DialogController<void, void>();
    inner.bindParent(outer);
    innermost.bindParent(inner);
    var heard = 0;
    final stop = outer.listenStack(() => heard++);
    outer.open();
    inner.open();
    expect(outer.stackProgress, 1);
    innermost.open();
    expect(outer.stackProgress, 2);
    expect(inner.stackProgress, 1);
    innermost.stackMoved();
    expect(heard, greaterThan(0));
    stop();
    final before = heard;
    innermost.stackMoved();
    expect(heard, before);
    innermost.close();
    expect(outer.stackProgress, 1);
  });

  test("a nested drawer adds its progress as the fraction", () {
    final outer = DialogController<void, void>();
    final drawer = DrawerController<void, void>(
      points: const [DrawerSnap.pixels(100), DrawerSnap.pixels(200)],
      initial: const DrawerSnap.pixels(100),
    );
    drawer.bindParent(outer);
    outer.open();
    drawer.open();
    drawer.measureContent(400);
    drawer.measure(800, 800);
    expect(drawer.stackShare, closeTo(drawer.outlet.progress, 1e-9));
    expect(outer.stackProgress, drawer.outlet.progress);
  });
}
