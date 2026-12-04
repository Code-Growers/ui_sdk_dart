import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored date input renders and steps', (tester) async {
    late DateInputApi api;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkPrimitive(
            definition: dateInputPrimitive,
            options: const SdkDateInputOptions.declarative(
              id: 'due',
              defaultValue: '2026-03-04',
            ),
            builder: (instance) {
              api = instance.api;
              return const SdkDateInputPart();
            },
          ),
        ),
      ),
    );
    expect(find.text('03'), findsOneWidget);
    expect(api.setValue('2026-05-06'), isTrue);
    await tester.pump();
    expect(find.text('05'), findsOneWidget);
    expect(find.text('06'), findsOneWidget);
  });
}
