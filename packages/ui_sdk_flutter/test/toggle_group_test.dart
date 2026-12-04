import 'dart:ui' show SemanticsAction;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'a custom group slot follows Flutter fieldset and selection changes',
    (tester) async {
      final c = ToggleGroupController(const [ToggleItem('a', 'Align')]);
      Future<void> render(bool disabled) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkFieldSet(
            legend: 'Tools',
            disabled: disabled,
            children: [
              SdkPrimitive(
                definition: toggleGroupPrimitive,
                options: ToggleGroupOptions(controller: c),
                builder: (instance) => SdkPrimitivePart(
                  slot: 'group',
                  builder: (_) {
                    final group = instance.parts.group.resolve(null);
                    return Text(
                      group.disabled ? 'Disabled' : group.value.join(','),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
      await render(true);
      expect(find.text('Disabled'), findsOneWidget);
      expect(c.toggle('a'), false);
      await render(false);
      expect(c.toggle('a'), true);
      await tester.pump();
      expect(find.text('a'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(c.hasListeners, false);
    },
  );

  testWidgets('a semantic press claims the tab stop before a vetoed change', (
    tester,
  ) async {
    String? activeDuringChange;
    late final ToggleGroupController controller;
    controller = ToggleGroupController(
      const [
        ToggleItem('bold', 'Bold'),
        ToggleItem('italic', 'Italic'),
        ToggleItem('locked', 'Locked', disabled: true),
      ],
      onChange: (change) {
        activeDuringChange = controller.active;
        change.cancel();
      },
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkToggleGroup(label: 'Format', controller: controller),
      ),
    );
    controller.focus('bold');
    await tester.pumpAndSettle();
    final node = tester.getSemantics(find.text('Italic'));
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(activeDuringChange, 'italic');
    expect(controller.value, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(controller.active, 'locked');
  });

  testWidgets(
    'fieldset blocks Toggle Group controller and observed presses until release',
    (tester) async {
      final c = ToggleGroupController(const [ToggleItem('a', 'Align')]);
      final registry = ObservationRegistry();
      addTearDown(c.dispose);
      Future<void> render(bool disabled) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkObservationScope(
            registry: registry,
            child: SdkFieldSet(
              legend: 'Tools',
              disabled: disabled,
              children: [SdkToggleGroup(label: 'Format', controller: c)],
            ),
          ),
        ),
      );
      await render(true);
      expect(c.toggle('a'), false);
      expect(registry.snapshot().single.actions, isEmpty);
      expect(c.setValue(['a']), true);
      await render(false);
      expect(registry.snapshot().single.actions, contains('toggle'));
      expect(c.toggle('a'), true);
      await render(true);
      await tester.pumpWidget(const SizedBox());
      expect(c.toggle('a'), true);
    },
  );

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
