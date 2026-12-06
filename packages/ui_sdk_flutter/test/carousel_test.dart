import 'package:flutter/gestures.dart'
    show PointerDeviceKind, PointerScrollEvent;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'a page counter outside the carousel follows mount, paging and removal',
    (tester) async {
      final c = CarouselController(slideCount: 3);
      late StateSetter refresh;
      var show = true;
      final stop = c.subscribe(() => refresh(() {}));
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => StatefulBuilder(
            builder: (_, rebuild) {
              refresh = rebuild;
              return Column(
                children: [
                  Text(
                    c.attached
                        ? 'Page ${c.page + 1} of ${c.pageCount}'
                        : 'No carousel',
                  ),
                  if (show)
                    SdkCarousel(
                      label: 'Photos',
                      controller: c,
                      slideBuilder: (i) => Text('Photo $i'),
                    ),
                ],
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Page 1 of 3'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Page 2 of 3'), findsOneWidget);
      refresh(() => show = false);
      await tester.pumpAndSettle();
      expect(find.text('No carousel'), findsOneWidget);
      stop();
    },
  );

  testWidgets(
    'Tab enters the visible slide and visits disabled boundary controls',
    (tester) async {
      final before = FocusNode(), link = FocusNode();
      addTearDown(before.dispose);
      addTearDown(link.dispose);
      final changes = <int>[];
      final c = CarouselController(
        slideCount: 2,
        onPageChange: (e) => changes.add(e.value),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff000000),
          builder: (_, _) => Column(
            children: [
              Focus(focusNode: before, child: const Text('Before')),
              SdkCarousel(
                label: 'Slides',
                controller: c,
                showPlay: false,
                slideBuilder: (i) => Focus(
                  focusNode: i == 0 ? link : null,
                  child: Text('Link $i'),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      before.requestFocus();
      await tester.pump();
      Future<void> tab() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }

      c.setPlaying(true);
      await tester.tap(find.text('Link 0'), kind: PointerDeviceKind.mouse);
      link.requestFocus();
      await tester.pump();
      expect(c.playing, true);
      before.requestFocus();
      await tester.pump();
      await tab();
      expect(link.hasPrimaryFocus, true);
      expect(c.playing, false);
      c.setPlaying(true);
      await tab();
      expect(
        Focus.of(tester.element(find.text('Previous'))).hasPrimaryFocus,
        true,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(changes, isEmpty);
      expect(c.playing, true);
      await tab();
      expect(Focus.of(tester.element(find.text('Next'))).hasPrimaryFocus, true);
      await tab();
      expect(
        Focus.of(tester.element(find.text('Page 1'))).hasPrimaryFocus,
        true,
      );
      link.canRequestFocus = false;
      before.requestFocus();
      await tester.pump();
      await tab();
      final viewport = Focus.of(tester.element(find.byType(PageView)));
      expect(viewport.hasPrimaryFocus, true);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(changes, [1]);
    },
  );

  for (final measured in [false, true]) {
    testWidgets(
      'crossing a layout breakpoint retains slide content and releases a held touch (measured=$measured)',
      (tester) async {
        final c = CarouselController(
          slideCount: 4,
          loop: true,
          variableSize: measured,
          interval: const Duration(milliseconds: 350),
        );
        Widget scene(double width) => Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: width,
              child: LayoutBuilder(
                builder: (_, box) => SdkCarousel(
                  label: 'Slides',
                  controller: c,
                  disabled: box.maxWidth >= 400,
                  slideExtent: (_) => 200,
                  slideBuilder: (i) => Text('Slide $i'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpWidget(scene(500));
        await tester.pumpAndSettle();
        expect(find.text('Next'), findsNothing);
        final slide = tester.element(find.text('Slide 0'));
        await tester.pumpWidget(scene(200));
        await tester.pumpAndSettle();
        expect(find.text('Next'), findsOneWidget);
        expect(tester.element(find.text('Slide 0')), same(slide));
        final viewport = measured
            ? find.byType(SingleChildScrollView)
            : find.byType(PageView);
        final finger = await tester.startGesture(tester.getCenter(viewport));
        c.setPlaying(true);
        expect(c.paused, true);
        await tester.pumpWidget(scene(500));
        await tester.pump(const Duration(seconds: 1));
        expect(c.disabled, true);
        expect(c.page, 0);
        expect(find.text('Next'), findsNothing);
        expect(tester.element(find.text('Slide 0')), same(slide));
        await finger.up();
        await tester.pumpWidget(scene(200));
        await tester.pump();
        expect(c.disabled, false);
        expect(c.paused, false);
        await tester.pump(const Duration(milliseconds: 350));
        expect(c.page, 1);
        c.setPlaying(false);
        await tester.pumpAndSettle();
        expect(c.page, 1);
      },
    );
  }

  testWidgets(
    'a peeking slide leaves focus and semantics until tapped, then its own action works',
    (tester) async {
      final nodes = List.generate(4, (_) => FocusNode());
      addTearDown(() {
        for (final node in nodes) {
          node.dispose();
        }
      });
      final actions = <int>[], changes = <CarouselReason?>[];
      final c = CarouselController(
        slideCount: 4,
        variableSize: true,
        onPageChange: (event) => changes.add(event.reason),
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 200,
              child: SdkCarousel(
                label: 'Slides',
                controller: c,
                slideExtent: (_) => 165,
                slideBuilder: (i) => Focus(
                  focusNode: nodes[i],
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => actions.add(i),
                    child: Text('Open $i'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byType(SingleChildScrollView));
      expect(nodes[0].canRequestFocus, isTrue);
      expect(nodes[1].canRequestFocus, isFalse);
      bool accessible(int i) => tester.semantics
          .simulatedAccessibilityTraversal()
          .any((node) => node.label.contains('Open $i'));
      expect(accessible(0), isTrue);
      expect(accessible(1), isFalse);
      await tester.tapAt(Offset(rect.right - 12, rect.center.dy));
      await tester.pumpAndSettle();
      expect(changes, [CarouselReason.itemPress]);
      expect(c.page, 1);
      expect(actions, isEmpty);
      expect(nodes[1].canRequestFocus, isTrue);
      expect(accessible(1), isTrue);
      nodes[1].requestFocus();
      await tester.pump();
      c.go(2);
      await tester.pumpAndSettle();
      expect(nodes[1].hasPrimaryFocus, isTrue);
      expect(nodes[1].canRequestFocus, isTrue);
      nodes[2].requestFocus();
      await tester.pumpAndSettle();
      expect(nodes[1].canRequestFocus, isFalse);
      await tester.tapAt(rect.center);
      expect(actions, [2]);
    },
  );

  for (final measured in [false, true]) {
    testWidgets(
      'desktop dragging pages without activating the pressed slide (measured=$measured)',
      (tester) async {
        final taps = <int>[];
        final c = CarouselController(slideCount: 4, variableSize: measured);
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 200,
                child: SdkCarousel(
                  label: 'Slides',
                  controller: c,
                  slideExtent: (_) => 200,
                  slideBuilder: (i) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps.add(i),
                    child: Text('Slide $i'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final view = measured
            ? find.byType(SingleChildScrollView)
            : find.byType(PageView);
        await tester.tapAt(
          tester.getCenter(view),
          kind: PointerDeviceKind.mouse,
        );
        expect(taps, [0]);
        for (final (page, kind) in [
          (1, PointerDeviceKind.mouse),
          (2, PointerDeviceKind.stylus),
        ]) {
          final start = tester.getCenter(view) + const Offset(70, 0);
          final gesture = await tester.startGesture(start, kind: kind);
          await gesture.moveBy(const Offset(-35, 0));
          await tester.pump(const Duration(milliseconds: 80));
          await gesture.moveBy(const Offset(-130, 0));
          await tester.pump(const Duration(milliseconds: 250));
          await gesture.up();
          await tester.pumpAndSettle();
          expect(c.page, page);
          expect(taps, [0]);
        }
      },
    );
    testWidgets(
      'keyboard paging transfers slide focus and leaves controls outside the viewport alone (measured=$measured)',
      (tester) async {
        final first = FocusNode();
        addTearDown(first.dispose);
        final changes = <int>[];
        final c = CarouselController(
          slideCount: 6,
          variableSize: measured,
          onPageChange: (e) => changes.add(e.value),
        );
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 200,
                child: SdkCarousel(
                  label: 'Slides',
                  controller: c,
                  slideExtent: (_) => 200,
                  slideBuilder: (i) => Focus(
                    focusNode: i == 0 ? first : null,
                    child: Text('Slide $i'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        first.requestFocus();
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        expect(changes, isEmpty);
        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.pumpAndSettle();
        expect(changes, [5]);
        expect(
          Focus.of(tester.element(find.text('Slide 5')))
              .parent!
              .hasPrimaryFocus,
          isTrue,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(changes, [5, 4]);
        expect(
          Focus.of(tester.element(find.text('Slide 4')))
              .parent!
              .hasPrimaryFocus,
          isTrue,
        );
        Focus.of(tester.element(find.text('Next'))).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.home);
        await tester.pumpAndSettle();
        expect(changes, [5, 4]);
      },
    );

    testWidgets(
      'seven Next presses animate forward around five slides (measured=$measured)',
      (tester) async {
        final completed = <int>[];
        final c = CarouselController(
          slideCount: 5,
          variableSize: measured,
          loop: true,
          onPageChangeComplete: completed.add,
        );
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 160,
                child: SdkCarousel(
                  label: 'Slides',
                  controller: c,
                  slideExtent: (i) => 140.0 + i * 10,
                  slideBuilder: (i) => ColoredBox(
                    key: ValueKey('slide-$i'),
                    color: const Color(0xFFEEEEEE),
                    child: Text('Slide $i'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final viewport = measured
            ? find.byType(SingleChildScrollView)
            : find.byType(PageView);
        final edge = tester.getTopLeft(viewport).dx + .1;
        var last = 0.0, distance = 0.0, backward = 0.0, intermediate = 0;
        void sample() {
          for (var i = 0; i < 5; i++) {
            final finder = find.byKey(ValueKey('slide-$i'));
            if (finder.evaluate().isEmpty) continue;
            final r = tester.getRect(finder);
            if (r.left > edge || r.right <= edge) continue;
            final value = i + (edge - r.left) / r.width;
            final delta = (value - last + 2.5) % 5 - 2.5;
            if (delta < 0) backward -= delta;
            distance += delta;
            if ((value - value.round()).abs() > .02) intermediate++;
            last = value;
            return;
          }
          fail('The leading edge of the viewport must stay covered by a slide');
        }

        for (var i = 0; i < 7; i++) {
          await tester.tap(find.text('Next'));
          await tester.pump();
          for (var frame = 0; frame < 5; frame++) {
            await tester.pump(const Duration(milliseconds: 16));
            sample();
          }
        }
        for (var frame = 0; frame < 100 && completed.isEmpty; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          sample();
        }
        expect(completed, [2]);
        expect(intermediate, greaterThan(5));
        expect(distance, closeTo(7, .03));
        expect(c.progress, closeTo(2 / 5, .001));
        expect(backward, lessThan(.10));
      },
    );

    testWidgets(
      'touch catches a page spring and settles on release (measured=$measured)',
      (tester) async {
        final completed = <int>[];
        final c = CarouselController(
          slideCount: 6,
          variableSize: measured,
          onPageChangeComplete: completed.add,
        );
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 200,
                child: SdkCarousel(
                  label: 'Slides',
                  controller: c,
                  slideExtent: (_) => 200,
                  slideBuilder: (i) => Text('Slide $i'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final viewport = measured
            ? find.byType(SingleChildScrollView)
            : find.byType(PageView);
        final track = measured
            ? tester.widget<SingleChildScrollView>(viewport).controller!
            : tester.widget<PageView>(viewport).controller!;
        c.go(5);
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 70));
        final offset = track.offset;
        expect(offset, inExclusiveRange(10, 900));
        final first = await tester.startGesture(tester.getCenter(viewport));
        final second = await tester.startGesture(
          tester.getCenter(viewport) + const Offset(10, 0),
        );
        await tester.pump(const Duration(milliseconds: 1000));
        expect(track.offset, closeTo(offset, 1));
        expect(completed, isEmpty);
        await first.up();
        await tester.pump(const Duration(milliseconds: 300));
        expect(track.offset, closeTo(offset, 1));
        expect(completed, isEmpty);
        await second.cancel();
        await tester.pumpAndSettle();
        final nearest = (offset / 200).round();
        expect(c.page, nearest);
        expect(track.offset, closeTo(nearest * 200, 1));
        expect(completed, [nearest]);
      },
    );

    testWidgets(
      'a page spring retargets mid-flight and reduced motion settles immediately (measured=$measured)',
      (tester) async {
        final completed = <int>[];
        final c = CarouselController(
          slideCount: 5,
          variableSize: measured,
          onPageChangeComplete: completed.add,
        );
        Widget view(bool reduced) => MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 200,
                child: SdkCarousel(
                  label: 'Slides',
                  controller: c,
                  slideExtent: (_) => 200,
                  slideBuilder: (i) => Text('Slide $i'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpWidget(view(false));
        await tester.pumpAndSettle();
        final track = measured
            ? tester
                  .widget<SingleChildScrollView>(
                    find.byType(SingleChildScrollView),
                  )
                  .controller!
            : tester.widget<PageView>(find.byType(PageView)).controller!;
        c.go(3);
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 70));
        expect(track.offset, greaterThan(0));
        expect(track.offset, lessThan(600));
        expect(completed, isEmpty);
        c.go(1);
        await tester.pumpAndSettle();
        expect(track.offset, closeTo(200, 1));
        expect(completed, [1]);
        await tester.pumpWidget(view(true));
        c.go(4);
        await tester.pump();
        expect(track.offset, closeTo(800, 1));
        expect(completed, [1, 4]);
        expect(c.progress, 1);
        await tester.pumpWidget(const SizedBox());
        expect(c.progress, 0);
      },
    );
  }

  testWidgets(
    'a stationary touch pauses rotation even with drag disabled and the last release resumes it',
    (tester) async {
      final c = CarouselController(
        slideCount: 3,
        drag: false,
        playing: true,
        interval: const Duration(milliseconds: 350),
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 200,
              child: SdkCarousel(
                label: 'Slides',
                controller: c,
                slideBuilder: (i) => Text('Slide $i'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final offset = tester.getCenter(find.byType(PageView));
      final first = await tester.startGesture(offset);
      final second = await tester.startGesture(offset + const Offset(10, 0));
      await tester.pump(const Duration(seconds: 1));
      expect((c.playing, c.paused, c.page), (true, true, 0));
      await first.up();
      await tester.pump(const Duration(seconds: 1));
      expect((c.paused, c.page), (true, 0));
      await second.cancel();
      expect(c.paused, isFalse);
      await tester.pump(const Duration(milliseconds: 350));
      expect(c.page, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'only the final requested page completes and changing controllers cancels queued position updates',
    (tester) async {
      final results = <int>[], replacementResults = <int>[];
      final first = CarouselController(
        slideCount: 5,
        onPageChangeComplete: results.add,
      );
      final second = CarouselController(
        slideCount: 5,
        initial: 1,
        onPageChangeComplete: replacementResults.add,
      );
      Widget view(CarouselController c) => Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 200,
            child: SdkCarousel(
              label: 'Slides',
              controller: c,
              slideBuilder: (i) => Text('Slide $i'),
            ),
          ),
        ),
      );
      await tester.pumpWidget(view(first));
      await tester.pumpAndSettle();
      first.go(2);
      first.go(3);
      first.go(2);
      await tester.pumpAndSettle();
      expect(results, [2]);
      first.go(4);
      await tester.pumpWidget(view(second));
      await tester.pumpAndSettle();
      expect(results, [2]);
      expect(replacementResults, isEmpty);
      expect(
        tester.widget<PageView>(find.byType(PageView)).controller!.page,
        closeTo(1, .01),
      );
      second.go(0);
      await tester.pumpAndSettle();
      expect(replacementResults, [0]);
    },
  );

  for (final measured in [false, true]) {
    testWidgets(
      'hidden slides keep source indexes as pages regroup (measured=$measured)',
      (tester) async {
        final c = CarouselController(
          slideCount: 5,
          variableSize: measured,
          perPage: 2,
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            builder: (_, _) => Center(
              child: SizedBox(
                width: 240,
                child: SdkCarousel(
                  label: 'Slides',
                  controller: c,
                  slideExtent: (_) => 120,
                  slideBuilder: (i) => Text('Slide $i'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        c.setVisibleSlides([0, 2, 3, 4]);
        await tester.pumpAndSettle();
        expect(c.pageCount, 2);
        expect(c.slidesOnPage(0), [0, 2]);
        expect(find.text('Slide 1'), findsNothing);
        expect(
          find.bySemanticsLabel(RegExp(r'^2 of 4(?:\n|$)')),
          findsOneWidget,
        );
        c.go(1);
        await tester.pumpAndSettle();
        expect(c.slidesOnPage(c.page), [3, 4]);
      },
    );
  }

  for (final free in [false, true]) {
    testWidgets(
      'measured track scroll wraps from variable first to last slide (free drag $free)',
      (tester) async {
        final c = CarouselController(
          slideCount: 5,
          dragFree: free,
          loop: true,
          variableSize: true,
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            builder: (_, __) => Center(
              child: SizedBox(
                width: 120,
                child: SdkCarousel(
                  controller: c,
                  label: 'Slides',
                  slideExtent: (i) => [100.0, 110, 120, 90, 110][i].toDouble(),
                  slideBuilder: (i) => Text('Slide $i'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(c.rotatesMeasuredTrack, true);
        final pos = tester
            .state<ScrollableState>(find.byType(Scrollable))
            .position;
        pos.jumpTo(pos.pixels - (free ? 90 : 110));
        await tester.pumpAndSettle();
        expect(c.page, 4);
        expect(pos.pixels, closeTo(c.offsetFor(120) + (free ? 20 : 0), 1));
      },
    );
  }
  testWidgets('page drag wraps through both ends of a looping track', (
    tester,
  ) async {
    final c = CarouselController(slideCount: 4, loop: true);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => Center(
          child: SizedBox(
            width: 250,
            child: SdkCarousel(
              controller: c,
              label: 'Slides',
              slideBuilder: (i) => Text('Slide $i'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(215, 0));
    await tester.pumpAndSettle();
    expect(c.page, 3);
    await tester.drag(find.byType(PageView), const Offset(-215, 0));
    await tester.pumpAndSettle();
    expect(c.page, 0);
  });
  testWidgets(
    'a centered loop with slides under half the viewport wide starts on the first slide',
    (tester) async {
      final changes = <int>[];
      final c = CarouselController(
        slideCount: 6,
        loop: true,
        align: CarouselAlign.center,
        variableSize: true,
        onPageChange: (change) => changes.add(change.value),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff111111),
          builder: (_, __) => Center(
            child: SizedBox(
              width: 500,
              child: SdkCarousel(
                label: 'Slides',
                controller: c,
                slideBuilder: (i) =>
                    SizedBox(width: 200, child: Text('Slide $i')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(c.page, 0);
      expect(changes, isEmpty);
      final view = tester.getRect(find.byType(Scrollable));
      final first = tester.getRect(
        find
            .ancestor(of: find.text('Slide 0'), matching: find.byType(SizedBox))
            .first,
      );
      expect(first.left, greaterThanOrEqualTo(view.left - .5));
      expect(first.right, lessThanOrEqualTo(view.right + .5));
      expect(first.center.dx - view.center.dx, closeTo(0, 1));
    },
  );
  testWidgets('variable slides use measured extents to group pages', (
    tester,
  ) async {
    final c = CarouselController(slideCount: 4, perPage: null);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff111111),
        builder: (_, __) => Center(
          child: SizedBox(
            width: 250,
            child: SdkCarousel(
              label: 'Slides',
              controller: c,
              slideBuilder: (i) => SizedBox(
                width: [80.0, 130, 140, 110][i].toDouble(),
                child: Text('Slide $i'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(c.pageCount, 2);
    expect(c.slidesOnPage(1), [2, 3]);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(position.pixels, 210);
  });
  testWidgets(
    'buttons, swipes and wheel scrolling report their page change reason',
    (tester) async {
      final reasons = <CarouselReason?>[];
      final c = CarouselController(
        slideCount: 3,
        onPageChange: (event) => reasons.add(event.reason),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, __) => Center(
            child: SizedBox(
              width: 300,
              child: SdkCarousel(
                label: 'Artifacts',
                controller: c,
                slideBuilder: (i) => Text('Artifact $i'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(c.page, 1);
      await tester.drag(find.byType(PageView), const Offset(-255, 0));
      await tester.pumpAndSettle();
      expect(c.page, 2);
      final viewport = find.byType(PageView);
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(viewport),
          scrollDelta: const Offset(-600, 0),
        ),
      );
      await tester.pumpAndSettle();
      expect(c.page, 0);
      expect(reasons, [
        CarouselReason.next,
        CarouselReason.swipe,
        CarouselReason.scroll,
      ]);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
