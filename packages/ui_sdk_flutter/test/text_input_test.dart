import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('keyboards do not learn or correct secrets', (tester) async {
    Future<EditableText> editor(Widget field) async {
      await tester.pumpWidget(
        WidgetsApp(
          key: UniqueKey(),
          color: const Color(0xffffffff),
          builder: (_, _) => Overlay.wrap(child: field),
        ),
      );
      return tester.widget(find.byType(EditableText));
    }

    void expectSecret(EditableText field) {
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      expect(field.enableIMEPersonalizedLearning, isFalse);
    }

    final password = PasswordController();
    expectSecret(
      await editor(SdkPasswordInput(label: 'Password', controller: password)),
    );
    await tester.tap(find.text('Show password'));
    await tester.pump();
    final shown = tester.widget<EditableText>(find.byType(EditableText));
    expect(shown.obscureText, isFalse);
    expectSecret(shown);
    expectSecret(
      await editor(
        SdkInput(label: 'Key', controller: InputController(), secret: true),
      ),
    );
    final plain = await editor(
      SdkInput(label: 'Name', controller: InputController()),
    );
    expect(plain.autocorrect, isTrue);
    expect(plain.enableSuggestions, isTrue);
    expect(plain.enableIMEPersonalizedLearning, isTrue);
  });
}
