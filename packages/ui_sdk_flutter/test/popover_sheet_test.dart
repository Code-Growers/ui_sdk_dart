import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  for (final parentIsDialog in [true, false]) {
    for (final childIsMenu in [false, true]) {
      final outer = parentIsDialog ? 'dialog' : 'popover';
      final inner = childIsMenu ? 'menu' : 'select';
      testWidgets(
        'a touch beside the nested $inner sheet closes only that sheet in a $outer',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 844);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final parent = PopoverController<void, void>();
          final select = SelectController(const [
            SelectOption('week', 'Last week'),
          ]);
          final menu = SdkMenuController(const [
            MenuEntry('week', 'Last week'),
          ]);
          final child = childIsMenu
              ? SdkMenu(
                  label: 'Date range',
                  controller: menu,
                  presentation: PopupPresentation.auto,
                )
              : SdkSelect(
                  label: 'Date range',
                  controller: select,
                  presentation: PopupPresentation.auto,
                  triggerBuilder: (_, _, _) => const Text('Date range'),
                  optionBuilder: (item, _, _) => Text(item.label),
                );
          final body = SizedBox(
            height: 350,
            child: Column(children: [const Text('Filter options'), child]),
          );
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xffffffff),
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => Center(
                  child: parentIsDialog
                      ? SdkDialog(
                          title: 'Filters',
                          trigger: 'Open filters',
                          controller: parent,
                          presentation: PopupPresentation.auto,
                          content: (_) => body,
                        )
                      : SdkPopover(
                          label: 'Filters',
                          trigger: 'Open filters',
                          controller: parent,
                          presentation: PopupPresentation.auto,
                          content: (_) => body,
                        ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Open filters'));
          await tester.pumpAndSettle();
          final trigger = find.text('Date range');
          final node = Focus.of(tester.element(trigger));
          final outside = tester.getCenter(find.text('Filter options'));
          final parentBarriers = find.byType(ModalBarrier).evaluate().length;
          await tester.tap(trigger);
          await tester.pumpAndSettle();
          expect(find.byType(ModalBarrier), findsNWidgets(parentBarriers + 1));
          expect(find.text('Last week'), findsOneWidget);
          expect(
            tester.getCenter(find.text('Last week')).dy,
            greaterThan(outside.dy),
          );
          await tester.tapAt(outside);
          await tester.pumpAndSettle();
          expect(childIsMenu ? menu.open : select.isOpen, isFalse);
          expect(parent.isOpen, isTrue);
          expect(node.hasFocus, isTrue);
          parent.close();
          await tester.pumpAndSettle();
          expect(find.text('Filter options'), findsNothing);
        },
      );
    }
  }

  testWidgets(
    'sheet uses the bottom edge and a downward swipe settles the popup result',
    (tester) async {
      final c = PopoverController<void, String>();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff111111),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkPopover(
                controller: c,
                trigger: 'Details',
                label: 'Details',
                presentation: PopupPresentation.sheet,
                content: (_) =>
                    const SizedBox(height: 100, child: Text('Body')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final barriers = find.byType(ModalBarrier).evaluate().length;
      final result = c.open();
      await tester.pumpAndSettle();
      expect(find.byType(ModalBarrier), findsNWidgets(barriers + 1));
      expect(tester.getBottomLeft(find.text('Body')).dy, closeTo(600, 1));
      await tester.drag(find.text('Close'), const Offset(0, 85));
      await tester.pumpAndSettle();
      expect((await result)?.reason, PopupReason.swipe);
    },
  );
}
