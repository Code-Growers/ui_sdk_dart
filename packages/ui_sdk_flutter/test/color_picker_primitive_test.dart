import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored color picker renders and follows its value', (
    tester,
  ) async {
    late ColorPickerApi api;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SingleChildScrollView(
            child: SdkPrimitive(
              definition: colorPickerPrimitive,
              options: const SdkColorPickerOptions.declarative(
                id: 'tint',
                defaultValue: '#ff0000',
              ),
              builder: (instance) {
                api = instance.api;
                return const SdkColorPickerPart();
              },
            ),
          ),
        ),
      ),
    );
    expect(find.byType(SdkColorPicker), findsOneWidget);
    expect(api.setValue('#336699'), isTrue);
    await tester.pump();
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).first)
          .controller
          .text,
      '#336699',
    );
  });
}
