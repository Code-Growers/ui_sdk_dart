import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'a page or autoplay veto discards an immediate owner acknowledgement',
    () {
      late final CarouselController c;
      var veto = true;
      c = CarouselController(
        slideCount: 3,
        controlled: true,
        controlledPlaying: true,
        onPageChange: (event) {
          c.syncPage(event.value);
          if (veto) event.cancel();
        },
        onPlayingChange: (event) {
          c.syncPlaying(event.value);
          if (veto) event.cancel();
        },
      );
      expect(c.go(1), false);
      expect(c.setPlaying(true), false);
      expect(c.page, 0);
      expect(c.playing, false);
      veto = false;
      expect(c.go(1), true);
      expect(c.setPlaying(true), true);
      expect(c.page, 1);
      expect(c.playing, true);
    },
  );
  test(
    'measured tracks rotate only when enough scroll space remains on either side',
    () {
      final c = CarouselController(
        slideCount: 5,
        loop: true,
        variableSize: true,
      );
      c.measure(
        [
          (start: 0, size: 100),
          (start: 100, size: 110),
          (start: 210, size: 120),
          (start: 330, size: 90),
          (start: 420, size: 110),
        ],
        viewport: 120,
        maxScroll: 410,
      );
      expect(c.rotatesMeasuredTrack, true);
      final at = c.offsetFor(120);
      expect(c.pageAfterScroll(at - 110, 120), 4);
      c.step(-1);
      expect(c.pageAfterScroll(c.offsetFor(120) + 110, 120), 0);
      c.measure(
        [
          (start: 0, size: 100),
          (start: 100, size: 110),
          (start: 210, size: 120),
          (start: 330, size: 90),
          (start: 420, size: 110),
        ],
        viewport: 350,
        maxScroll: 180,
      );
      expect(c.rotatesMeasuredTrack, false);
    },
  );
  test('measured auto groups and clamped positions combine shared snaps', () {
    final slides = [for (var i = 0; i < 5; i++) (start: i * 40.0, size: 40.0)];
    final auto = carouselPages(
      slides,
      viewport: 120,
      maxScroll: 80,
      perPage: null,
    );
    expect(auto.map((p) => p.slides), [
      [0, 1, 2],
      [3, 4],
    ]);
    final fixed = carouselPages(slides, viewport: 120, maxScroll: 80);
    expect(fixed.map((p) => p.position), [0, 40, 80]);
    expect(fixed.last.slides, [2, 3, 4]);
  });
  test('controlled navigation requests and independent rotation pauses', () {
    final events = <int>[];
    final c = CarouselController(
      slideCount: 5,
      perPage: 2,
      loop: true,
      controlled: true,
      playing: true,
      onPageChange: (e) => events.add(e.value),
    );
    c.attach();
    c.pause(CarouselPause.hover, true);
    c.pause(CarouselPause.hidden, true);
    c.pause(CarouselPause.hover, false);
    expect(c.paused, true);
    c.pause(CarouselPause.hidden, false);
    expect(c.paused, false);
    c.key('ArrowRight', rtl: true);
    expect(events, [2]);
    expect(c.playing, false);
    expect(c.page, 0);
    c.syncPage(2);
    c.setCount(2);
    expect(c.page, 0);
    c.detach();
  });
}
