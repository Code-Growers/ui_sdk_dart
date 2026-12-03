import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'replacing toolbar items retains the editor and releases removed focus nodes',
    (tester) async {
      const field = ToolbarItem.input('f', 'Filter');
      final toolbar = ToolbarController(const [
        ToolbarItem.button('a', 'A'),
        field,
      ]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkToolbar(controller: toolbar, label: 'Tools'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      toolbar.focus('f');
      await tester.pump();
      await tester.enterText(find.byType(EditableText), 'draft');
      final before = tester.widget<EditableText>(find.byType(EditableText));
      toolbar.replaceParts(const [
        field,
        ToolbarItem.link('b', 'B', href: '#b'),
      ]);
      await tester.pump();
      final after = tester.widget<EditableText>(find.byType(EditableText));
      expect(after.controller, same(before.controller));
      expect(after.focusNode.hasPrimaryFocus, isTrue);
      expect(after.controller.text, 'draft');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(toolbar.active, 'b');
      toolbar.replaceParts(const [field]);
      await tester.pump();
      expect(after.focusNode.skipTraversal, isFalse);
    },
  );

  testWidgets(
    'vertical arrows keep a multiline toolbar editor focused at both ends',
    (tester) async {
      const notes = 'one two three four five six seven eight nine ten';
      final toolbar = ToolbarController(const [
        ToolbarItem.input('notes', 'Notes', multiline: true, initial: notes),
        ToolbarItem.button('next', 'Next'),
      ], vertical: true);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkToolbar(controller: toolbar, label: 'Tools'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      toolbar.focus('notes');
      await tester.pumpAndSettle();
      final editor = tester.widget<EditableText>(find.byType(EditableText));
      for (final (offset, key) in [
        (0, LogicalKeyboardKey.arrowUp),
        (notes.length, LogicalKeyboardKey.arrowDown),
      ]) {
        editor.controller.selection = TextSelection.collapsed(offset: offset);
        await tester.sendKeyEvent(key);
        await tester.pump();
        expect(editor.focusNode.hasPrimaryFocus, isTrue);
        expect(toolbar.active, 'notes');
      }
    },
  );

  testWidgets('toolbar moves focus through a text field and activates a link', (
    tester,
  ) async {
    final visited = <String>[];
    final c = ToolbarController([
      const ToolbarItem.button('edit', 'Edit'),
      const ToolbarItem.input('f', 'Filter', initial: 'abc'),
      const ToolbarItem.link('docs', 'Docs', href: '/docs'),
    ]);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkToolbar(
              controller: c,
              label: 'Tools',
              onNavigate: visited.add,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    c.focus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(c.active, 'f');
    final edit = tester.widget<EditableText>(find.byType(EditableText));
    expect(edit.focusNode.hasPrimaryFocus, isTrue);
    expect(edit.controller.selection.extentOffset, 3);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(c.active, 'docs');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(visited, ['/docs']);
  });
}
