import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored date picker opens and picks a day', (tester) async {
    late DatePickerApi api;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Align(
            alignment: Alignment.topLeft,
            child: SdkPrimitive(
              definition: datePickerPrimitive,
              options: SdkDatePickerOptions.declarative(
                id: 'due',
                defaultValue: [DateTime(2026, 3, 4)],
              ),
              builder: (instance) {
                api = instance.api;
                return const SdkDatePickerPart();
              },
            ),
          ),
        ),
      ),
    );
    expect(api.setOpen(true), isTrue);
    await tester.pumpAndSettle();
    await tester.tap(find.text('9'));
    await tester.pumpAndSettle();
    expect(api.controller.value.map(isoDay), ['2026-03-09']);
    expect(api.controller.isOpen, isFalse);
  });
}
