import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('mixed checkbox resolves to checked on tap', (tester) async {
    CheckState? result;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkCheckbox(
          value: CheckState.mixed,
          onChanged: (value) => result = value,
          child: const Text('Accept'),
        ),
      ),
    );
    await tester.tap(find.text('Accept'));
    expect(result, CheckState.checked);
  });
}
