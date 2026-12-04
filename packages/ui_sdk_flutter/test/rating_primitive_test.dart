import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'authored rating radios rove with focus and follow their field set',
    (tester) async {
      final locked = ValueNotifier(false);
      final nodes = <double, FocusNode>{};
      late RatingApi api;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => ValueListenableBuilder<bool>(
              valueListenable: locked,
              builder: (_, disabled, _) => SdkFieldSet(
                legend: 'Score',
                disabled: disabled,
                children: [
                  SdkPrimitive(
                    definition: ratingPrimitive,
                    options: const SdkRatingOptions.declarative(
                      defaultValue: 1,
                      max: 3,
                    ),
                    builder: (instance) {
                      api = instance.api;
                      final parts = instance.parts;
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var score = 1.0; score <= 3; score++)
                            SdkPrimitivePart(
                              slot: 'radio',
                              properties: {'value': ratingFormValue(score)},
                              builder: (_) {
                                final view = parts.radio.resolve(score);
                                return Focus(
                                  skipTraversal: !view.tabStop,
                                  onKeyEvent: (_, event) {
                                    if (event is KeyUpEvent) {
                                      return KeyEventResult.ignored;
                                    }
                                    final key = switch (event.logicalKey) {
                                      LogicalKeyboardKey.arrowRight =>
                                        'ArrowRight',
                                      LogicalKeyboardKey.end => 'End',
                                      _ => null,
                                    };
                                    return key != null && view.navigate(key)
                                        ? KeyEventResult.handled
                                        : KeyEventResult.ignored;
                                  },
                                  child: Builder(
                                    builder: (context) {
                                      nodes[score] = Focus.of(context);
                                      return Text(
                                        '${view.value}${view.checked ? '*' : ''}',
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      nodes[1]!.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(nodes[2]!.hasPrimaryFocus, isTrue);
      expect(find.text('2*'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(nodes[3]!.hasPrimaryFocus, isTrue);
      nodes[3]!.unfocus();
      await tester.pump();
      api.controller.focus();
      await tester.pump();
      expect(nodes[3]!.hasPrimaryFocus, isTrue);

      locked.value = true;
      await tester.pump();
      await tester.pump();
      expect(api.disabled, isTrue);
    },
  );
}
