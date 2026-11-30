import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'horizontal and vertical scrollbars stay at the viewport when either axis moves',
    (tester) async {
      final c = ScrollAreaController(type: ScrollAreaType.always);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, __) => Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              child: SdkScrollArea(
                label: 'Grid',
                controller: c,
                height: 120,
                horizontal: true,
                child: const SizedBox(width: 500, height: 600),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(c.metrics(ScrollAreaAxis.x).maxOffset, 300);
      expect(c.metrics(ScrollAreaAxis.y).maxOffset, 480);
      c.scrollTo(ScrollAreaAxis.x, 150);
      c.scrollTo(ScrollAreaAxis.y, 220);
      await tester.pumpAndSettle();
      expect(c.metrics(ScrollAreaAxis.x).before, 150);
      expect(c.metrics(ScrollAreaAxis.y).before, 220);
      for (final e in find.byType(RawScrollbar).evaluate()) {
        final rect = tester.getRect(
          find.byElementPredicate((v) => identical(e, v)),
        );
        expect(rect, const Rect.fromLTWH(0, 0, 200, 120));
      }
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('log follows growth until the reader scrolls away', (
    tester,
  ) async {
    final model = ScrollAreaController(stickToEnd: true);
    Future<void> show(double height) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, __) => Align(
            alignment: Alignment.topLeft,
            child: SdkScrollArea(
              label: 'Build log',
              controller: model,
              height: 100,
              endLabel: 'Latest',
              child: SizedBox(height: height, width: 200),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(400);
    expect(model.atEnd, isTrue);
    expect(model.metrics(ScrollAreaAxis.y).before, 300);
    model.scrollBy(ScrollAreaAxis.y, -100);
    await tester.pumpAndSettle();
    await show(500);
    expect(model.metrics(ScrollAreaAxis.y).before, 200);
    await tester.tap(find.text('Latest'));
    await tester.pumpAndSettle();
    expect(model.metrics(ScrollAreaAxis.y).before, 400);
    await tester.pumpWidget(const SizedBox());
  });
}
