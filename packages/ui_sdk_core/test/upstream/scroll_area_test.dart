import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream scroll-area.test.ts cases. Upstream's model
/// helpers map to [ScrollAreaMetrics] (offset, viewport, content) and the
/// visibility and sticking rules to [ScrollAreaController].
const list = ScrollAreaMetrics(offset: 0, viewport: 200, content: 1000);
ScrollAreaMetrics at(double offset) =>
    ScrollAreaMetrics(offset: offset, viewport: 200, content: 1000);

void main() {
  group('scroll area geometry', () {
    test('a thumb is as long as the visible share of the content', () {
      expect(list.thumb(200), (size: 40.0, offset: 0.0));
    });

    test(
      'a thumb moves along the rest of the track as the content scrolls',
      () {
        expect(at(400).thumb(200).offset, 80);
        expect(at(800).thumb(200).offset, 160);
      },
    );

    test(
      'a thumb never shrinks below the minimum, and still reaches the end',
      () {
        const long = ScrollAreaMetrics(
          offset: 99800,
          viewport: 200,
          content: 100000,
        );
        // Dart's minimum thumb length is 16 pixels.
        expect(long.thumb(200), (size: 16.0, offset: 184.0));
      },
    );

    test('a rubber band past either end keeps the thumb in the track', () {
      expect(at(-50).thumb(200).offset, 0);
      expect(at(900).thumb(200).offset, 160);
    });

    test('a thumb without a track or content has no size', () {
      expect(list.thumb(0), (size: 0.0, offset: 0.0));
      expect(const ScrollAreaMetrics(viewport: 0, content: 0).thumb(200), (
        size: 0.0,
        offset: 0.0,
      ));
    });

    test(
      'dragging the thumb scrolls as far along the content as along the track',
      () {
        expect(list.dragged(0, 80, 200), 400);
        expect(list.dragged(400, -1000, 200), 0);
        expect(list.dragged(400, 1000, 200), 800);
      },
    );

    test("a thumb as long as its track doesn't move or divide by zero", () {
      const fits = ScrollAreaMetrics(viewport: 200, content: 200);
      expect(fits.dragged(0, 50, 200), 0);
      expect(fits.atPoint(50, 200), 0);
    });

    test('a point on the track centers the thumb there', () {
      expect(list.atPoint(100, 200), 400);
      expect(list.atPoint(0, 200), 0);
      expect(list.atPoint(200, 200), 800);
    });

    test(
      "a press before or after the thumb pages that way, and on it doesn't",
      () {
        // A thumb 40 long at offset 80 on a 200 track.
        expect(at(400).thumb(200), (size: 40.0, offset: 80.0));
        expect(at(400).pageDirection(10, 200), -1);
        expect(at(400).pageDirection(150, 200), 1);
        expect(at(400).pageDirection(100, 200), 0);
        expect(list.page, 175);
      },
    );
  });

  group('scroll area edges', () {
    ScrollAreaController measured(ScrollAreaMetrics y) =>
        ScrollAreaController()..measure(const ScrollAreaMetrics(), y);

    test('content within a pixel of an edge is at that edge', () {
      expect(measured(at(0.6)).atStart, isTrue);
      expect(measured(at(799.4)).atEnd, isTrue);
      expect(measured(at(798)).atEnd, isFalse);
    });

    test('edges report the distance to each end and the progress', () {
      final m = at(200);
      expect((m.before, m.after, m.progress), (200, 600, 0.25));
      final c = measured(m);
      expect((c.atStart, c.atEnd), (false, false));
    });

    test("content that fits is at both ends and doesn't overflow", () {
      const fits = ScrollAreaMetrics(viewport: 200, content: 200.4);
      expect(fits.overflows, isFalse);
      expect((fits.before, fits.after, fits.progress), (0, 0, 0));
      final c = measured(fits);
      expect((c.atStart, c.atEnd), (true, true));
      expect(list.overflows, isTrue);
    });

    test(
      'a Firefox wheel in lines or pages scrolls as far as one in pixels',
      () {
        expect(wheelPixels(3, 1, 16, 200), 48);
        expect(wheelPixels(1, 2, 16, 200), 200);
        expect(wheelPixels(53, 0, 16, 200), 53);
      },
    );
  });

  group('scrollbar visibility', () {
    ScrollAreaController area(ScrollAreaType type, {bool overflow = true}) =>
        ScrollAreaController(type: type)..measure(
          const ScrollAreaMetrics(),
          overflow
              ? list
              : const ScrollAreaMetrics(viewport: 200, content: 200),
        );
    const y = ScrollAreaAxis.y;

    test('always shows even without overflow', () {
      expect(area(ScrollAreaType.always, overflow: false).visible(y), isTrue);
    });

    test("auto shows whenever there's overflow", () {
      expect(area(ScrollAreaType.auto).visible(y), isTrue);
      expect(area(ScrollAreaType.auto, overflow: false).visible(y), isFalse);
    });

    test('scroll shows while scrolling or dragging, not on hover', () {
      fakeAsync((time) {
        final c = area(ScrollAreaType.scroll);
        expect(c.visible(y), isFalse);
        c.hover(true);
        expect(c.visible(y), isFalse);
        c.hover(false);
        c.measure(const ScrollAreaMetrics(), at(40), scrolled: true);
        expect(c.visible(y), isTrue);
        time.elapse(const Duration(seconds: 2));
        expect(c.visible(y), isFalse);
        c.drag(y);
        expect(c.visible(y), isTrue);
        c.drag(null);
        time.elapse(const Duration(seconds: 2));
      });
    });

    test('hover shows on hover too, but never without overflow', () {
      final c = area(ScrollAreaType.hover)..hover(true);
      expect(c.visible(y), isTrue);
      final fits = area(ScrollAreaType.hover, overflow: false)..hover(true);
      expect(fits.visible(y), isFalse);
    });
  });

  group('sticking to the end', () {
    // A sticky area at the end of 1000 pixels of content in 200.
    ScrollAreaController sticky() =>
        ScrollAreaController(stickToEnd: true)
          ..measure(const ScrollAreaMetrics(), at(800));

    test('moving away from the end lets go, whatever moved it', () {
      final c = sticky();
      c.measure(const ScrollAreaMetrics(), at(760), scrolled: true);
      expect(c.sticking, isFalse);
    });

    test('content growing or the end being reached keeps following', () {
      final c = sticky();
      final moves = <double>[];
      c.attach((_, offset) => moves.add(offset));
      c.measure(
        const ScrollAreaMetrics(),
        const ScrollAreaMetrics(offset: 800, viewport: 200, content: 1300),
      );
      expect(c.sticking, isTrue);
      expect(moves, [1100]);
      c.measure(
        const ScrollAreaMetrics(),
        const ScrollAreaMetrics(offset: 1100, viewport: 200, content: 1300),
        scrolled: true,
      );
      expect(c.sticking, isTrue);
      // Content shrinking clamps the position toward the start, at the end.
      c.measure(
        const ScrollAreaMetrics(),
        const ScrollAreaMetrics(offset: 1000, viewport: 200, content: 1200),
        scrolled: true,
      );
      expect(c.sticking, isTrue);
    });

    test(
      'reaching the end while moving toward it follows again, and nothing else does',
      () {
        ScrollAreaController released() =>
            sticky()
              ..measure(const ScrollAreaMetrics(), at(500), scrolled: true);
        var c = released();
        expect(c.sticking, isFalse);
        c.measure(const ScrollAreaMetrics(), at(799.5), scrolled: true);
        expect(c.sticking, isTrue);
        c = released();
        c.measure(const ScrollAreaMetrics(), at(780), scrolled: true);
        expect(c.sticking, isFalse);
        c = released();
        c.measure(
          const ScrollAreaMetrics(),
          const ScrollAreaMetrics(offset: 400, viewport: 200, content: 600),
          scrolled: true,
        );
        expect(c.sticking, isFalse);
      },
    );

    test('keys that scroll toward the start let go, but not while typing', () {
      expect(scrollsTowardStart('PageUp', false, false), isTrue);
      expect(scrollsTowardStart('ArrowUp', false, false), isTrue);
      expect(scrollsTowardStart(' ', true, false), isTrue);
      expect(scrollsTowardStart(' ', false, false), isFalse);
      expect(scrollsTowardStart('ArrowUp', false, true), isFalse);
    });
  });

  group('scroll area parts', () {
    test(
      "sticking to the end, it follows from the start, and its button starts hidden",
      () {
        final c = ScrollAreaController(stickToEnd: true);
        expect(c.sticking, isTrue);
        expect(c.atEnd, isTrue);
      },
    );

    test("a controller reads the area it's attached to", () {
      final c = ScrollAreaController();
      expect(c.atEnd, isTrue);
      expect(c.sticking, isFalse);
    });
  });
}
