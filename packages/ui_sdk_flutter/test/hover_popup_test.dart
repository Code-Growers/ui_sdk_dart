import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'external hover anchor opens its payload and preserves the link action',
    (tester) async {
      final c = HoverCardController<String>(delay: Duration.zero);
      var visited = false;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Column(
              children: [
                SdkHoverCard(
                  controller: c,
                  trigger: 'First',
                  href: '/first',
                  payload: 'one',
                  content: (value) => Text(value ?? ''),
                ),
                SdkPopoverTrigger(
                  controller: c,
                  href: '/second',
                  onActivate: () => visited = true,
                  payload: 'two',
                  child: const Text('Second'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await mouse.moveTo(tester.getCenter(find.text('Second')));
      await tester.pumpAndSettle();
      expect(find.text('two'), findsOneWidget);
      await tester.tap(find.text('Second'));
      await tester.pumpAndSettle();
      expect(visited, true);
      expect(c.isOpen, false);
      await mouse.removePointer();
    },
  );
  testWidgets(
    'tooltip stays on trigger focus, Escape dismisses, touch activates',
    (tester) async {
      final tip = TooltipController<void>(
        toggleable: true,
        group: TooltipGroup(),
      );
      int presses = 0;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkTooltip(
                controller: tip,
                trigger: 'Info',
                message: 'Details',
                onActivate: () => presses++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(tip.isOpen, isFalse);
      await tester.tap(find.text('Info'));
      await tester.pumpAndSettle();
      expect(presses, 1);
      expect(tip.isOpen, isTrue);
    },
  );
  testWidgets('hover opens link preview and pressing still navigates', (
    tester,
  ) async {
    final c = HoverCardController<String>(
      delay: const Duration(milliseconds: 100),
    );
    final visits = <String>[];
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkHoverCard(
              controller: c,
              trigger: 'Trace',
              gap: 40,
              href: '/trace',
              onNavigate: visits.add,
              payload: 'Release',
              content: (p) => Text(p!),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(find.text('Trace')));
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pumpAndSettle();
    expect(find.text('Release'), findsOneWidget);
    final from = tester.getCenter(find.text('Trace')),
        to = tester.getCenter(find.text('Release'));
    await mouse.moveTo(Offset.lerp(from, to, .4)!);
    await tester.pump(const Duration(milliseconds: 150));
    await mouse.moveTo(Offset.lerp(from, to, .7)!);
    await tester.pump(const Duration(milliseconds: 200));
    await mouse.moveTo(to);
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.isOpen, true);
    await tester.tap(find.text('Trace'));
    await tester.pumpAndSettle();
    expect(visits, ['/trace']);
    expect(c.isOpen, isFalse);
    await mouse.removePointer();
  });
}
