import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored token input edits and follows its value', (
    tester,
  ) async {
    late TokenInputApi api;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkPrimitive(
            definition: tokenInputPrimitive,
            options: const SdkTokenInputOptions.declarative(
              id: 'msg',
              defaultValue: [TokenText('Hi')],
            ),
            builder: (instance) {
              api = instance.api;
              return const SdkTokenInputPart();
            },
          ),
        ),
      ),
    );
    expect(api.controller.label, 'Hi');
    await tester.enterText(find.byType(EditableText), 'Hello');
    await tester.pump();
    expect(api.controller.label, 'Hello');
  });
}
