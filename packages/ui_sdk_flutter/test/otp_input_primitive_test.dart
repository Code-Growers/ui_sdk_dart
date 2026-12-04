import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored OTP input edits through its control and focuses it '
      'from a slot', (tester) async {
    final text = TextEditingController();
    final node = FocusNode();
    final locked = ValueNotifier(false);
    late OtpInputApi api;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => ValueListenableBuilder<bool>(
            valueListenable: locked,
            builder: (_, disabled, _) => SdkFieldSet(
              legend: 'Verify',
              disabled: disabled,
              children: [
                SdkPrimitive(
                  definition: otpInputPrimitive,
                  options: const SdkOtpInputOptions.declarative(maxLength: 4),
                  builder: (instance) {
                    api = instance.api;
                    final parts = instance.parts;
                    final control = parts.control.resolve(null);
                    if (text.text != control.value) text.text = control.value;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SdkPrimitivePart(
                          slot: 'control',
                          builder: (_) => SizedBox(
                            width: 100,
                            child: Focus(
                              canRequestFocus: false,
                              onFocusChange: control.focus,
                              child: EditableText(
                                controller: text,
                                focusNode: node,
                                style: const TextStyle(),
                                cursorColor: const Color(0xff000000),
                                backgroundCursorColor: const Color(0xff000000),
                                onChanged: (value) => parts.control
                                    .resolve(null)
                                    .edit(value, value.length),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < control.length; i++)
                              GestureDetector(
                                onTap: parts.slot.resolve(i).press,
                                child: Text(
                                  '[${parts.slot.resolve(i).character ?? '_'}]',
                                ),
                              ),
                          ],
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
    await tester.tap(find.text('[_]').first);
    await tester.pump();
    expect(node.hasFocus, isTrue, reason: 'A slot focuses the control.');
    await tester.enterText(find.byType(EditableText), '12');
    await tester.pump();
    expect(api.value, '12');
    expect(find.text('[1]'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '12x');
    await tester.pump();
    expect(api.value, '12');

    locked.value = true;
    await tester.pump();
    await tester.pump();
    expect(api.disabled, isTrue);
  });
}
