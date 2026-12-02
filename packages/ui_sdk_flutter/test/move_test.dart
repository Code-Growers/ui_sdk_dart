import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('a group drag wins over a child tap at the canvas threshold', (
    tester,
  ) async {
    final changes = <MoveReason>[];
    final c = MoveController(
      initial: {'a': (x: 10, y: 20), 'b': (x: 120, y: 30)},
      group: (_) => ['a', 'b'],
      onChange: (event) => changes.add(event.reason),
    );
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var taps = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            for (final item in ['a', 'b'])
              SdkMoveItem(
                itemKey: item,
                label: item,
                controller: c,
                focusNode: item == 'a' ? focus : null,
                child: GestureDetector(
                  onTap: () => taps++,
                  child: SizedBox(width: 80, height: 40, child: Text(item)),
                ),
              ),
          ],
        ),
      ),
    );
    final a = find.text('a'), b = find.text('b');
    await tester.tap(a);
    expect(taps, 1);
    final drag = await tester.startGesture(tester.getCenter(a));
    await drag.moveBy(const Offset(4, 0));
    await tester.pump();
    expect(tester.getTopLeft(b), const Offset(124, 30));
    expect(c.positions['b'], (x: 120, y: 30));
    await drag.up();
    await tester.pump();
    expect(taps, 1);
    expect(changes, [MoveReason.drag]);
    expect(c.positions['b'], (x: 124, y: 30));
    final cancel = await tester.startGesture(tester.getCenter(b));
    await cancel.moveBy(const Offset(10, 0));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await cancel.up();
    await tester.pump();
    expect(taps, 1);
    expect(c.draft, isNull);
    expect(tester.getTopLeft(b), const Offset(124, 30));
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    expect(c.positions['a'], (x: 15, y: 20));
    expect(changes, [MoveReason.drag, MoveReason.moveKey]);
    expect(c.lastMove!.describe('a'), '2 items moved to 15, 20.');
  });
}
