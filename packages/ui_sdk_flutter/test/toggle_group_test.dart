import 'dart:ui' show SemanticsAction;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'a direct Toggle action rechecks exclusion after asynchronous confirmation',
    (tester) async {
      final registry = ObservationRegistry();
      final c = ToggleController();
      Future<void> render(bool hidden) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkObservationScope(
            registry: registry,
            child: ExcludeSemantics(
              excluding: hidden,
              child: SdkToggle(
                label: 'Back',
                controller: c,
                child: const Text('Back'),
              ),
            ),
          ),
        ),
      );
      await render(false);
      final step = AgentStep('Back', 'setPressed', [true]);
      expect(
        (await registry.act(
          [step],
          allow: (_, _) async {
            await render(true);
            return true;
          },
        )).status,
        AgentStatus.unavailable,
      );
      expect(c.isPressed, false);
      await render(false);
      expect((await registry.act([step])).status, AgentStatus.completed);
      expect(c.isPressed, true);
    },
  );

  testWidgets(
    'a custom group observes current visible semantic labels and disabled children',
    (tester) async {
      final registry = ObservationRegistry();
      final c = ToggleGroupController([], multiple: true);
      Future<void> render(bool hide, bool disabled) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkPrimitive(
            definition: toggleGroupPrimitive,
            options: ToggleGroupOptions(controller: c),
            observer: registry,
            observationLabel: 'Format',
            builder: (_) => Row(
              children: [
                ExcludeSemantics(
                  excluding: hide,
                  child: const SdkToggle(
                    value: 'a',
                    child: Row(
                      children: [
                        SdkToggleIcon(child: Text('Decoration')),
                        Text('Align'),
                      ],
                    ),
                  ),
                ),
                SdkToggle(
                  value: 'b',
                  disabled: disabled,
                  child: Text(hide ? 'Italic' : 'Bold'),
                ),
              ],
            ),
          ),
        ),
      );
      await render(false, false);
      await tester.pumpAndSettle();
      List<String> labels() => registry
          .query(within: 'Format')
          .single
          .items
          .map((i) => i.label)
          .toList();
      expect(labels(), ['Align', 'Bold']);
      await render(true, true);
      await tester.pumpAndSettle();
      expect(labels(), ['Italic']);
      expect(
        registry.query(within: 'Format').single.items.single.disabled,
        true,
      );
      for (final key in ['a', 'b']) {
        expect(
          (await registry.act([
            AgentStep('Format', 'toggle', [key]),
          ])).status,
          AgentStatus.refused,
        );
      }
      await render(false, false);
      await tester.pumpAndSettle();
      expect(
        (await registry.act([
          AgentStep('Format', 'toggle', ['a']),
        ])).status,
        AgentStatus.completed,
      );
    },
  );

  testWidgets(
    'separately composed toggles follow selection and keyboard focus across reordering',
    (tester) async {
      final c = ToggleGroupController([], multiple: true);
      final child = ToggleController();
      final events = <ToggleChange>[];
      Future<void> render(List<String> keys) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkPrimitive(
            definition: toggleGroupPrimitive,
            options: ToggleGroupOptions(controller: c),
            builder: (_) => SdkPrimitivePart(
              slot: 'group',
              builder: (_) => Row(
                children: [
                  for (final key in keys)
                    SdkToggle(
                      key: ValueKey(key),
                      value: key,
                      controller: key == 'b' ? child : null,
                      disabled: key == 'c',
                      onChange: events.add,
                      child: Text(key),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await render(['a', 'b', 'c']);
      await tester.pumpAndSettle();
      await tester.tap(find.text('b'));
      await tester.pumpAndSettle();
      expect(c.value, ['b']);
      expect(child.isPressed, true);
      expect(events.single.event, isA<TapUpDetails>());
      await render(['b', 'a', 'c']);
      await tester.pumpAndSettle();
      c.focus('b');
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(c.active, 'a');
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(c.value, ['b', 'a']);
      expect(events.last.event, isA<KeyDownEvent>());
      await render(['a', 'c']);
      await tester.pumpAndSettle();
      expect(c.items.map((i) => i.value), ['a', 'c']);
      expect(child.setPressed(false), false);
      await render(['a', 'b', 'c']);
      await tester.pumpAndSettle();
      expect(child.isPressed, true);
      await tester.pumpWidget(const SizedBox());
      expect(c.hasListeners, false);
    },
  );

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

  testWidgets('an agent asks for the mark on one toggle of a group', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final c = ToggleGroupController(const [
      ToggleItem('a', 'A'),
      ToggleItem('b', 'B', confirm: 'Shares it'),
    ]);
    await tester.pumpWidget(
      SdkObservationScope(
        registry: registry,
        child: WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => SdkToggleGroup(label: 'Mode', controller: c),
        ),
      ),
    );
    Future<AgentStatus> toggle(String key) async => (await registry.act([
      AgentStep('Mode', 'toggle', [key]),
    ])).status;
    expect(await toggle('b'), AgentStatus.confirmationRequired);
    c.setValue(['b']);
    // Pressing the other one releases it.
    expect(await toggle('a'), AgentStatus.confirmationRequired);
    expect(c.value, ['b']);
    c.setValue([]);
    expect(await toggle('a'), AgentStatus.completed);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
}
