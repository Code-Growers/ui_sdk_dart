import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored toast region times out toasts unless hovered', (
    tester,
  ) async {
    final toaster = Toaster();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Align(
            alignment: Alignment.topLeft,
            child: SdkPrimitive(
              definition: toastRegionPrimitive,
              options: SdkToastRegionOptions(toaster: toaster),
              builder: (instance) {
                final parts = instance.parts;
                final region = parts.region.resolve(null);
                return MouseRegion(
                  onEnter: (_) => region.pause('hover'),
                  onExit: (_) => region.resume('hover'),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 100, height: 20),
                      for (final item in parts.list.resolve(null).items)
                        if (!item.leaving)
                          Text(parts.title.resolve(item.toast.id).text ?? ''),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    toaster.show('Saved', duration: const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Saved'), findsOneWidget);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(10, 10));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Saved'), findsOneWidget, reason: 'Hover pauses it.');
    await mouse.moveTo(const Offset(500, 500));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Saved'), findsNothing);
  });
}
