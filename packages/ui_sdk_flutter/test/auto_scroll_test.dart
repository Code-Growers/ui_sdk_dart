import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'the primary page scrolls from the view edge outside the list and resets between drags',
    (tester) async {
      final page = ScrollController(), key = GlobalKey();
      await tester.pumpWidget(
        PrimaryScrollController(
          controller: page,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  width: 200,
                  height: 300,
                  child: SingleChildScrollView(
                    key: key,
                    primary: true,
                    child: const SizedBox(height: 2000, width: 200),
                  ),
                ),
                const Positioned(
                  bottom: 0,
                  right: 0,
                  width: 100,
                  height: 40,
                  child: ColoredBox(color: Color(0xff123456)),
                ),
              ],
            ),
          ),
        ),
      );
      final events = <double>[];
      final scroll = SdkDragAutoScroller(
        context: key.currentContext!,
        onScroll: (distances) => events.add(distances.single.y),
      );
      addTearDown(scroll.stop);
      for (var i = 0; i < 2; i++) {
        scroll.update(780, 600);
        await tester.pump();
        await tester.pump();
        scroll.stop();
      }
      expect(events, [18, 36, 18, 36]);
      expect(page.offset, 72);
    },
  );

  testWidgets('a drag scrolls nested lists on independent axes', (
    tester,
  ) async {
    final outer = ScrollController(), inner = ScrollController();
    final list = GlobalKey(),
        events = <List<AutoScrollDistance<ScrollPosition>>>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            height: 190,
            child: SingleChildScrollView(
              controller: outer,
              child: Column(
                children: [
                  SizedBox(
                    key: list,
                    height: 190,
                    child: SingleChildScrollView(
                      controller: inner,
                      scrollDirection: Axis.horizontal,
                      child: const SizedBox(width: 600, height: 190),
                    ),
                  ),
                  const SizedBox(height: 900),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final scroll = SdkDragAutoScroller(
      context: list.currentContext!,
      onScroll: events.add,
    );
    addTearDown(scroll.stop);
    scroll.update(197, 187);
    await tester.pump();
    expect(inner.offset, greaterThan(0));
    expect(outer.offset, greaterThan(0));
    expect(events.single, [
      (scroller: inner.position, x: inner.offset, y: 0.0),
      (scroller: outer.position, x: 0.0, y: outer.offset),
    ]);
    scroll.stop();
    final stopped = inner.offset;
    await tester.pump();
    expect(inner.offset, stopped);
  });

  testWidgets('vertical nested lists consume the same axis innermost first', (
    tester,
  ) async {
    final outer = ScrollController(),
        inner = ScrollController(),
        key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            height: 200,
            child: SingleChildScrollView(
              controller: outer,
              child: Column(
                children: [
                  SizedBox(
                    key: key,
                    height: 190,
                    child: SingleChildScrollView(
                      controller: inner,
                      child: const SizedBox(height: 500, width: 200),
                    ),
                  ),
                  const SizedBox(height: 500),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final scroll = SdkDragAutoScroller(context: key.currentContext!);
    addTearDown(scroll.stop);
    scroll.update(100, 185);
    await tester.pump();
    expect(inner.offset, greaterThan(0));
    expect(outer.offset, 0);
    inner.jumpTo(inner.position.maxScrollExtent);
    await tester.pump();
    expect(outer.offset, greaterThan(0));
  });

  testWidgets(
    'a held drag uses sticky insets, continues into blank space and stops over another target',
    (tester) async {
      final list = ScrollController(initialScrollOffset: 500);
      final key = GlobalKey(), ignored = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ColoredBox(
            color: const Color(0xffffffff),
            child: Stack(
              children: [
                Positioned(
                  left: 50,
                  top: 100,
                  width: 200,
                  height: 200,
                  child: SingleChildScrollView(
                    key: key,
                    controller: list,
                    child: const SizedBox(width: 200, height: 1400),
                  ),
                ),
                const Positioned(
                  left: 50,
                  top: 30,
                  width: 200,
                  height: 40,
                  child: ColoredBox(color: Color(0xff000000)),
                ),
                Positioned(
                  left: 50,
                  top: 100,
                  width: 200,
                  height: 200,
                  child: IgnorePointer(
                    key: ignored,
                    ignoring: false,
                    child: const ColoredBox(color: Color(0xff123456)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      final preview =
          ignored.currentContext!.findRenderObject()! as RenderIgnorePointer;
      final scroll = SdkDragAutoScroller(
        context: key.currentContext!,
        inset: (_) => const ViewportPadding(top: 40),
        ignore: () => preview,
      );
      addTearDown(scroll.stop);
      Future<void> move(double x, double y) async {
        scroll.update(x, y);
        await tester.pump();
      }

      await move(150, 180);
      expect(list.offset, lessThan(500));
      expect(preview.ignoring, false);
      await move(150, 85);
      final before = list.offset;
      await tester.pump();
      expect(list.offset, before - 18);
      final settled = list.offset;
      await move(280, 85);
      expect(list.offset, settled);
      await move(150, 200);
      await move(150, 50);
      expect(list.offset, settled);
      await move(150, -30);
      expect(list.offset, settled);
      await move(150, 200);
      await move(150, -30);
      expect(list.offset, settled - 18);
      scroll.stop();
      await move(150, -30);
      expect(list.offset, settled - 18);
    },
  );

  testWidgets(
    'a reversed horizontal list reports physical displacement and stops from its callback',
    (tester) async {
      final c = ScrollController(initialScrollOffset: 100), key = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              key: key,
              width: 200,
              height: 100,
              child: SingleChildScrollView(
                controller: c,
                scrollDirection: Axis.horizontal,
                child: const SizedBox(width: 500, height: 100),
              ),
            ),
          ),
        ),
      );
      final events = <double>[];
      late SdkDragAutoScroller scroll;
      scroll = SdkDragAutoScroller(
        context: key.currentContext!,
        onScroll: (distances) {
          events.add(distances.single.x);
          scroll.stop();
        },
      );
      scroll.update(0, 50);
      await tester.pump();
      expect(events, [-18]);
      expect(c.offset, 118);
      await tester.pump();
      expect(c.offset, 118);
    },
  );
}
