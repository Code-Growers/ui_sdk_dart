import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('two localized grids preserve keyboard selection across months', (
    tester,
  ) async {
    final c = CalendarController(
      today: DateTime.utc(2024, 1, 31),
      months: 2,
      locale: 'cs-CZ',
      showOutsideDays: false,
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: SdkCalendar(controller: c)),
      ),
    );
    expect(find.byType(Table), findsNWidgets(2));
    await tester.tap(find.text('31'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(c.value, [DateTime.utc(2024, 2, 1)]);
    expect(c.month, DateTime.utc(2024, 1));
  });
  testWidgets('keyboard focus follows a day across month boundaries', (
    tester,
  ) async {
    final c = CalendarController(
      today: DateTime.utc(2024, 2, 29),
      showOutsideDays: false,
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff222222),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) =>
              Center(child: SdkCalendar(controller: c)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('29'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('March 2024'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(c.value, [DateTime.utc(2024, 3, 1)]);
  });
}
