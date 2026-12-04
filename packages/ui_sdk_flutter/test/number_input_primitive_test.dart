import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'an authored number field focuses, formats and follows its field set',
    (tester) async {
      final locked = ValueNotifier(false);
      final text = TextEditingController();
      final node = FocusNode();
      late NumberInputApi api;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          locale: const Locale('de', 'DE'),
          supportedLocales: const [Locale('de', 'DE')],
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => ValueListenableBuilder<bool>(
              valueListenable: locked,
              builder: (_, disabled, _) => SdkFieldSet(
                legend: 'Amount',
                disabled: disabled,
                children: [
                  SdkPrimitive(
                    definition: numberInputPrimitive,
                    options: const SdkNumberInputOptions.declarative(
                      defaultValue: 1.5,
                      step: 0.5,
                    ),
                    builder: (instance) {
                      api = instance.api;
                      final control = instance.parts.control.resolve(null);
                      if (text.text != control.text) text.text = control.text;
                      return SdkPrimitivePart(
                        slot: 'control',
                        builder: (_) => SizedBox(
                          width: 100,
                          child: EditableText(
                            controller: text,
                            focusNode: node,
                            style: const TextStyle(),
                            cursorColor: const Color(0xff000000),
                            backgroundCursorColor: const Color(0xff000000),
                            onChanged: control.type,
                          ),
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
      expect(text.text, '1,5', reason: 'The app locale formats the value.');
      api.focus();
      await tester.pump();
      expect(node.hasFocus, isTrue);
      await tester.enterText(find.byType(EditableText), '2,5');
      await tester.pump();
      expect(api.value, 2.5);

      locked.value = true;
      await tester.pump();
      await tester.pump();
      expect(api.controller.isDisabled, isTrue);
    },
  );
}
