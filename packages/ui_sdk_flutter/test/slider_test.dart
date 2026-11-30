import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('track press, focused keys and commit boundaries', (
    tester,
  ) async {
    final commits = <SliderChange>[];
    final c = SliderController(initial: [20, 80], onCommit: commits.add);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff222222),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SizedBox(
              width: 200,
              height: 40,
              child: SdkSlider(
                controller: c,
                thumbLabel: (i) => 'Handle $i',
                thumbBuilder: (i, v, f) => Text('Thumb $i'),
                track: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final center = tester.getCenter(find.byType(SdkSlider));
    await tester.tapAt(center + const Offset(40, 0));
    await tester.pump();
    expect(c.values, [20, 70]);
    expect(commits.single.reason, SliderReason.trackPress);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(c.values, [20, 69]);
    expect(commits.last.reason, SliderReason.stepKey);
  });
}
