import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'a drag positions the thumb in both axes and moves keyboard focus to the pad',
    (tester) async {
      final commits = <AreaChange>[];
      final c = AreaController(onCommit: commits.add);
      final marker = UniqueKey(), pad = UniqueKey();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff000000),
          builder: (_, _) => Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: SdkArea(
                controller: c,
                label: 'Pan and level',
                child: SizedBox(key: pad, width: 200, height: 100),
                thumb: SizedBox(key: marker, width: 10, height: 10),
              ),
            ),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byKey(pad));
      final gesture = await tester.startGesture(origin + const Offset(50, 25));
      await gesture.moveTo(origin + const Offset(150, 80));
      await gesture.up();
      await tester.pump();
      expect(c.value, (x: .25, y: .2));
      expect(commits.single.reason, AreaReason.drag);
      expect(commits.single.event, isA<PointerUpEvent>());
      expect(
        tester.getTopLeft(find.byKey(marker)) - origin,
        const Offset(140, 80),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(c.value.x, .26);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Pan and level')).value,
        'X 26%, Y 20%',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      expect(c.value.y, .3);
      final second = await tester.startGesture(origin + const Offset(50, 25));
      c.disabled = true;
      await second.up();
      expect(commits.length, 4);
      expect(commits.last.reason, AreaReason.trackPress);
      await tester.pump();
    },
  );
  testWidgets(
    'unmounting during a press releases the controller without committing',
    (tester) async {
      final commits = <AreaChange>[];
      final c = AreaController(onCommit: commits.add);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkArea(
            controller: c,
            label: 'Position',
            child: const SizedBox.expand(),
            thumb: const SizedBox.shrink(),
          ),
        ),
      );
      final touch = await tester.startGesture(const Offset(50, 50));
      await tester.pumpWidget(const SizedBox());
      await touch.up();
      expect(commits, isEmpty);
      expect(c.beginDrag(c.value), isNotNull);
    },
  );
}
