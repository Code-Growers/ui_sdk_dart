import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a scroll area shows scrollbars while scrolling and steps by track', () {
    fakeAsync((async) {
      final instance = scrollAreaPrimitive.create(
        const SdkScrollAreaOptions(type: ScrollAreaType.scroll),
      );
      final parts = instance.parts;
      final moves = <(ScrollAreaAxis, double)>[];
      instance.api.attach((axis, offset) => moves.add((axis, offset)));
      const none = ScrollAreaMetrics();
      parts.viewport
          .resolve(null)
          .measure(none, const ScrollAreaMetrics(viewport: 100, content: 400));
      expect(parts.viewport.resolve(null).overflowY, isTrue);
      expect(parts.scrollbar.resolve('vertical').visible, isFalse);

      parts.viewport
          .resolve(null)
          .measure(
            none,
            const ScrollAreaMetrics(offset: 50, viewport: 100, content: 400),
            scrolled: true,
          );
      expect(parts.scrollbar.resolve('vertical').visible, isTrue);
      expect(parts.root.resolve(null).atStart, isFalse);
      async.elapse(const Duration(seconds: 1));
      expect(parts.scrollbar.resolve('vertical').visible, isFalse);

      final thumb = parts.thumb.resolve('vertical').geometry(100);
      expect(thumb.size, 25);
      parts.scrollbar.resolve('vertical').track(90, 100);
      expect(moves.last.$2, closeTo(50 + 88, 0.01));
      parts.scrollToEnd.resolve(null).press();
      expect(moves.last, (ScrollAreaAxis.y, 300));
      expect(parts.scrollbar.resolve('horizontal').visible, isFalse);
      instance.dispose();
    });
  });

  test('a sticky scroll area follows content until scrolled away', () {
    final instance = scrollAreaPrimitive.create(
      const SdkScrollAreaOptions(stickToEnd: true),
    );
    addTearDown(instance.dispose);
    final moves = <double>[];
    instance.api.attach((_, offset) => moves.add(offset));
    final viewport = instance.parts.viewport.resolve(null);
    const none = ScrollAreaMetrics();
    viewport.measure(
      none,
      const ScrollAreaMetrics(viewport: 100, content: 300),
    );
    expect(moves.last, 200);
    expect(instance.api.controller.sticking, isTrue);
    instance.updateOptions(const SdkScrollAreaOptions());
    expect(instance.api.controller.sticking, isFalse);
  });
}
