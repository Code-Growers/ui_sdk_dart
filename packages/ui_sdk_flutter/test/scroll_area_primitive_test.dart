import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored scroll area measures its scrollable and scrolls it', (
    tester,
  ) async {
    final scroll = ScrollController();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Align(
            alignment: Alignment.topLeft,
            child: SdkPrimitive(
              definition: scrollAreaPrimitive,
              options: const SdkScrollAreaOptions(type: ScrollAreaType.auto),
              builder: (instance) {
                final parts = instance.parts;
                final toEnd = parts.scrollToEnd.resolve(null);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SdkPrimitivePart(
                      slot: 'viewport',
                      builder: (_) => SizedBox(
                        height: 100,
                        child: SingleChildScrollView(
                          controller: scroll,
                          child: const SizedBox(height: 400, width: 50),
                        ),
                      ),
                    ),
                    if (parts.scrollbar.resolve('vertical').visible)
                      Text(
                        'thumb '
                        '${parts.thumb.resolve('vertical').geometry(100).size}',
                      ),
                    if (toEnd.visible)
                      GestureDetector(
                        onTap: toEnd.press,
                        child: const Text('To end'),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('thumb 25.0'), findsOneWidget);
    scroll.jumpTo(150);
    await tester.pump();
    await tester.tap(find.text('To end'));
    await tester.pumpAndSettle();
    expect(scroll.offset, 300);
    expect(find.text('To end'), findsNothing);
  });
}
