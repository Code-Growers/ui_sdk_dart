import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'the shared viewport aligns to the menu and follows its trigger in Tab order',
    (tester) async {
      final c = NavigationMenuController(const [
        NavigationItem('first', 'First'),
        NavigationItem(
          'second',
          'Second',
          links: [NavigationLink('tasks', 'Tasks', '/tasks')],
        ),
        NavigationItem('third', 'Third', href: '/third'),
      ]);
      String? destination;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, __) => Center(
            child: SdkNavigationMenu(
              label: 'Project',
              controller: c,
              sharedViewport: true,
              onNavigate: (href) => destination = href,
            ),
          ),
        ),
      );
      c.toggle('second');
      c.focus('second');
      await tester.pumpAndSettle();
      final first = tester.getRect(find.text('First'));
      final second = tester.getRect(find.text('Second'));
      final panel = tester.getRect(find.text('Tasks'));
      expect(panel.top, greaterThanOrEqualTo(second.bottom));
      expect(panel.left, first.left);
      expect(panel.left, lessThan(second.left));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(destination, '/tasks');
      expect(c.value, isNull);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    },
  );

  testWidgets('keyboard enters the panel and activates its link', (
    tester,
  ) async {
    final c = NavigationMenuController(const [
      NavigationItem(
        'build',
        'Build',
        links: [NavigationLink('log', 'Log', '/log')],
      ),
    ]);
    String? href;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => Center(
          child: SdkNavigationMenu(
            label: 'Project',
            controller: c,
            onNavigate: (s) => href = s,
          ),
        ),
      ),
    );
    c.focus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('Log'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(href, '/log');
    expect(c.value, null);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
}
