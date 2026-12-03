import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'empty-space draw, nested handles and body drag share box geometry',
    (tester) async {
      final changes = <BoxResizeReason>[];
      final c = ResizeController(
        limits: (_) => const ResizeLimits(max: (width: 200, height: 200)),
        onChange: (event) => changes.add(event.reason),
      );
      final focus = FocusNode();
      addTearDown(focus.dispose);
      const body = Key('body'), edge = Key('edge');
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkDrawSurface(
            label: 'Board',
            controller: c,
            newKey: () => 'item',
            child: Stack(
              children: [
                SdkResizeBox(
                  boxKey: 'item',
                  controller: c,
                  label: 'Card',
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(key: body, color: Color(0xff204080)),
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: 10,
                        child: SdkResizeHandle(
                          boxKey: 'item',
                          controller: c,
                          handle: ResizeHandle.w,
                          label: 'Left edge',
                          focusNode: focus,
                          child: const ColoredBox(
                            key: edge,
                            color: Color(0xff123456),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.byKey(body), findsNothing);
      final draw = await tester.startGesture(const Offset(150, 100));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await draw.moveBy(const Offset(-10, -60));
      await tester.pump();
      expect(
        tester.getRect(find.byKey(body)),
        const Rect.fromLTWH(90, 40, 60, 60),
      );
      expect(c.boxes, isEmpty);
      await draw.up();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(c.boxes['item'], (x: 90, y: 40, width: 60, height: 60));
      final drag = await tester.startGesture(
        tester.getCenter(find.byKey(edge)),
      );
      await drag.moveBy(const Offset(-12, 8));
      await tester.pump();
      expect(c.draft!.handle, ResizeHandle.w);
      expect(tester.getSize(find.byKey(body)).width, 72);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await drag.up();
      await tester.pump();
      expect(tester.getSize(find.byKey(body)).width, 60);
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(c.boxes['item'], (x: 80, y: 40, width: 70, height: 60));
      final move = await tester.startGesture(
        tester.getCenter(find.byKey(body)),
      );
      await move.moveBy(const Offset(12, 13));
      await move.up();
      await tester.pump();
      expect(c.boxes['item'], (x: 92, y: 53, width: 70, height: 60));
      expect(changes, [
        BoxResizeReason.drag,
        BoxResizeReason.resizeKey,
        BoxResizeReason.drag,
      ]);
      focus.requestFocus();
      await tester.pump();
      for (final (key, width) in [
        (LogicalKeyboardKey.pageUp, 80),
        (LogicalKeyboardKey.pageDown, 70),
        (LogicalKeyboardKey.home, 1),
        (LogicalKeyboardKey.end, 200),
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pump();
        expect(c.box('item')!.width, width);
        expect(c.box('item')!.x + width, 162);
      }
    },
  );
}
