import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('keyboard focus reveals a distant child inside the canvas', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final reasons = <ViewportReason>[];
    final c = CanvasViewportController(
      onChange: (event) => reasons.add(event.reason),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 300,
            height: 200,
            child: SdkCanvasViewport(
              label: 'Diagram',
              controller: c,
              child: SizedBox(
                width: 1000,
                height: 1000,
                child: Stack(
                  children: [
                    Positioned(
                      left: 700,
                      top: 650,
                      child: Focus(
                        focusNode: focus,
                        child: const SizedBox(
                          width: 40,
                          height: 30,
                          child: Text('Distant'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(reasons, contains(ViewportReason.focusIn));
    final target = tester.getRect(find.text('Distant'));
    final frame = tester.getRect(find.byType(SdkCanvasViewport)).deflate(24);
    expect(target.left, greaterThanOrEqualTo(frame.left));
    expect(target.top, greaterThanOrEqualTo(frame.top));
    expect(target.right, lessThanOrEqualTo(frame.right));
    expect(target.bottom, lessThanOrEqualTo(frame.bottom));
  });

  testWidgets(
    'canvas preserves child taps, pans from its background and zooms at the pointer',
    (tester) async {
      final c = CanvasViewportController();
      var taps = 0;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 400,
              height: 300,
              child: SdkCanvasViewport(
                label: 'Diagram',
                controller: c,
                child: GestureDetector(
                  onTap: () => taps++,
                  child: const SizedBox(
                    width: 60,
                    height: 40,
                    child: Text('Node'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final node = find.text('Node');
      await tester.tap(node);
      expect(taps, 1);
      expect(c.view.x, 0);
      final corner = tester.getTopLeft(find.byType(SdkCanvasViewport));
      final blank = corner + const Offset(200, 150);
      final drag = await tester.startGesture(blank);
      await drag.moveBy(const Offset(15, 20));
      await drag.up();
      await tester.pump();
      expect(c.view, (x: 15, y: 20, zoom: 1));
      expect(tester.getTopLeft(node), corner + const Offset(15, 20));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      final onNode = await tester.startGesture(tester.getCenter(node));
      await onNode.moveBy(const Offset(20, 0));
      await onNode.up();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(taps, 1);
      expect(c.view.x, 35);

      const shift = Offset(-8, -12);
      final mid = await tester.startGesture(
        tester.getCenter(node),
        kind: PointerDeviceKind.mouse,
        buttons: kMiddleMouseButton,
      );
      await mid.moveBy(shift);
      await mid.up();
      await tester.pump();
      expect(c.view.x, 27);
      expect(taps, 1);

      final point = (x: blank.dx, y: blank.dy);
      final anchor = c.toCanvas(point);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendEventToBinding(
        PointerScrollEvent(position: blank, scrollDelta: const Offset(0, -20)),
      );
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(c.view.zoom, greaterThan(1));
      expect(c.toScreen(anchor).x, closeTo(blank.dx, 1e-8));
      await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
      await tester.pump();
      expect(c.view.zoom, 1);
    },
  );
}
