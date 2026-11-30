import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('reveal focuses a hidden trace and keyboard selects its bar', (
    tester,
  ) async {
    final c = WaterfallController([
      WaterfallSpan(
        'outer',
        'Outer',
        0,
        300,
        children: [WaterfallSpan('inner', 'Inner', 50, 100)],
      ),
    ]);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkWaterfall(label: 'Trace', controller: c),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Inner'), findsNothing);
    c.reveal('inner');
    await tester.pumpAndSettle();
    expect(find.text('Inner'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    expect(c.column, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(c.selected, 'inner');
    c.collapseAll();
    await tester.pumpAndSettle();
    expect(c.active, 'outer');
    expect(find.text('Inner'), findsNothing);
  });
}
