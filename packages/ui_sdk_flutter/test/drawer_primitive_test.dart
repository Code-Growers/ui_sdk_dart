import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored drawer opens to its snap point, resizes and '
      'returns focus', (tester) async {
    final trigger = FocusNode();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkPrimitive(
            definition: drawerPrimitive,
            options: const SdkDrawerOptions.declarative(
              id: 'sheet',
              snapPoints: [DrawerSnap.pixels(120), DrawerSnap.pixels(240)],
            ),
            builder: (instance) {
              final parts = instance.parts;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SdkPrimitivePart(
                    slot: 'trigger',
                    properties: const {'id': 'open'},
                    builder: (_) => Focus(
                      focusNode: trigger,
                      child: GestureDetector(
                        onTap: () => parts.trigger
                            .resolve(const DialogTriggerProps(id: 'open'))
                            .press(),
                        child: const Text('Open'),
                      ),
                    ),
                  ),
                  SdkDrawerPart(
                    label: 'Filters',
                    handle: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SdkPrimitivePart(
                          slot: 'handle',
                          builder: (_) => GestureDetector(
                            onTap: parts.handle.resolve(null).press,
                            child: const Text('Grow'),
                          ),
                        ),
                        SdkPrimitivePart(
                          slot: 'close',
                          builder: (_) => GestureDetector(
                            onTap: parts.close
                                .resolve(const DialogCloseProps())
                                .press,
                            child: const Text('Done'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    trigger.requestFocus();
    await tester.pump();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Resize drawer'), findsNothing);
    double height() => tester.getSize(find.byType(AnimatedContainer)).height;
    expect(height(), 120);

    await tester.tap(find.text('Grow'));
    await tester.pumpAndSettle();
    expect(height(), 240);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsNothing);
    expect(trigger.hasPrimaryFocus, isTrue);
  });
}
