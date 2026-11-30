import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('drag and keyboard resize the measured panel widths', (
    tester,
  ) async {
    final c = ResizableController(const [
      ResizablePanel('Files', min: PanelSize(15), collapsible: true),
      ResizablePanel('Preview'),
    ]);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SizedBox(
              width: 408,
              height: 100,
              child: SdkResizable(
                controller: c,
                handleLabel: (_) => 'File list width',
                panelBuilder: (p) => Text(p.id),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final handle = find.bySemanticsLabel('File list width').first;
    final start = tester.getCenter(handle);
    final g = await tester.startGesture(start);
    await g.moveBy(const Offset(20, 0));
    await tester.pump();
    await g.moveBy(const Offset(60, 0));
    await g.up();
    await tester.pumpAndSettle();
    expect(c.layout.first, greaterThan(60));
    await tester.tapAt(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(c.isCollapsed(0), isTrue);
  });
}
