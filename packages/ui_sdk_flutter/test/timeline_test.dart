import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('imperative focus and feed paging survive reorder', (
    tester,
  ) async {
    const items = [
      TimelineItem('a', 'First'),
      TimelineItem('b', 'Second', status: TimelineStatus.current),
    ];
    final controller = TimelineController(items, feed: true);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkTimeline(controller: controller, label: 'History'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    controller.focus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pumpAndSettle();
    expect(controller.active, 'a');
    controller.replaceItems(items.reversed);
    await tester.pumpAndSettle();
    expect(controller.active, 'a');
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pumpAndSettle();
    expect(controller.active, 'b');
    controller.replaceItems([items.first]);
    await tester.pumpAndSettle();
    expect(controller.active, 'a');
  });
}
