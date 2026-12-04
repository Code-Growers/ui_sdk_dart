import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'vertical drags on the row scroll its parent and a normal tap activates the content',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final c = SwipeActionsController<String>();
      var taps = 0;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => Center(
            child: SizedBox(
              height: 150,
              child: ListView(
                controller: scroll,
                children: [
                  SdkSwipeRow(
                    controller: c,
                    rowKey: 'row',
                    endActions: const SizedBox(width: 50),
                    child: GestureDetector(
                      onTap: () => taps++,
                      child: const SizedBox(height: 60, child: Text('Message')),
                    ),
                  ),
                  const SizedBox(height: 800),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Message'));
      expect(taps, 1);
      await tester.drag(find.text('Message'), const Offset(2, -100));
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0));
      expect(c.open, isNull);
      expect(taps, 1);
    },
  );
  testWidgets(
    'RTL arrows open the measured tray, focus each action and return focus to the row',
    (tester) async {
      final c = SwipeActionsController<String>();
      final row = FocusNode(), first = FocusNode(), last = FocusNode();
      addTearDown(row.dispose);
      addTearDown(first.dispose);
      addTearDown(last.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: SizedBox(
                width: 240,
                child: SdkSwipeRow(
                  controller: c,
                  rowKey: 'a',
                  focusNode: row,
                  startActions: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Focus(
                        focusNode: first,
                        child: const SizedBox(width: 40, child: Text('Save')),
                      ),
                      Focus(
                        focusNode: last,
                        child: const SizedBox(width: 50, child: Text('More')),
                      ),
                    ],
                  ),
                  child: const SizedBox(height: 44, child: Text('Message')),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      row.requestFocus();
      await tester.pump();
      expect(first.canRequestFocus, false);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(c.open, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(c.offset('a'), -90);
      expect(first.hasPrimaryFocus, true);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(last.hasPrimaryFocus, true);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(c.open, isNull);
      expect(row.hasPrimaryFocus, true);
      expect(last.canRequestFocus, false);
    },
  );

  testWidgets(
    'swiping distinguishes vertical scroll, reveals actionable buttons, and runs an accepted full swipe once',
    (tester) async {
      final events = <Object?>[];
      final c = SwipeActionsController<String>(
        onFullSwipe: (row, side, event) {
          events.add(event);
          return true;
        },
      );
      var taps = 0;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => Center(
            child: SizedBox(
              width: 200,
              child: SdkSwipeRow(
                controller: c,
                rowKey: 'a',
                endActions: GestureDetector(
                  onTap: () => taps++,
                  child: const SizedBox(width: 80, child: Text('Archive')),
                ),
                child: const SizedBox(height: 50, child: Text('Message')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final center = tester.getCenter(find.text('Message'));
      final scroll = await tester.startGesture(center);
      await scroll.moveBy(const Offset(-2, 20));
      await scroll.moveBy(const Offset(-60, 10));
      await scroll.up();
      expect(c.open, isNull);
      final partial = await tester.startGesture(center);
      await partial.moveBy(const Offset(-55, 0));
      expect(c.draft!.x, -55);
      await partial.up();
      await tester.pumpAndSettle();
      expect(c.open?.side, SwipeSide.end);
      await tester.tap(find.text('Archive'));
      expect(taps, 1);
      expect(c.open?.side, SwipeSide.end);
      await tester.tapAt(const Offset(20, 20));
      await tester.pump();
      expect(c.open, isNull);
      final full = await tester.startGesture(center);
      await full.moveBy(const Offset(-125, 0));
      expect(c.draft!.full, true);
      await full.up();
      await tester.pumpAndSettle();
      expect(events.single, isA<PointerUpEvent>());
      expect(c.open, isNull);
    },
  );
}
