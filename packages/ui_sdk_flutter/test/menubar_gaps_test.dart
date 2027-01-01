import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  // menubar.test.ts
  testWidgets(
    'in a vertical menubar, the arrow back toward it closes the menu and the other does nothing',
    (tester) async {
      final file = SdkMenuController(const [MenuEntry('new', 'New')]);
      final edit = SdkMenuController(const [MenuEntry('copy', 'Copy')]);
      final bar = MenubarController([
        MenubarEntry('file', 'File', file),
        MenubarEntry('edit', 'Edit', edit),
      ], vertical: true);
      addTearDown(() {
        file.dispose();
        edit.dispose();
      });
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Align(
              alignment: Alignment.topLeft,
              child: SdkMenubar(label: 'Main', controller: bar),
            ),
          ),
        ),
      );
      await tester.tap(find.text('File'));
      await tester.pumpAndSettle();
      expect(file.open, isTrue);
      expect(find.text('New'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(file.open, isTrue);
      expect(edit.open, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(file.open, isFalse);
      expect(edit.open, isFalse);
      expect(file.closeReason, MenuReason.escape);
    },
  );

  // menubar.spec.ts
  testWidgets(
    'after a press, Left opens the previous menu while the pointer rests on the trigger',
    (tester) async {
      final menus = [
        for (final entry in ['New', 'Undo', 'Zoom'])
          SdkMenuController([MenuEntry(entry, entry)]),
      ];
      final bar = MenubarController([
        MenubarEntry('file', 'File', menus[0]),
        MenubarEntry('edit', 'Edit', menus[1]),
        MenubarEntry('view', 'View', menus[2]),
      ]);
      addTearDown(() {
        bar.dispose();
        for (final menu in menus) {
          menu.dispose();
        }
      });
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Align(
              alignment: Alignment.topLeft,
              child: SdkMenubar(label: 'Main', controller: bar),
            ),
          ),
        ),
      );
      final view = tester.getCenter(find.text('View'));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: view);
      await mouse.down(view);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(bar.open, 'view');
      for (final (id, menu) in [('edit', menus[1]), ('file', menus[0])]) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(bar.open, id);
        expect(menu.active, isNotNull);
      }
    },
  );
}
