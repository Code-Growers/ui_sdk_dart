import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream carousel.test.ts cases. Upstream pages are
/// 1-based and Dart pages 0-based. Upstream's layout helpers map to
/// [carouselPages] and [carouselSlideInView], its autoplay timer and
/// controller to [CarouselController].
List<CarouselSlideBox> row(int count, double size, [double gap = 0]) => [
  for (var i = 0; i < count; i++) (start: i * (size + gap), size: size),
];

List<CarouselPage> pagesOf(
  List<CarouselSlideBox> slides,
  double viewport, {
  double paddingStart = 0,
  double paddingEnd = 0,
  int? perPage = 1,
  CarouselAlign align = CarouselAlign.start,
}) {
  final last = slides.last;
  return carouselPages(
    slides,
    viewport: viewport - paddingStart - paddingEnd,
    paddingStart: paddingStart,
    maxScroll: (last.start + last.size - viewport).clamp(0, double.infinity),
    perPage: perPage,
    align: align,
  );
}

void main() {
  group('pages', () {
    test('one slide to a viewport makes one page per slide', () {
      final pages = pagesOf(row(5, 300), 300);
      expect(pages.map((p) => p.position), [0, 300, 600, 900, 1200]);
      expect(pages.map((p) => p.slides), [
        [0],
        [1],
        [2],
        [3],
        [4],
      ]);
    });

    test(
      "pages that can't reach the start merge, like the last slides of a full row",
      () {
        final pages = pagesOf(row(5, 100), 300);
        expect(pages.map((p) => p.position), [0, 100, 200]);
        expect(pages[2].slides, [2, 3, 4]);
      },
    );

    test('groups page together and line up at their first slide', () {
      final pages = pagesOf(row(6, 100), 300, perPage: 3);
      expect(pages.map((p) => p.position), [0, 300]);
      expect(pages.map((p) => p.slides.first), [0, 3]);
    });

    test('auto fits as many slides as the snapport shows', () {
      List<List<int>> groups(List<CarouselSlideBox> slides) => carouselPages(
        slides,
        viewport: 320,
        maxScroll: double.infinity,
        perPage: null,
      ).map((p) => p.slides).toList();
      expect(groups(row(7, 100, 10)), [
        [0, 1, 2],
        [3, 4, 5],
        [6],
      ]);
      expect(groups([(start: 0, size: 500), (start: 500, size: 100)]), [
        [0],
        [1],
      ]);
    });

    // Upstream also returns a snap margin per page; Dart renderers align
    // centered pages without one.
    test(
      "centered pages sit in the middle, with a margin that lines up the browser's snap",
      () {
        final pages = pagesOf(row(5, 200), 300, align: CarouselAlign.center);
        expect(pages.map((p) => p.position), [0, 150, 350, 550, 700]);
      },
    );

    test("end alignment lines a page up with the viewport's end", () {
      final pages = pagesOf(row(4, 100), 250, align: CarouselAlign.end);
      expect(pages.map((p) => p.position), [0, 50, 150]);
    });

    test('scroll padding moves where pages line up', () {
      final pages = pagesOf(row(4, 200), 300, paddingStart: 20, paddingEnd: 20);
      expect(pages.map((p) => p.position), [0, 180, 380, 500]);
    });
  });

  // Without skipSnaps Dart also limits a settle to one page from the
  // current one. With no pages Dart answers page 0, not -1; its callers
  // check the page count first.
  test('the nearest page wins, and none without pages', () {
    final c = CarouselController(slideCount: 3, skipSnaps: true);
    c.measure(row(3, 300), viewport: 300, maxScroll: 600);
    expect(c.layout!.map((p) => p.position), [0, 300, 600]);
    expect(c.nearestPage(140, 300), 0);
    expect(c.nearestPage(160, 300), 1);
    expect(c.nearestPage(900, 300), 2);
  });

  group('slides in view', () {
    // Upstream passes the scroll offset; Dart takes the slide's start
    // relative to the viewport.
    bool inView(CarouselSlideBox slide, double scroll, double viewport) =>
        carouselSlideInView(slide.start - scroll, slide.size, viewport);

    test('a slide counts once at least half of it shows', () {
      const slide = (start: 300.0, size: 300.0);
      expect(inView(slide, 0, 300), isFalse);
      expect(inView(slide, 140, 300), isFalse);
      expect(inView(slide, 150, 300), isTrue);
      expect(inView(slide, 300, 300), isTrue);
    });

    test(
      'a slide larger than the viewport counts once it fills half of it',
      () {
        const slide = (start: 0.0, size: 1000.0);
        expect(inView(slide, 500, 300), isTrue);
        expect(inView(slide, 850, 300), isTrue);
        expect(inView(slide, 860, 300), isFalse);
      },
    );
  });

  group('stepping', () {
    test('stops at the ends, or wraps with loop', () {
      int step(int page, int delta, int count, bool loop) {
        final c = CarouselController(
          slideCount: count,
          initial: page,
          loop: loop,
        );
        c.step(delta, reason: CarouselReason.imperative);
        return c.page;
      }

      expect(step(2, 1, 3, false), 2);
      expect(step(0, -1, 3, false), 0);
      expect(step(2, 1, 3, true), 0);
      expect(step(0, -1, 3, true), 2);
      expect(step(1, 1, 3, false), 2);
      expect(step(0, 1, 1, true), 0);
    });
  });

  group('rotation timer', () {
    ({CarouselController c, List<int> ticks}) timer() {
      final ticks = <int>[];
      final c = CarouselController(
        slideCount: 50,
        playing: true,
        interval: const Duration(milliseconds: 1000),
        onPageChange: (e) {
          if (e.reason == CarouselReason.autoplay) ticks.add(e.value);
        },
      );
      return (c: c, ticks: ticks);
    }

    test('ticks once per interval while running', () {
      fakeAsync((time) {
        final (:c, :ticks) = timer();
        c.attach();
        time.elapse(const Duration(milliseconds: 3500));
        expect(ticks, hasLength(3));
        c.setPlaying(false);
        time.elapse(const Duration(milliseconds: 3000));
        expect(ticks, hasLength(3));
        c.detach();
      });
    });

    // The remaining time is measured with a real stopwatch, so this case
    // runs on real time with a shorter interval and wide margins.
    test('a pause keeps the time left on the page', () async {
      final ticks = <int>[];
      final paused = <bool>[];
      final c = CarouselController(
        slideCount: 50,
        playing: true,
        interval: const Duration(milliseconds: 400),
        onPageChange: (e) => ticks.add(e.value),
      );
      c.addListener(() {
        if (paused.lastOrNull != c.paused) paused.add(c.paused);
      });
      c.attach();
      addTearDown(c.detach);
      await Future<void>.delayed(const Duration(milliseconds: 240));
      c.pause(CarouselPause.hover, true);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(ticks, isEmpty);
      c.pause(CarouselPause.hover, false);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(ticks, isEmpty);
      // About 160 ms were left; a full interval would still be running.
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(ticks, hasLength(1));
      expect(paused, [true, false]);
    });

    test('pauses stack: it resumes once every cause has gone', () {
      fakeAsync((time) {
        final (:c, :ticks) = timer();
        c.attach();
        c.pause(CarouselPause.hover, true);
        c.pause(CarouselPause.hidden, true);
        c.pause(CarouselPause.hover, false);
        time.elapse(const Duration(milliseconds: 2000));
        expect(ticks, isEmpty);
        expect(c.paused, isTrue);
        c.pause(CarouselPause.hidden, false);
        time.elapse(const Duration(milliseconds: 1000));
        expect(ticks, hasLength(1));
        c.detach();
      });
    });

    test('a page change gives the new page a full interval', () {
      fakeAsync((time) {
        final (:c, :ticks) = timer();
        c.attach();
        time.elapse(const Duration(milliseconds: 900));
        c.go(10);
        time.elapse(const Duration(milliseconds: 900));
        expect(ticks, isEmpty);
        time.elapse(const Duration(milliseconds: 100));
        expect(ticks, hasLength(1));
        c.detach();
      });
    });
  });

  group('controller', () {
    // Dart's controller knows its slide count, so it has pages before
    // measuring. Imperative calls name their reason; `step` defaults to the
    // button reasons the renderers use.
    test('pages before measuring, and reports why', () {
      final changes = <ValueChange<int, CarouselReason>>[];
      final c = CarouselController(slideCount: 3, onPageChange: changes.add);
      expect(c.step(1, reason: CarouselReason.imperative), isTrue);
      expect(c.page, 1);
      expect(changes.last.reason, CarouselReason.imperative);
      expect(c.step(-1), isTrue);
      expect(
        (changes.last.value, changes.last.reason),
        (0, CarouselReason.previous),
      );
      expect(c.step(-1), isFalse);
    });

    test('a canceled change stays on the page', () {
      final c = CarouselController(
        slideCount: 5,
        onPageChange: (change) => change.cancel(),
      );
      expect(c.go(2), isFalse);
      expect(c.page, 0);
    });

    // Dart's controller takes an int page, so 2.5 and NaN can't reach it from
    // code; the untyped way in is the observed setPage, which refuses them.
    test('a page between two pages goes nowhere', () {
      fakeAsync((async) {
        var heard = 0;
        final instance = carouselPrimitive.create(
          SdkCarouselOptions.declarative(id: 'c', onPageChange: (_) => heard++),
        );
        addTearDown(instance.dispose);
        for (var i = 0; i < 3; i++) {
          instance.mountPart('item').update(const {}, const {}, const {});
        }
        async.flushMicrotasks();
        final agent = carouselPrimitive.agentActions!(
          instance.context.options,
          instance.api,
        );
        expect(agent['setPage']!([2.5]), isFalse);
        expect(agent['setPage']!([double.nan]), isFalse);
        expect(instance.api.controller.page, 0);
        expect(heard, 0);
        expect(agent['setPage']!([1]), isTrue);
      });
    });

    test('paging by the user stops rotation, with the same reason', () {
      final changes = <ValueChange<bool, CarouselReason>>[];
      final c = CarouselController(
        slideCount: 3,
        playing: true,
        onPlayingChange: changes.add,
      );
      c.step(1, reason: CarouselReason.next);
      expect(c.playing, isFalse);
      expect(
        (changes.single.value, changes.single.reason),
        (false, CarouselReason.next),
      );
    });

    test("a controller's paging leaves rotation running", () {
      final c = CarouselController(slideCount: 3, playing: true);
      c.step(1, reason: CarouselReason.imperative);
      expect(c.playing, isTrue);
    });
  });

  test("before measuring, there's always a next page, no previous one on the "
      'first, and no progress', () {
    final controller = CarouselController(
      slideCount: 4,
      perPage: null,
      loop: true,
    );
    expect(controller.measuring, isTrue);
    expect(controller.canNext, isTrue);
    expect(controller.canPrevious, isFalse);
    expect(controller.progress, 0);
  });

  test("the root's state says whether there's a previous and a next page", () {
    final instance = carouselPrimitive.create(
      SdkCarouselOptions(
        id: 'c',
        controller: CarouselController(slideCount: 3),
      ),
    );
    addTearDown(instance.dispose);
    final root = instance.parts.root.resolve;
    expect((root(null).canPrevious, root(null).canNext), (false, true));
    instance.api.controller.step(1, reason: CarouselReason.imperative);
    expect(root(null).canPrevious, isTrue);
  });

  // Upstream's controller-swap.test.ts: Dart's `subscribe` is the
  // controller's own, and a detached Dart controller still answers.
  test("a controller's subscribers hear its instance attach, change and "
      'leave, and the next one too', () {
    final controller = CarouselController(slideCount: 3);
    var calls = 0;
    final stop = controller.subscribe(() => calls++);
    final first = carouselPrimitive.create(
      SdkCarouselOptions(id: 'first', controller: controller),
    )..api.attach();
    expect(calls, 1);
    controller.step(1, reason: CarouselReason.imperative);
    expect(calls, 2);
    expect(controller.canPrevious, isTrue);
    first.dispose();
    expect(calls, 3);
    final second = carouselPrimitive.create(
      SdkCarouselOptions(id: 'second', controller: controller),
    )..api.attach();
    addTearDown(second.dispose);
    second.api.controller.step(1, reason: CarouselReason.imperative);
    expect(calls, 5);
    stop();
    second.api.controller.step(-1, reason: CarouselReason.imperative);
    expect(calls, 5);
  });
}
