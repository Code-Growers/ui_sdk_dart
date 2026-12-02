import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'replacing and unmounting the controller releases the old subscription',
    (tester) async {
      final first = TabsController(['a', 'b']);
      final second = TabsController(['a', 'b']);
      Widget view(TabsController tabs) => Directionality(
        textDirection: TextDirection.ltr,
        child: SdkTabs(
          controller: tabs,
          tabBuilder: (v, s, f) => Text(v),
          panelBuilder: (v) => Text('Panel $v'),
        ),
      );
      await tester.pumpWidget(view(first));
      await tester.pumpWidget(view(second));
      first.activate('b');
      await tester.pump();
      expect(find.text('Panel a'), findsOneWidget);
      second.activate('b');
      await tester.pump();
      expect(find.text('Panel b'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      second.activate('a');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('move focus past a disabled tab and activate with Enter', (
    tester,
  ) async {
    final tabs = TabsController(
      ['a', 'b', 'c'],
      disabled: {'b'},
      activation: TabsActivation.manual,
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkTabs(
          controller: tabs,
          tabBuilder: (v, s, f) => Text(v),
          panelBuilder: (v) => Text('Panel $v'),
        ),
      ),
    );
    await tester.tap(find.text('a'));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    expect(tabs.focused, 'a');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(tabs.focused, 'b');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(tabs.focused, 'c');
    expect(find.text('Panel a'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.text('Panel c'), findsOneWidget);
    tabs.activate('a');
    await tester.pump();
    expect(find.text('Panel a'), findsOneWidget);
  });
}
