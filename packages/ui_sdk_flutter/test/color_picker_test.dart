import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('swatch updates editable value and channel sliders', (
    tester,
  ) async {
    final c = ColorPickerController();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => Center(
          child: SdkColorPicker(
            label: 'Accent',
            controller: c,
            swatches: const ['#00ff00'],
          ),
        ),
      ),
    );
    await tester.tap(find.text('#00ff00'));
    await tester.pump();
    expect(c.value, '#00ff00');
    expect(find.text('hue 120'), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      c.value,
    );
  });
}
