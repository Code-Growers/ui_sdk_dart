import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'scroll arrows follow the real viewport and stop on exit, at an edge and on close',
    (tester) async {
      final rows = [for (var i = 0; i < 80; i++) SelectOption('$i', 'Item $i')];
      final c = SelectController(rows);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 180,
                child: SdkSelect(
                  label: 'Item',
                  controller: c,
                  keepMounted: true,
                  triggerBuilder: (_, _, _) => const Text('Choose'),
                  optionBuilder: (o, _, _) =>
                      SizedBox(height: 32, child: Text(o.label)),
                  scrollUpArrow: const Text('Scroll up'),
                  scrollDownArrow: const Text('Scroll down'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Choose'));
      await tester.pumpAndSettle();
      final up = find.text('Scroll up'), down = find.text('Scroll down');
      final scroll = tester
          .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
          .controller!;
      expect(up, findsNothing);
      expect(down, findsOneWidget);
      expect(find.semantics.byLabel('Scroll down'), findsNothing);
      await tester.tapAt(tester.getCenter(down));
      await tester.pump(const Duration(milliseconds: 80));
      expect(scroll.offset, 0);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(down));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pump();
      expect(scroll.offset, greaterThan(8));
      expect(up, findsOneWidget);
      await mouse.moveTo(const Offset(700, 500));
      await tester.pump();
      final paused = scroll.offset;
      await tester.pump(const Duration(milliseconds: 100));
      expect(scroll.offset, paused);
      scroll.jumpTo(scroll.position.maxScrollExtent - 5);
      await tester.pumpAndSettle();
      await mouse.moveTo(tester.getCenter(down));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();
      expect(down, findsNothing);
      expect(scroll.offset, scroll.position.maxScrollExtent);
      await mouse.moveTo(tester.getCenter(up));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(scroll.offset, lessThan(scroll.position.maxScrollExtent));
      c.dismiss();
      await tester.pumpAndSettle();
      expect(up, findsNothing);
      await mouse.moveTo(const Offset(700, 500));
      c.replaceOptions(rows.take(1));
      c.open();
      await tester.pumpAndSettle();
      expect(up, findsNothing);
      expect(down, findsNothing);
      c.replaceOptions(rows);
      await tester.pumpAndSettle();
      expect(down, findsOneWidget);
      expect(c.selectedValues, isEmpty);
    },
  );
}
