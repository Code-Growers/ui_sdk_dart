import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'a span follows the pointer to another track, resizes and cancels without losing focus',
    (tester) async {
      final changes = <SpanChange<String>>[];
      final c = SpansController<String>(
        step: 5,
        create: (s) =>
            TrackSpan(id: 'a', track: s.track, start: s.start, end: s.end),
        onChange: changes.add,
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff000000),
          builder: (_, _) => Center(
            child: SdkSpanBoard(
              label: 'Week',
              tracks: ['Mon', 'Tue'],
              controller: c,
              autoScroll: false,
              trackSize: (_) => const Size(100, 100),
              spanBuilder: (s) => Stack(
                key: ValueKey(s.id),
                children: [
                  const Positioned(
                    top: 0,
                    left: 0,
                    width: 20,
                    height: 6,
                    child: SdkSpanHandle(
                      edge: SpanEdge.start,
                      child: SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(SdkSpanBoard<String>));
      Future<void> drag(Offset from, Offset to) async {
        final g = await tester.startGesture(origin + from);
        await g.moveTo(origin + to);
        await tester.pump();
        await g.up();
        await tester.pump();
      }

      await drag(const Offset(2, 12), const Offset(5, 35));
      expect(c.value.single.start, 10);
      expect(c.value.single.end, 35);
      final item = find.byKey(const ValueKey('a'));
      final focus = Focus.of(tester.element(item))..requestFocus();
      await tester.pump();
      await drag(const Offset(30, 20), const Offset(135, 45));
      expect(c.value.single.track, 'Tue');
      expect(c.value.single.start, 35);
      expect(focus.hasPrimaryFocus, true);
      expect(tester.getTopLeft(item) - origin, const Offset(100, 35));
      await drag(const Offset(103, 37), const Offset(104, 20));
      expect(c.value.single.start, 20);
      expect(c.value.single.end, 60);
      final g = await tester.startGesture(origin + const Offset(150, 30));
      await g.moveTo(origin + const Offset(50, 20));
      await tester.pump();
      expect(c.spans.single.track, 'Mon');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await g.up();
      await tester.pump();
      expect(c.value.single.track, 'Tue');
      expect(changes.map((e) => e.action), [
        SpanAction.draw,
        SpanAction.move,
        SpanAction.resize,
      ]);
      expect(focus.hasPrimaryFocus, true);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(c.value.single.track, 'Mon');
      expect(focus.hasPrimaryFocus, true);
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      expect(c.value, isEmpty);
    },
  );
  testWidgets(
    'empty track taps use click size while taps on a child keep its own activation',
    (tester) async {
      var taps = 0;
      final c = SpansController<String>(
        clickSize: 20,
        create: (s) =>
            TrackSpan(id: 'x', track: s.track, start: s.start, end: s.end),
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: SdkSpanBoard(
              label: 'Track',
              controller: c,
              tracks: ['Only'],
              trackSize: (_) => const Size(100, 100),
              spanBuilder: (_) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(SdkSpanBoard<String>));
      await tester.tapAt(origin + const Offset(30, 20));
      await tester.pump();
      expect(c.value.single.end, 40);
      await tester.tapAt(origin + const Offset(30, 25));
      await tester.pump();
      expect(taps, 1);
      final g = await tester.startGesture(origin + const Offset(30, 25));
      await g.moveBy(const Offset(0, 20));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await g.up();
      expect(c.draftId, isNull);
      expect(c.value.single.start, 20);
    },
  );

  testWidgets(
    'a stationary drag near a scrolling edge keeps extending its draft',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final c = SpansController<String>(
        create: (s) =>
            TrackSpan(id: 'range', track: s.track, start: s.start, end: s.end),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff000000),
          builder: (_, _) => Center(
            child: SizedBox(
              width: 100,
              height: 140,
              child: SingleChildScrollView(
                controller: scroll,
                child: SdkSpanBoard(
                  label: 'Day',
                  controller: c,
                  tracks: ['A'],
                  trackSize: (_) => const Size(100, 500),
                  spanBuilder: (_) => const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(SingleChildScrollView));
      final g = await tester.startGesture(origin + const Offset(50, 20));
      await g.moveTo(origin + const Offset(50, 135));
      final first = c.spans.single.end;
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(scroll.offset, greaterThan(0));
      expect(c.spans.single.end, greaterThan(first));
      await g.up();
      final offset = scroll.offset;
      await tester.pump(const Duration(milliseconds: 50));
      expect(scroll.offset, offset);
      expect(c.value.single.end, greaterThan(first));
    },
  );
}
