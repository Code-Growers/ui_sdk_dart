import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a carousel counts item parts, steps, indicates and autoplays', () {
    fakeAsync((async) {
      final changes = <(int, CarouselReason)>[];
      final instance = carouselPrimitive.create(
        SdkCarouselOptions.declarative(
          id: 'news',
          defaultPage: 1,
          defaultPlaying: true,
          interval: const Duration(seconds: 2),
          onPageChange: (change) => changes.add((change.value, change.reason)),
        ),
      );
      addTearDown(instance.dispose);
      for (var i = 0; i < 3; i++) {
        instance.mountPart('item').update(const {}, const {}, const {});
      }
      async.flushMicrotasks();
      final parts = instance.parts;
      expect(instance.api.controller.slideCount, 3);
      expect(instance.context.state, 1, reason: 'The default page waited.');
      expect(parts.item.resolve(1).active, isTrue);
      expect(parts.item.resolve(1).label, '2 of 3');
      expect(parts.indicator.resolve(2).controls, 'news-slide-2');

      instance.api.attach();
      async.elapse(const Duration(seconds: 2));
      expect(changes.last, (2, CarouselReason.autoplay));
      expect(parts.next.resolve(null).disabled, isTrue);

      parts.previous.resolve(null).press();
      expect(changes.last, (1, CarouselReason.previous));
      expect(parts.playToggle.resolve(null).playing, isFalse);
      expect(parts.indicator.resolve(0).key('Home'), isTrue);
      expect(instance.context.state, 0);
      expect(parts.viewport.resolve(null).key('ArrowRight'), isTrue);
      expect(instance.context.state, 1);
      parts.viewport.resolve(null).settle(410, 200);
      expect(changes.last, (2, CarouselReason.scroll));
      expect(parts.viewport.resolve(null).offset(200), 400);
    });
  });

  test('a disabled carousel ignores navigation', () {
    final instance = carouselPrimitive.create(
      const SdkCarouselOptions.declarative(id: 'c', disabled: true),
    );
    addTearDown(instance.dispose);
    instance.mountPart('item').update(const {}, const {}, const {});
    instance.mountPart('item').update(const {}, const {}, const {});
    return Future<void>.delayed(Duration.zero).then((_) {
      instance.parts.next.resolve(null).press();
      expect(instance.context.state, 0);
      expect(instance.parts.next.resolve(null).disabled, isTrue);
    });
  });
}
