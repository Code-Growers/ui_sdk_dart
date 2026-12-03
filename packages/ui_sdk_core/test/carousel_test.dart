import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('subscribers follow attachment, page changes, removal and reuse', () {
    final c = CarouselController(slideCount: 3);
    final states = <(bool, int)>[];
    void read() => states.add((c.attached, c.page));
    final stop = c.subscribe(read);
    c.attach();
    c.attach();
    c.step(1);
    c.detach();
    c.detach();
    c.syncPage(0);
    c.attach();
    c.step(1);
    expect(states, [(true, 0), (true, 1), (false, 1), (true, 0), (true, 1)]);
    stop();
    stop();
    c.step(1);
    c.detach();
    expect(states, hasLength(5));
  });

  test('canceling and resubscribing excludes already scheduled changes', () {
    final c = CarouselController(slideCount: 2);
    final queue = <void Function()>[];
    var calls = 0;
    void read() {
      calls++;
    }

    final stop = c.subscribe(read);
    c.attach(scheduleSubscribers: queue.add);
    stop();
    final second = c.subscribe(read);
    queue.removeAt(0)();
    expect(calls, 0);
    c.detach();
    queue.removeAt(0)();
    expect(calls, 1);
    second();
  });

  test(
    'navigation availability follows pages, visibility, looping and disabled state',
    () {
      final c = CarouselController(slideCount: 3);
      final states = <(bool, bool)>[];
      c.addListener(() => states.add((c.canPrevious, c.canNext)));
      expect((c.canPrevious, c.canNext), (false, true));
      c.step(1);
      c.step(1);
      c.setVisibleSlides([2]);
      expect(states, [(true, true), (true, false), (false, false)]);
      final loop = CarouselController(slideCount: 2, loop: true);
      expect((loop.canPrevious, loop.canNext), (true, true));
      loop.setDisabled(true);
      expect((loop.canPrevious, loop.canNext), (false, false));
      loop.setDisabled(false);
      loop.setCount(0);
      expect((loop.canPrevious, loop.canNext), (false, false));
    },
  );

  test(
    'disabling releases gestures and remeasures around the selected slide',
    () {
      final c = CarouselController(slideCount: 6, perPage: null, playing: true);
      final boxes = [for (var i = 0; i < 6; i++) (start: i * 90.0, size: 90.0)];
      c.attach(readProgress: () => .5);
      addTearDown(c.detach);
      c.measure(boxes, viewport: 180, maxScroll: 360);
      c.syncPage(1);
      expect(c.slidesOnPage(c.page), [2, 3]);
      c.pause(CarouselPause.touch, true);
      c.pause(CarouselPause.hidden, true);
      c.setDisabled(true);
      c.measure(boxes, viewport: 90, maxScroll: 450);
      expect(c.layout, isNull);
      expect(c.go(0), isFalse);
      expect(c.progress, 0);
      c.setDisabled(false);
      expect(c.paused, isTrue);
      c.pause(CarouselPause.hidden, false);
      expect(c.paused, isFalse);
      expect(c.playing, isTrue);
      c.measure(boxes, viewport: 90, maxScroll: 450);
      expect(c.slidesOnPage(c.page), [2]);
    },
  );
  test(
    'unequal page spans produce signed progress in each direction and continuous progress at the loop seam',
    () {
      final c = CarouselController(
        slideCount: 5,
        variableSize: true,
        loop: true,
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
      final offset = c.offsetFor(120);
      final before = c.progressAt(offset - 55, 120, 410);
      expect(before.value, closeTo(.9, .001));
      expect(before.pages[0], .5);
      expect(before.pages[4], -.5);
      final after = c.progressAt(offset + 25, 120, 410);
      expect(after.value, .05);
      expect(after.pages[0], -.25);
      expect(after.pages[1], .75);
    },
  );
  test(
    'loop motion carries pixels across both seams with grouped, centered slides',
    () {
      final c = CarouselController(
        slideCount: 8,
        loop: true,
        variableSize: true,
        perPage: 2,
        align: CarouselAlign.center,
      );
      c.measure(
        [for (var i = 0; i < 8; i++) (start: i * 60.0, size: 50.0)],
        viewport: 140,
        maxScroll: 330,
      );
      final loop = CarouselLoopMotion(c, 0);
      for (final (page, pixels) in [
        (3, -120.0),
        (0, 0.0),
        (1, 120.0),
        (2, 240.0),
        (3, 360.0),
        (0, 480.0),
      ]) {
        loop.follow(page);
        expect(loop.targetOffset(140), pixels);
        for (final delta in [-45.0, 0.0, 45.0]) {
          final at = pixels + delta;
          final physical = loop.toViewport(at, 140);
          expect(physical, inInclusiveRange(0, 330));
          expect(loop.fromViewport(physical, 140), closeTo(at, .001));
          expect(loop.originPage, page);
        }
      }
      loop.follow(1);
      final physical = loop.toViewport(440, 140);
      expect(loop.catchAt(physical, 140), 0);
      expect(loop.targetOffset(140), 480);
    },
  );
  test(
    'visible slide indexes survive regrouping, rotation and count changes',
    () {
      final c = CarouselController(
        slideCount: 6,
        loop: true,
        variableSize: true,
      );
      c.setVisibleSlides([0, 2, 3, 4, 5]);
      c.setSlidesWithoutLayout({3});
      final sizes = List.generate(4, (i) => (start: i * 100.0, size: 100.0));
      c.measure(sizes, viewport: 100, maxScroll: 300);
      expect(c.layout!.map((p) => p.slides.single), [0, 2, 4, 5]);
      c.go(3);
      for (var i = 0; i < c.visibleSlideCount; i++) {
        expect(c.slideTrackIndex(c.slideAtTrackIndex(i)), i);
      }
      c.setSlidesWithoutLayout({});
      c.measure(
        [...sizes, (start: 400, size: 100)],
        viewport: 100,
        maxScroll: 400,
      );
      expect(c.slidesOnPage(c.page), [5]);
      c.setCount(7);
      expect(c.visibleSlideCount, 6);
      expect(c.visibleIndexOf(1), -1);
      c.setVisibleSlides([]);
      expect(c.pageCount, 0);
      expect(c.canStep(1), isFalse);
    },
  );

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
