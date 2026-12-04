import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

class _Trigger extends StatelessWidget {
  const _Trigger();
  @override
  Widget build(BuildContext context) {
    final root = togglePrimitive.of(context).parts.root.resolve(null);
    return GestureDetector(
      onTap: root.press,
      child: Text(root.pressed ? 'on' : 'off'),
    );
  }
}

void main() {
  testWidgets('a custom Toggle honors its fieldset and focuses its root', (
    tester,
  ) async {
    final c = ToggleController(), node = FocusNode();
    addTearDown(node.dispose);
    Future<void> render(bool disabled) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkFieldSet(
          legend: 'Group',
          disabled: disabled,
          children: [
            SdkPrimitive(
              definition: togglePrimitive,
              options: ToggleOptions(controller: c),
              builder: (instance) => SdkPrimitivePart(
                slot: 'root',
                builder: (_) => Focus(
                  focusNode: node,
                  child: Text(
                    instance.parts.root.resolve(null).disabled
                        ? 'Disabled'
                        : 'Enabled',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await render(true);
    expect(find.text('Disabled'), findsOneWidget);
    expect(c.setPressed(true), false);
    await render(false);
    expect(c.toggle(), true);
    c.focus();
    await tester.pump();
    expect(node.hasPrimaryFocus, true);
    expect(find.text('Enabled'), findsOneWidget);
  });

  testWidgets(
    'custom disclosure controllers focus mounted triggers in widget order',
    (tester) async {
      final a = FocusNode(),
          b = FocusNode(),
          single = FocusNode(),
          outside = FocusNode();
      final nested = FocusNode(), hidden = FocusNode();
      final collapse = CollapsibleController();
      final first = AccordionController([
        'absent',
        'a',
        'b',
        'nested',
        'hidden',
      ]);
      final replacement = AccordionController(first.items);
      addTearDown(() {
        for (final node in [a, b, single, nested, hidden, outside]) {
          node.dispose();
        }
      });
      Widget trigger(String key, FocusNode node) => SdkPrimitivePart(
        key: ValueKey(key),
        slot: 'trigger',
        properties: {'value': key},
        builder: (_) => Focus(focusNode: node, child: Text(key)),
      );
      Future<void> render(
        AccordionController accordion, {
        bool swapped = false,
      }) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              Focus(focusNode: outside, child: const Text('Outside')),
              SdkPrimitive(
                definition: accordionPrimitive,
                options: AccordionOptions(controller: accordion),
                builder: (_) => Column(
                  children: [
                    Offstage(child: trigger('hidden', hidden)),
                    SdkPrimitive(
                      definition: accordionPrimitive,
                      options: const AccordionOptions.declarative(),
                      builder: (_) => trigger('nested', nested),
                    ),
                    if (!swapped) trigger('a', a),
                    trigger('b', b),
                    if (swapped) trigger('a', a),
                  ],
                ),
              ),
              SdkPrimitive(
                definition: collapsiblePrimitive,
                options: CollapsibleOptions(controller: collapse),
                builder: (_) => SdkPrimitivePart(
                  slot: 'trigger',
                  builder: (_) =>
                      Focus(focusNode: single, child: const Text('Details')),
                ),
              ),
            ],
          ),
        ),
      );
      await render(first);
      first.focus();
      await tester.pump();
      expect(a.hasPrimaryFocus, true);
      collapse.focus();
      await tester.pump();
      expect(single.hasPrimaryFocus, true);
      first.focus('b');
      await tester.pump();
      expect(b.hasPrimaryFocus, true);
      await render(replacement, swapped: true);
      outside.requestFocus();
      await tester.pump();
      first.focus('b');
      replacement.focus('hidden');
      replacement.focus('nested');
      await tester.pump();
      expect(outside.hasPrimaryFocus, true);
      replacement.focus();
      await tester.pump();
      expect(b.hasPrimaryFocus, true);
      await tester.pumpWidget(const SizedBox());
      replacement.focus();
      collapse.focus();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a custom Collapsible follows fieldset and explicit disabled state',
    (tester) async {
      final controller = CollapsibleController();
      late CollapsibleTrigger trigger;
      late CollapsiblePanel panel;
      Future<void> render(bool fieldset, bool explicit) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkFieldSet(
            legend: 'Group',
            disabled: fieldset,
            children: [
              SdkPrimitive(
                definition: collapsiblePrimitive,
                options: CollapsibleOptions(
                  controller: controller,
                  disabled: explicit,
                ),
                builder: (instance) {
                  trigger = instance.parts.trigger.resolve(null);
                  panel = instance.parts.panel.resolve(
                    const CollapsiblePanelProps(),
                  );
                  return Text(
                    instance.parts.root.resolve(null).disabled
                        ? 'Disabled'
                        : 'Enabled',
                  );
                },
              ),
            ],
          ),
        ),
      );
      await render(true, false);
      expect(find.text('Disabled'), findsOneWidget);
      expect(trigger.disabled, true);
      expect(trigger.press(), false);
      expect(panel.disabled, true);
      expect(panel.reveal(), true);
      await tester.pump();
      expect(panel.opening, PanelOpening.instant);
      expect(controller.close(), true);
      await render(false, true);
      expect(trigger.press(), false);
      await render(false, false);
      expect(find.text('Enabled'), findsOneWidget);
      expect(trigger.press(), true);
      expect(controller.isOpen, true);
    },
  );

  testWidgets(
    'custom Accordion choices follow rendered labels, order, and semantics',
    (tester) async {
      final registry = ObservationRegistry();
      final sections = AccordionController([
        'a',
        'b',
        'c',
        'd',
        'nested',
        'unmounted',
      ], multiple: true);
      Future<void> render({bool swapped = false}) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkPrimitive(
            definition: accordionPrimitive,
            options: AccordionOptions(controller: sections),
            observer: registry,
            observationLabel: 'Help',
            builder: (_) {
              Widget trigger(String key, Widget label) => SdkPrimitivePart(
                key: ValueKey(key),
                slot: 'trigger',
                properties: {'value': key},
                builder: (_) => label,
              );
              final a = trigger(
                'a',
                Row(
                  children: [
                    const ExcludeSemantics(child: Text('Icon')),
                    Text(swapped ? 'Invoices' : 'Billing'),
                  ],
                ),
              );
              final b = trigger(
                'b',
                Semantics(
                  label: 'Returns',
                  excludeSemantics: true,
                  child: const Text('R'),
                ),
              );
              return Column(
                children: [
                  if (!swapped) a,
                  b,
                  if (swapped) a,
                  trigger(
                    'c',
                    Semantics(enabled: false, child: const Text('Staff')),
                  ),
                  trigger('d', const Offstage(child: Text('Private'))),
                  SdkPrimitive(
                    definition: accordionPrimitive,
                    options: const AccordionOptions.declarative(),
                    builder: (_) =>
                        trigger('nested', const Text('Nested choice')),
                  ),
                ],
              );
            },
          ),
        ),
      );
      Future<AgentStatus> act(String method, List<Object?> args) async =>
          (await registry.act([AgentStep('Help', method, args)])).status;
      await render();
      final choices = registry.query(within: 'Help').single.items;
      expect(choices.map((item) => item.label), [
        'Billing',
        'Returns',
        'Staff',
      ]);
      expect(choices.last.disabled, true);
      expect(await act('open', ['Staff']), AgentStatus.refused);
      expect(await act('open', ['unmounted']), AgentStatus.refused);
      await render(swapped: true);
      expect(
        registry.query(within: 'Help').single.items.map((item) => item.label),
        ['Returns', 'Invoices', 'Staff'],
      );
      expect(await act('open', ['Billing']), AgentStatus.refused);
      expect(await act('openAll', []), AgentStatus.completed);
      expect(sections.value, ['b', 'a']);
    },
  );

  testWidgets(
    'fieldset changes reach custom slots and built-in Accordion controllers',
    (tester) async {
      final builtIn = AccordionController(['built-in'], multiple: true);
      final custom = AccordionController(['custom'], multiple: true);
      late AccordionTrigger trigger;
      Future<void> render(bool disabled) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkFieldSet(
            legend: 'Sections',
            disabled: disabled,
            children: [
              SdkAccordion(
                controller: builtIn,
                triggerBuilder: (key, _) => Text(key),
                panelBuilder: Text.new,
              ),
              SdkPrimitive(
                definition: accordionPrimitive,
                options: AccordionOptions(controller: custom),
                builder: (instance) {
                  trigger = instance.parts.trigger.resolve(
                    const AccordionTriggerProps('custom'),
                  );
                  return Text(trigger.disabled ? 'Disabled' : 'Enabled');
                },
              ),
            ],
          ),
        ),
      );
      await render(true);
      expect(find.text('Disabled'), findsOneWidget);
      expect(trigger.press(), false);
      expect(builtIn.openAll(), false);
      expect(custom.openAll(), false);
      expect(custom.open('custom'), true);
      expect(custom.closeAll(), false);
      await render(false);
      expect(find.text('Enabled'), findsOneWidget);
      expect(trigger.press(), true);
      expect(builtIn.openAll(), true);
      await render(true);
      await tester.pumpWidget(const SizedBox());
      expect(builtIn.closeAll(), true);
      expect(custom.openAll(), true);
    },
  );

  testWidgets(
    'composed accordion parts inherit the item value and track the controller',
    (tester) async {
      final sections = AccordionController([]);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkPrimitive(
            definition: accordionPrimitive,
            options: AccordionOptions(controller: sections),
            builder: (instance) => SdkPrimitivePart(
              slot: 'item',
              properties: const {'value': 'billing'},
              builder: (_) => SdkPrimitivePart(
                slot: 'trigger',
                builder: (props) {
                  final trigger = instance.parts.trigger.resolve(
                    AccordionTriggerProps(props['value'] as String),
                  );
                  return GestureDetector(
                    onTap: trigger.press,
                    child: Text(
                      trigger.open ? 'Close billing' : 'Open billing',
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      expect(sections.items, ['billing']);
      await tester.tap(find.text('Open billing'));
      await tester.pump();
      expect(sections.value, ['billing']);
      expect(find.text('Close billing'), findsOneWidget);
      sections.closeAll();
      await tester.pump();
      expect(find.text('Open billing'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(sections.items, isEmpty);
    },
  );

  testWidgets(
    'composed item parts inherit a map-backed key from the nearest item',
    (tester) async {
      final def = PrimitiveDefinition<int, int, int, int>(
        name: 'cards',
        schema: const PrimitiveSchema({}, {
          'item': {'value': SchemaField('key')},
          'label': {'value': SchemaField('string', from: 'item')},
        }),
        initial: (v) => v,
        api: (_) => 0,
        parts: (_, _) => 0,
      );
      final item = {'id': 42};
      final host = SdkPrimitive(
        definition: def,
        options: 0,
        builder: (_) => SdkPrimitivePart(
          slot: 'item',
          properties: {'value': item},
          builder: (own) {
            expect(own['value'], same(item));
            expect(own['id'], '42');
            return SdkPrimitivePart(
              slot: 'label',
              builder: (props) => Text("${props['value']}"),
            );
          },
        ),
      );
      await tester.pumpWidget(
        Directionality(textDirection: TextDirection.ltr, child: host),
      );
      expect(find.text('42'), findsOneWidget);
    },
  );

  testWidgets(
    'snapshots follow keyed widgets as records move around a nested control',
    (tester) async {
      final registry = ObservationRegistry();
      Widget button(String label) => SdkButton(
        key: ValueKey(label),
        observationLabel: label,
        builder: (_) => Text(label),
        action: () {},
      );
      final group = SdkPrimitive(
        key: const ValueKey('group'),
        definition: togglePrimitive,
        options: const ToggleOptions(),
        observationLabel: 'Record',
        builder: (_) => button('Edit'),
      );
      Future<void> mount(bool reversed) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkObservationScope(
            registry: registry,
            child: Column(
              children: [
                if (!reversed) button('Notes'),
                group,
                if (reversed) button('Notes'),
              ],
            ),
          ),
        ),
      );
      await mount(false);
      final original = registry.snapshot();
      expect(original.map((entry) => entry.label), ['Notes', 'Record', 'Edit']);
      await mount(true);
      final moved = registry.query();
      expect(moved.map((entry) => entry.label), ['Record', 'Edit', 'Notes']);
      expect(moved.map((entry) => entry.ref), [
        original[1].ref,
        original[2].ref,
        original[0].ref,
      ]);
    },
  );

  testWidgets(
    'separately composed slot props follow nearest groups and explicit overrides',
    (tester) async {
      final def = PrimitiveDefinition<int, int, int, int>(
        name: 'select',
        initial: (o) => o,
        api: (ctx) => 0,
        parts: (ctx, api) => 0,
      );
      SdkPrimitivePart part(String id, {bool override = false}) =>
          SdkPrimitivePart(
            slot: 'group',
            attributes: {'id': id},
            builder: (_) => SdkPrimitivePart(
              slot: 'group-label',
              properties: {if (override) 'group': 'override'},
              builder: (props) => Text('${props['group']}'),
            ),
          );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkPrimitive(
            definition: def,
            options: 0,
            builder: (_) =>
                Column(children: [part('a'), part('b', override: true)]),
          ),
        ),
      );
      expect(find.text('a'), findsOneWidget);
      expect(find.text('override'), findsOneWidget);
    },
  );
  testWidgets(
    'custom primitive retains internal state and accepts new owner options',
    (tester) async {
      Widget view(ToggleOptions options) => Directionality(
        textDirection: TextDirection.ltr,
        child: SdkPrimitive(
          definition: togglePrimitive,
          options: options,
          builder: (_) => const _Trigger(),
        ),
      );
      await tester.pumpWidget(view(const ToggleOptions()));
      await tester.tap(find.text('off'));
      await tester.pump();
      expect(find.text('on'), findsOneWidget);
      await tester.pumpWidget(view(const ToggleOptions()));
      expect(find.text('on'), findsOneWidget);
      await tester.pumpWidget(view(const ToggleOptions(pressed: false)));
      expect(find.text('off'), findsOneWidget);
      await tester.tap(find.text('off'));
      await tester.pump();
      expect(find.text('off'), findsOneWidget);
    },
  );
}
