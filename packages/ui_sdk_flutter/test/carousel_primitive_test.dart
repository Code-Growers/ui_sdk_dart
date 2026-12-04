import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored carousel scrolls to pages and follows swipes', (
    tester,
  ) async {
    late CarouselApi api;
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 200,
            height: 80,
            child: SdkPrimitive(
              definition: carouselPrimitive,
              options: const SdkCarouselOptions.declarative(
                id: 'news',
                defaultPage: 1,
              ),
              builder: (instance) {
                api = instance.api;
                final parts = instance.parts;
                return Column(
                  children: [
                    SizedBox(
                      height: 50,
                      child: ListView(
                        controller: scroll,
                        scrollDirection: Axis.horizontal,
                        physics: const PageScrollPhysics(),
                        children: [
                          for (var i = 0; i < 3; i++)
                            SdkPrimitivePart(
                              slot: 'item',
                              builder: (_) => SizedBox(
                                width: 200,
                                child: Text(
                                  'Slide $i${parts.item.resolve(i).active ? ' *' : ''}',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => parts.next.resolve(null).press(),
                      child: const Text('Next'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(api.controller.page, 1);
    expect(scroll.offset, 200, reason: 'Opens on the default page.');
    expect(find.text('Slide 1 *'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(scroll.offset, 400);
    expect(find.text('Slide 2 *'), findsOneWidget);

    await tester.fling(find.text('Slide 2 *'), const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(api.controller.page, lessThan(2));
    expect(scroll.offset, api.controller.page * 200);
  });
}
