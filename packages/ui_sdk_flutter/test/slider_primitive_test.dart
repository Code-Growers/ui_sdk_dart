import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'authored slider parts drag in global coordinates and focus thumbs',
    (tester) async {
      final commits = <List<double>>[];
      final locked = ValueNotifier(false);
      final nodes = <int, FocusNode>{};
      late SliderApi api;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          locale: const Locale('de', 'DE'),
          supportedLocales: const [Locale('de', 'DE')],
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => ValueListenableBuilder<bool>(
              valueListenable: locked,
              builder: (_, disabled, _) => SdkFieldSet(
                legend: 'Price',
                disabled: disabled,
                children: [
                  SdkPrimitive(
                    definition: sliderPrimitive,
                    options: SdkSliderOptions.declarative(
                      defaultValue: const [20, 80],
                      step: 0.5,
                      onValueCommit: (change) => commits.add(change.value),
                    ),
                    builder: (instance) {
                      api = instance.api;
                      final parts = instance.parts;
                      final control = parts.control.resolve(null);
                      return Align(
                        alignment: Alignment.topLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SdkPrimitivePart(
                              slot: 'control',
                              builder: (_) => Listener(
                                // The whole control takes presses, not only its thumbs.
                                behavior: HitTestBehavior.opaque,
                                onPointerDown: (e) =>
                                    control.press(e.position.dx, e.position.dy),
                                onPointerMove: (e) =>
                                    control.move(e.position.dx, e.position.dy),
                                onPointerUp: (_) => control.release(),
                                child: SizedBox(
                                  key: const Key('control'),
                                  width: 200,
                                  height: 20,
                                  child: Row(
                                    children: [
                                      for (var i = 0; i < 2; i++)
                                        SdkPrimitivePart(
                                          slot: 'thumb',
                                          properties: {'index': i},
                                          builder: (_) => Focus(
                                            child: Builder(
                                              builder: (context) {
                                                nodes[i] = Focus.of(context);
                                                return const SizedBox(
                                                  width: 10,
                                                  height: 10,
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            SdkPrimitivePart(
                              slot: 'value',
                              builder: (_) =>
                                  Text(parts.value.resolve(null).text),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final box = tester.getRect(find.byKey(const Key('control')));
      expect(box.width, 200);
      final gesture = await tester.startGesture(
        box.topLeft + Offset(box.width * 0.7, 5),
      );
      await tester.pump();
      expect(api.values, [20, 70]);
      expect(nodes[1]!.hasPrimaryFocus, isTrue);
      await gesture.moveTo(box.topLeft + Offset(box.width * 0.905, 5));
      await gesture.up();
      await tester.pump();
      expect(commits, [
        [20, 90.5],
      ]);
      expect(
        find.text('20 – 90,5'),
        findsOneWidget,
        reason: 'German decimals.',
      );

      locked.value = true;
      await tester.pump();
      await tester.pump();
      expect(api.disabled, isTrue);
      await tester.tapAt(box.topLeft + const Offset(10, 5));
      await tester.pump();
      expect(api.values, [20, 90.5]);
    },
  );
}
