import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('two-letter weekdays keep full accessible names in week order', (
    tester,
  ) async {
    final calendar = CalendarController(
      locale: 'en-GB',
      weekdayFormat: CalendarWeekdayFormat.twoLetter,
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: SdkCalendar(controller: calendar)),
      ),
    );
    final monday = tester.widget<Text>(find.text('Mo'));
    expect(monday.semanticsLabel, 'Monday');
    expect(
      tester.getCenter(find.text('Mo')).dx,
      lessThan(tester.getCenter(find.text('Su')).dx),
    );
  });

  testWidgets('a two-month heading updates when paging across a year', (
    tester,
  ) async {
    final c = CalendarController(
      locale: 'de',
      months: 2,
      today: DateTime.utc(2026, 11),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: SdkCalendar(controller: c)),
      ),
    );
    expect(find.text('November–Dezember 2026'), findsOneWidget);
    await tester.tap(find.text('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('Dezember 2026 – Januar 2027'), findsOneWidget);
  });
  testWidgets('a Japanese era option changes the displayed civil year', (
    tester,
  ) async {
    final c = CalendarController(
      locale: 'ja-JP-u-ca-japanese',
      today: DateTime.utc(2019, 5, 1),
      min: DateTime.utc(2019),
      max: DateTime.utc(2020, 12, 31),
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff222222),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkCalendar(controller: c, yearSelectLabel: 'Year'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('令和元年5月'), findsOneWidget);
    await tester.tap(find.text('平成31年'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('令和2年'));
    await tester.pumpAndSettle();
    expect(c.month, DateTime.utc(2020, 5));
    expect(find.text('令和2年'), findsOneWidget);
    expect(find.text('令和2年5月'), findsOneWidget);
  });
  testWidgets(
    'rapid navigation commits the logical day before the next layout',
    (tester) async {
      final c = CalendarController(
        today: DateTime.utc(2026, 10, 31),
        showOutsideDays: false,
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: SdkCalendar(controller: c, autofocus: true)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(c.value, [DateTime.utc(2026, 11, 2)]);
      expect(c.focused, c.value.single);
    },
  );
  testWidgets(
    'a tap on an out-of-bounds date leaves arrow navigation on the active day',
    (tester) async {
      final c = CalendarController(
        today: DateTime.utc(2026, 10, 16),
        min: DateTime.utc(2026, 10, 10),
        max: DateTime.utc(2026, 10, 20),
        showOutsideDays: false,
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: SdkCalendar(controller: c, autofocus: true)),
        ),
      );
      await tester.pumpAndSettle();
      for (final n in ['9', '21']) {
        await tester.tap(find.text(n));
        await tester.pumpAndSettle();
        expect(c.value, isEmpty);
        expect(c.focused.day, 16);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(c.value, [DateTime.utc(2026, 10, 17)]);
    },
  );
  testWidgets('standalone calendar adopts the locale of its widget tree', (
    tester,
  ) async {
    final c = CalendarController(today: DateTime.utc(2026, 10, 16));
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff222222),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (context, _, __) => Localizations.override(
            context: context,
            locale: const Locale('de'),
            child: SdkCalendar(controller: c),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(c.weekStartsOn, 1);
    expect(find.text('Oktober 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('Montag'), findsOneWidget);
    expect(find.bySemanticsLabel('Freitag, 16. Oktober 2026'), findsOneWidget);
  });
  testWidgets(
    'hover and keys preview a valid range without publishing a value',
    (tester) async {
      DateTime day(int d) => DateTime.utc(2026, 10, d);
      final c = CalendarController(
        today: day(20),
        mode: CalendarMode.range,
        showOutsideDays: false,
        maxDays: 5,
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SdkCalendar(
              controller: c,
              dayBuilder: (day, selected, focused) =>
                  Text('${day.day}${selected ? "*" : ""}'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('20'));
      await tester.pump();
      expect(find.text('20*'), findsOneWidget);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await mouse.moveTo(tester.getCenter(find.text('17')));
      await tester.pump();
      expect(find.text('18*'), findsOneWidget);
      expect(c.shownRange, (start: day(17), end: day(20)));
      expect(c.value, isEmpty);
      await mouse.moveTo(tester.getCenter(find.text('10')));
      await tester.pump();
      expect(find.text('18*'), findsNothing);
      expect(c.shownRange, (start: day(20), end: day(20)));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('21*'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(c.value, [day(20), day(21)]);
      await mouse.removePointer();
    },
  );
  testWidgets(
    'a range previews to the focused day once the pointer leaves the days',
    (tester) async {
      DateTime day(int d) => DateTime.utc(2026, 10, d);
      final c = CalendarController(
        today: day(16),
        mode: CalendarMode.range,
        showOutsideDays: false,
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SdkCalendar(
              controller: c,
              dayBuilder: (day, selected, focused) =>
                  Text('${day.day}${selected ? "*" : ""}'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('16'));
      await tester.pump();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await mouse.moveTo(tester.getCenter(find.text('19')));
      await tester.pump();
      expect(c.shownRange, (start: day(16), end: day(19)));
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(c.shownRange, (start: day(16), end: day(16)));
      expect(find.text('17*'), findsNothing);
      expect(find.text('16*'), findsOneWidget);
      await mouse.removePointer();
    },
  );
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
    await tester.tap(find.text('31.'));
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
