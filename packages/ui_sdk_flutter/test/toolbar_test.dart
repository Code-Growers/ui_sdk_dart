import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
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
