// Exercise the SDK's bundled Material Scaffold without requiring a Material dependency.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show MaterialApp, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  for (final kind in [
    'dialog',
    'nonmodal dialog',
    'centered dialog',
    'popover',
    'menu',
    'select',
    'drawer',
  ]) {
    testWidgets('$kind follows the opening and closing keyboard', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);

      final popup = PopoverController<void, void>();
      final drawer = DrawerController<void, void>(
        points: const [DrawerSnap.fraction(.5)],
      );
      const row = Text('Measured row');
      final widget = switch (kind) {
        'drawer' => SdkDrawer(
          title: 'Details',
          trigger: 'Open',
          controller: drawer,
          content: (_) => row,
        ),
        'menu' => SdkMenu(
          label: 'Open',
          controller: SdkMenuController(const [
            MenuEntry('row', 'Measured row'),
          ]),
          presentation: PopupPresentation.sheet,
        ),
        'select' => SdkSelect(
          label: 'Open',
          controller: SelectController(const [
            SelectOption('row', 'Measured row'),
          ]),
          triggerBuilder: (_, _, _) => const Text('Open'),
          optionBuilder: (item, _, _) => Text(item.label),
          presentation: PopupPresentation.sheet,
        ),
        'popover' => SdkPopover(
          trigger: 'Open',
          label: 'Details',
          controller: popup,
          content: (_) => row,
          presentation: PopupPresentation.sheet,
        ),
        _ => SdkDialog(
          trigger: 'Open',
          title: 'Details',
          controller: popup,
          modal: kind != 'nonmodal dialog',
          content: (_) => row,
          presentation: kind == 'centered dialog'
              ? PopupPresentation.popover
              : PopupPresentation.sheet,
        ),
      };
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(child: widget),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final surface = kind == 'drawer'
          ? find.byType(AnimatedContainer)
          : find.text('Measured row');
      final bottom = tester.getBottomLeft(surface).dy;
      if (kind == 'drawer') expect(drawer.extent, 422);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(surface).dy,
        closeTo(bottom - (kind == 'centered dialog' ? 120 : 240), 1),
      );
      if (kind == 'drawer') expect(drawer.extent, 302);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(surface).dy, closeTo(bottom, 1));
      if (kind == 'drawer') expect(drawer.extent, 422);
    });
  }

  for (final kind in ['popover', 'menu', 'drawer']) {
    for (final nested in [false, true]) {
      testWidgets(
        '$kind sheet stays above the keyboard when the trigger scaffold resizes its body (nested navigator=$nested)',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 844);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetViewInsets);
          final popup = PopoverController<void, void>();
          final drawer = DrawerController<void, void>(
            points: const [DrawerSnap.fraction(.5)],
          );
          final widget = switch (kind) {
            'menu' => SdkMenu(
              label: 'Open',
              controller: SdkMenuController(const [
                MenuEntry('item', 'Measured'),
              ]),
              presentation: PopupPresentation.sheet,
            ),
            'drawer' => SdkDrawer(
              title: 'Details',
              trigger: 'Open',
              controller: drawer,
              content: (_) => const Text('Measured'),
            ),
            _ => SdkPopover(
              label: 'Details',
              trigger: 'Open',
              controller: popup,
              content: (_) => const Text('Measured'),
              presentation: PopupPresentation.sheet,
            ),
          };
          final trigger = Align(alignment: Alignment.topLeft, child: widget);
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: nested
                    ? Navigator(
                        onGenerateRoute: (_) => PageRouteBuilder<void>(
                          pageBuilder: (_, _, _) => trigger,
                        ),
                      )
                    : trigger,
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          final surface = kind == 'drawer'
              ? find.byType(AnimatedContainer)
              : find.text('Measured');
          final before = tester.getBottomLeft(surface).dy;
          tester.view.viewInsets = const FakeViewPadding(bottom: 240);
          await tester.pumpAndSettle();
          expect(tester.getBottomLeft(surface).dy, closeTo(before - 240, 1));
          if (kind == 'drawer') expect(drawer.extent, 302);
          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
          expect(tester.getBottomLeft(surface).dy, closeTo(before, 1));
          if (kind == 'drawer') expect(drawer.extent, 422);
        },
      );
    }
  }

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
