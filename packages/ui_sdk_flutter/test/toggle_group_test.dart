import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('grouped Toggle callbacks retain the touch and keyboard events', (
    tester,
  ) async {
    late ToggleChange item;
    late ToggleGroupChange group;
    final c = ToggleGroupController([
      ToggleItem('a', 'A', onChange: (change) => item = change),
    ], onChange: (change) => group = change);
    addTearDown(c.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkToggleGroup(label: 'Tools', controller: c),
      ),
    );
    await tester.tap(find.text('A'));
    await tester.pump();
    expect(item.source, ChangeSource.touch);
    expect(group.event, same(item.event));
    expect(item.event, isA<TapUpDetails>());
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(item.source, ChangeSource.keyboard);
    expect(group.event, same(item.event));
    expect(item.event, isA<KeyDownEvent>());
    expect(c.value, isEmpty);
  });

  testWidgets('arrow moves to disabled toggles without activating them', (
    tester,
  ) async {
    final c = ToggleGroupController(
      const [
        ToggleItem('a', 'A'),
        ToggleItem('b', 'B', disabled: true),
        ToggleItem('c', 'C'),
      ],
      initial: ['a'],
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => Center(
          child: SdkToggleGroup(label: 'Sections', controller: c),
        ),
      ),
    );
    c.roving.focus('a');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(c.active, 'b');
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(c.value, ['a']);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(c.value, ['c']);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
}
