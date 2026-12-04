import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'an authored password field edits, toggles and follows its field set',
    (tester) async {
      final locked = ValueNotifier(false);
      final text = TextEditingController();
      late TextInputApi api;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => ValueListenableBuilder<bool>(
              valueListenable: locked,
              builder: (_, disabled, _) => SdkFieldSet(
                legend: 'Account',
                disabled: disabled,
                children: [
                  SdkPrimitive(
                    definition: passwordInputPrimitive,
                    options: const SdkInputOptions.declarative(),
                    builder: (instance) {
                      api = instance.api;
                      final parts = instance.parts;
                      final control = parts.control.resolve(null);
                      final toggle = parts.toggle.resolve(null);
                      if (text.text != control.value) text.text = control.value;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SdkPrimitivePart(
                            slot: 'control',
                            builder: (_) => SizedBox(
                              width: 200,
                              child: EditableText(
                                controller: text,
                                focusNode: FocusNode(),
                                obscureText: control.type == 'password',
                                readOnly: control.disabled,
                                style: const TextStyle(),
                                cursorColor: const Color(0xff000000),
                                backgroundCursorColor: const Color(0xff000000),
                                onChanged: (value) => control.edit(value),
                              ),
                            ),
                          ),
                          SdkPrimitivePart(
                            slot: 'toggle',
                            builder: (_) => GestureDetector(
                              onTap: toggle.press,
                              child: Text(toggle.visible ? 'Hide' : 'Show'),
                            ),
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
      await tester.enterText(find.byType(EditableText), 'hunter2');
      await tester.pump();
      expect(api.value, 'hunter2');
      EditableText editor() => tester.widget(find.byType(EditableText));
      expect(editor().obscureText, isTrue);
      await tester.tap(find.text('Show'));
      await tester.pump();
      expect(editor().obscureText, isFalse);

      locked.value = true;
      await tester.pump();
      await tester.pump();
      expect(api.disabled, isTrue);
      expect(editor().readOnly, isTrue);
      expect(api.setValue('x'), isFalse);
    },
  );
}
