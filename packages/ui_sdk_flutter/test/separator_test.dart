import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'changing orientation updates the same root and decoration removes its semantics',
    (tester) async {
      Future<void> show(bool vertical, bool decorative) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkSeparator(
            vertical: vertical,
            decorative: decorative,
            label: 'Sections',
            builder: (state) => Text(state.orientation.name),
          ),
        ),
      );
      await show(false, false);
      expect(find.text('horizontal'), findsOneWidget);
      expect(find.bySemanticsLabel('Sections'), findsOneWidget);
      await show(true, true);
      expect(find.text('vertical'), findsOneWidget);
      expect(find.bySemanticsLabel('Sections'), findsNothing);
    },
  );
}
