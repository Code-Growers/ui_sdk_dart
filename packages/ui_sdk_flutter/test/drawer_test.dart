import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'a list keeps the drag and its release momentum with scroll expansion disabled',
    (tester) async {
      const low = DrawerSnap.pixels(240), high = DrawerSnap.pixels(320);
      final inner = ScrollController();
      final c = DrawerController<void, void>(
        points: [low, high],
        expandOnScroll: false,
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SdkDrawer<void, void>(
              title: 'Log',
              trigger: 'Open',
              controller: c,
              content: (_) => SizedBox(
                height: 120,
                child: ListView.builder(
                  controller: inner,
                  physics: const ClampingScrollPhysics(),
                  itemExtent: 40,
                  itemCount: 80,
                  itemBuilder: (_, i) => Text('Log row $i'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final g = await tester.startGesture(
        tester.getCenter(find.text('Log row 1')),
      );
      await g.moveBy(
        const Offset(0, -40),
        timeStamp: const Duration(milliseconds: 12),
      );
      await g.moveBy(
        const Offset(0, -30),
        timeStamp: const Duration(milliseconds: 24),
      );
      final released = inner.offset;
      expect(released, greaterThan(30));
      await g.up(timeStamp: const Duration(milliseconds: 26));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(inner.offset, greaterThan(released));
      expect(c.extent, 240);
      c.close();
      await tester.pumpAndSettle();
      inner.dispose();
    },
  );

  testWidgets(
    'right-edge RTL drawer closes after reaching the physical edge of a horizontal list',
    (tester) async {
      const low = DrawerSnap.pixels(240), high = DrawerSnap.pixels(320);
      final inner = ScrollController();
      final c = DrawerController<void, void>(
        side: DrawerSide.start,
        points: [low, high],
        initial: high,
        physics: const DrawerPhysics(touchSlop: 10),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SdkDrawer<void, void>(
              title: 'Items',
              trigger: 'Open',
              controller: c,
              content: (_) => SizedBox(
                height: 50,
                width: 160,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  controller: inner,
                  physics: const ClampingScrollPhysics(),
                  itemExtent: 40,
                  itemCount: 20,
                  itemBuilder: (_, i) => Text('Item $i'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      inner.jumpTo(inner.position.maxScrollExtent - 40);
      await tester.pump();
      final g = await tester.startGesture(
        tester.getCenter(find.byType(ListView)),
      );
      await g.moveBy(const Offset(75, 0));
      expect(inner.offset, inner.position.maxScrollExtent);
      expect(c.extent, 295);
      await g.cancel();
      await tester.pumpAndSettle();
      expect(c.extent, 320);
      c.close();
      await tester.pumpAndSettle();
      inner.dispose();
    },
  );

  testWidgets(
    'one drawer gesture expands, scrolls the inner list and returns across its edge',
    (tester) async {
      const low = DrawerSnap.pixels(240), high = DrawerSnap.pixels(320);
      final inner = ScrollController();
      final c = DrawerController<void, void>(
        points: [low, high],
        physics: const DrawerPhysics(touchSlop: 12),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SdkDrawer<void, void>(
              title: 'Log',
              trigger: 'Open',
              controller: c,
              content: (_) => SizedBox(
                height: 120,
                child: ListView.builder(
                  controller: inner,
                  physics: const ClampingScrollPhysics(),
                  itemExtent: 40,
                  itemCount: 40,
                  itemBuilder: (_, i) => Text('Log row $i'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Log row 1')),
      );
      await gesture.moveBy(const Offset(0, -52));
      expect(c.extent, 280);
      expect(inner.offset, 0);
      await gesture.moveBy(const Offset(0, -78));
      expect(c.extent, 320);
      expect(inner.offset, 38);
      await gesture.moveBy(const Offset(0, 60));
      expect(inner.offset, 0);
      expect(c.extent, 298);
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(c.extent, 240);
      c.setSnap(high);
      await tester.pumpAndSettle();
      inner.jumpTo(80);
      await tester.pump();
      final returning = await tester.startGesture(
        tester.getCenter(find.text('Log row 3')),
      );
      await returning.moveBy(const Offset(0, 52));
      expect(inner.offset, 40);
      expect(c.dragging, false);
      await returning.moveBy(const Offset(0, 70));
      expect(inner.offset, 0);
      expect(c.extent, 290);
      await returning.up();
      await tester.pumpAndSettle();
      c.close();
      await tester.pumpAndSettle();
      inner.dispose();
    },
  );

  testWidgets(
    'a tap that catches a settling drawer lets it go on to where it was heading',
    (tester) async {
      const low = DrawerSnap.pixels(120), high = DrawerSnap.pixels(300);
      final reasons = <DrawerSnapReason>[];
      final c = DrawerController<void, void>(
        points: [low, high],
        onSnapChange: (change) => reasons.add(change.reason),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SdkDrawer<void, void>(
              title: 'Files',
              trigger: 'Open',
              controller: c,
              content: (_) =>
                  const Column(children: [Text('Body'), SizedBox(height: 300)]),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
        // A flick up from the low snap point, caught early in its spring.
        c.startDrag();
        c.dragBy(-20);
        c.endDrag(velocity: -3);
        expect(c.snap, high);
        reasons.clear();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        expect(c.motion, isNotNull);
        await tester.tapAt(tester.getCenter(find.text('Body')), kind: kind);
        await tester.pumpAndSettle();
        expect((c.isOpen, c.snap, c.dragging), (true, high, false));
        expect(reasons, isEmpty, reason: '$kind');
        c.setSnap(low);
        await tester.pumpAndSettle();
      }
      c.close();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    "a mouse drag from a list's option doesn't move the drawer, and the option "
    'still takes a click',
    (tester) async {
      const low = DrawerSnap.pixels(220), high = DrawerSnap.pixels(420);
      final c = DrawerController<void, void>(
        points: [low, high],
        physics: const DrawerPhysics(touchSlop: 12, mouseSlop: 3),
      );
      final fruit = ListboxController(const [
        SelectOption('a', 'Apple'),
        SelectOption('c', 'Cherry'),
      ]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SdkDrawer<void, void>(
              title: 'Fruit',
              trigger: 'Open',
              controller: c,
              content: (_) => SdkListbox(label: 'Fruit', controller: fruit),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final cherry = tester.getCenter(find.text('Cherry'));
      final gesture = await tester.startGesture(
        cherry,
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();
      expect(c.dragging, isFalse);
      expect(c.snap, low);
      await gesture.moveBy(const Offset(0, -40));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(c.snap, low);
      // A press that moved is no tap in Flutter; one that stays is.
      await tester.tapAt(cherry, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(fruit.value, ['c']);
      c.close();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'drawer body drags respect pointer slop, buttons and opt-out content',
    (tester) async {
      const low = DrawerSnap.pixels(220), high = DrawerSnap.pixels(420);
      final c = DrawerController<void, void>(
        points: [low, high],
        physics: const DrawerPhysics(touchSlop: 12, mouseSlop: 3),
      );
      var taps = 0;
      var sliderMovement = 0.0;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SdkDrawer<void, void>(
              title: 'Log',
              trigger: 'Open',
              controller: c,
              content: (_) => Column(
                children: [
                  const Text('Body'),
                  GestureDetector(
                    onTap: () => taps++,
                    child: const Text('Button'),
                  ),
                  GestureDetector(
                    onVerticalDragUpdate: (event) =>
                        sliderMovement += event.delta.dy,
                    child: const Text('Drag control'),
                  ),
                  const SdkDrawerNoDrag(child: Text('Editor')),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      for (final kind in [
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
      ]) {
        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Body')),
          kind: kind,
        );
        await gesture.moveBy(const Offset(0, -2));
        expect(c.dragging, false);
        await gesture.moveBy(const Offset(0, -30));
        expect(c.extent, kind == PointerDeviceKind.mouse ? 249 : 240);
        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(c.snap, low);
      }
      await tester.tap(find.text('Button'));
      expect(taps, 1);
      for (final (target, kind) in [
        ('Button', PointerDeviceKind.mouse),
        ('Editor', PointerDeviceKind.touch),
      ]) {
        final gesture = await tester.startGesture(
          tester.getCenter(find.text(target)),
          kind: kind,
        );
        await gesture.moveBy(const Offset(0, -70));
        expect(c.dragging, false);
        await gesture.up();
      }
      final slider = await tester.startGesture(
        tester.getCenter(find.text('Drag control')),
      );
      await slider.moveBy(const Offset(0, -40));
      await slider.moveBy(const Offset(0, -20));
      expect(sliderMovement, lessThan(0));
      expect(c.extent, 220);
      await slider.up();
      final across = await tester.startGesture(
        tester.getCenter(find.text('Body')),
      );
      await across.moveBy(const Offset(40, -5));
      await across.moveBy(const Offset(0, -60));
      expect(c.dragging, false);
      await across.up();
      c.close();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'detached drawer outlet follows continuous expansion and the fade threshold',
    (tester) async {
      const low = DrawerSnap.pixels(100),
          mid = DrawerSnap.pixels(200),
          high = DrawerSnap.pixels(400);
      final c = DrawerController<void, void>(
        points: [low, mid, high],
        modalAbove: mid,
      )..measure(500, 500);
      late DrawerOutletState state;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, __) => SdkDrawerOutlet(
            controller: c,
            child: const Text('Page'),
            builder: (_, v, child) {
              state = v;
              return child;
            },
          ),
        ),
      );
      expect(state.open, isFalse);
      c.open();
      c.setSnap(mid);
      c.startDrag();
      c.dragBy(-100);
      await tester.pumpAndSettle();
      expect(state.progress, .75);
      expect(state.expand, .5);
      expect(state.dim, .5);
      c.close();
      await tester.pumpAndSettle();
      expect(state.progress, 0);
    },
  );

  testWidgets('a horizontal content snap follows the intrinsic panel width', (
    tester,
  ) async {
    final c = DrawerController<void, void>(
      side: DrawerSide.left,
      initialOpen: true,
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => SdkDrawer(
            controller: c,
            title: 'Report',
            trigger: 'Open',
            content: (_) => const SizedBox(width: 251, height: 40),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(c.extent, 251);
    c.close();
    await tester.pumpAndSettle();
  });
  testWidgets(
    'page stays interactive below the modal threshold and becomes modal above it',
    (tester) async {
      const small = DrawerSnap.pixels(150), large = DrawerSnap.pixels(300);
      final c = DrawerController<void, void>(
        points: [small, large],
        modalAbove: small,
      );
      var taps = 0;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff112233),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Column(
              children: [
                GestureDetector(
                  onTap: () => taps++,
                  child: const Text('Background'),
                ),
                SdkDrawer(
                  controller: c,
                  title: 'Report',
                  trigger: 'Open',
                  content: (_) => const Text('Details'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Background'));
      await tester.pump();
      expect(taps, 1);
      expect(c.isOpen, true);
      final base = find.byType(ModalBarrier).evaluate().length;
      c.setSnap(large);
      await tester.pumpAndSettle();
      expect(find.byType(ModalBarrier), findsNWidgets(base + 1));
      expect(c.isOpen, true);
      c.setSnap(small);
      await tester.pumpAndSettle();
      expect(find.byType(ModalBarrier), findsNWidgets(base));
      expect(c.isOpen, true);
      c.close();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'a touch on the drawer handle moves only the distance beyond slop',
    (tester) async {
      const low = DrawerSnap.pixels(100), high = DrawerSnap.pixels(280);
      final c = DrawerController<void, void>(
        points: [low, high],
        physics: const DrawerPhysics(touchSlop: 12),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SdkDrawer<void, void>(
              title: 'Logs',
              trigger: 'Open',
              controller: c,
              content: (_) => const Text('Ready'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Resize drawer')),
      );
      await gesture.moveBy(const Offset(0, -10));
      expect(c.dragging, false);
      await gesture.moveBy(const Offset(0, -7));
      expect(c.extent, 105);
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(c.extent, 100);
    },
  );
  testWidgets('grabbing a settling drawer starts from its rendered extent', (
    tester,
  ) async {
    final c = DrawerController<void, void>(
      points: const [DrawerSnap.pixels(120), DrawerSnap.pixels(300)],
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff333333),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkDrawer<void, void>(
            title: 'Logs',
            trigger: 'Open',
            controller: c,
            content: (_) => const Text('Ready'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final handle = find.text('Resize drawer');
    c.startDrag();
    c.dragBy(-110);
    await tester.pumpAndSettle();
    c.endDrag(cancel: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final shown = tester
        .getSize(
          find
              .ancestor(of: handle, matching: find.byType(AnimatedContainer))
              .first,
        )
        .height;
    expect(shown, inExclusiveRange(120, 230));
    final gesture = await tester.startGesture(tester.getCenter(handle));
    expect(c.dragging, true);
    expect(c.extent, closeTo(shown, .01));
    await gesture.moveBy(const Offset(0, -1));
    expect(c.extent, closeTo(shown + 1, .01));
    await gesture.cancel();
    await tester.pumpAndSettle();
  });
  testWidgets(
    'dragging the drawer handle changes snaps and close settles the route',
    (tester) async {
      const small = DrawerSnap.pixels(150), large = DrawerSnap.pixels(300);
      final c = DrawerController<void, void>(points: [small, large]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkDrawer<void, void>(
                controller: c,
                title: 'Build logs',
                trigger: 'Open logs',
                content: (_) => const Text('Ready'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open logs'));
      await tester.pumpAndSettle();
      await tester.drag(find.text('Resize drawer'), const Offset(0, -145));
      await tester.pumpAndSettle();
      expect(c.snap, large);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(c.isOpen, false);
    },
  );
}
