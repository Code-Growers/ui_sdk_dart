import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('virtual tree moves its window to the keyboard target', (
    tester,
  ) async {
    final tree = TreeController([
      for (var i = 0; i < 150; i++) TreeItem('f$i', 'File $i'),
    ]);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkTree(
              label: 'Files',
              controller: tree,
              viewportExtent: 100,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('File 149'), findsNothing);
    await tester.tap(find.text('File 0'));
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(tree.active, 'f149');
    expect(find.text('File 149').hitTestable(), findsOneWidget);
  });
  testWidgets(
    'keyboard navigates expanded rows and restores focus on collapse',
    (tester) async {
      final tree = TreeController([
        TreeItem('p', 'Parent', children: [TreeItem('c', 'Child')]),
      ], checkable: true);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkTree(label: 'Files', controller: tree),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Parent'));
      await tester.pump();
      expect(find.text('Child'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(tree.checked, ['c']);
      tree.setExpanded([]);
      await tester.pump();
      expect(tree.active, 'p');
      expect(find.text('Child'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(find.text('Child'), findsOneWidget);
    },
  );
}
