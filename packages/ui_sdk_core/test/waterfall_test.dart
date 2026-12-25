import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  final child = WaterfallSpan('child', 'Child', -10, 14),
      root = WaterfallSpan('root', 'Root', 2, 18, children: [child]),
      other = WaterfallSpan('other', 'Other', 19, 5);
  test(
    'time domain includes hidden descendants and bars clip at both edges',
    () {
      final c = WaterfallController([root, other]);
      expect(c.range, (start: -10.0, end: 24.0));
      c.setRange((start: 0, end: 20));
      expect(c.placement(child), (start: 0.0, size: 20.0));
      expect(c.placement(other), (start: 95.0, size: 5.0));
      expect(c.ticks(3).map((t) => t.time), [0, 5, 10]);
      expect(c.rows.length, 2);
      c.setRange((start: 3, end: 3));
      expect(c.ticks().single.time, 3);
      expect(c.placement(root).size, 0);
    },
  );
  test(
    'agent expansion resolves a visible label and accepts the current branch state',
    () async {
      var changes = 0;
      final controller = WaterfallController([
        root,
      ], onExpand: (_) => changes++);
      final registry = ObservationRegistry();
      final binding = ValueObservationBinding<String?>();
      controller.bindObservation(binding, registry, label: 'Trace');
      addTearDown(binding.dispose);
      Future<AgentStatus> act(String action, Object item) async =>
          (await registry.act([
            AgentStep('Trace', action, [item]),
          ])).status;
      expect(await act('collapse', 'Root'), AgentStatus.completed);
      expect(await act('expand', 'Root'), AgentStatus.completed);
      expect(await act('expand', 'Root'), AgentStatus.completed);
      expect(await act('expand', 'Child'), AgentStatus.refused);
      expect(await act('collapse', ['root']), AgentStatus.refused);
      expect(controller.expanded, ['root']);
      expect(changes, 1);
    },
  );

  test(
    'trace queries and writes include known collapsed spans and large traces report their count',
    () async {
      final controller = WaterfallController([root, other]);
      final registry = ObservationRegistry();
      final binding = ValueObservationBinding<String?>();
      controller.bindObservation(binding, registry, label: 'Trace');
      addTearDown(binding.dispose);
      final ref = registry.snapshot().single.ref;
      expect(registry.snapshot().single.items.map((row) => row.value), [
        'root',
        'child',
        'other',
      ]);
      expect(
        (await registry.act([
          AgentStep('Trace', 'setValue', ['CHILD']),
        ])).status,
        AgentStatus.completed,
      );
      expect(controller.selected, 'child');
      expect(controller.expanded, isEmpty);
      controller.replaceItems([
        for (var i = 0; i < 12; i++)
          WaterfallSpan('id$i', 'Span $i', i.toDouble(), 4),
      ]);
      final short = registry.snapshot().single;
      expect(short.ref, ref);
      expect(short.items, isEmpty);
      expect(short.moreItems, 12);
      final page = registry
          .query(within: 'Trace', from: 8, itemLimit: 2)
          .single;
      expect(page.items.map((item) => item.value), ['id8', 'id9']);
      expect(page.moreItems, 2);
      controller.replaceItems([root, WaterfallSpan('second', 'Child', 0, 1)]);
      expect(
        (await registry.act([
          AgentStep('Trace', 'setValue', ['CHILD']),
        ])).status,
        AgentStatus.refused,
      );
      expect(controller.selected, isNull);
    },
  );
  test('the agent cannot change selection to an unknown span', () async {
    final controller = WaterfallController([root, other], selected: 'other');
    final registry = ObservationRegistry();
    final binding = ValueObservationBinding<String?>();
    controller.bindObservation(binding, registry, label: 'Trace');
    addTearDown(binding.dispose);
    final result = await registry.act([
      AgentStep('Trace', 'setValue', ['missing']),
    ]);
    expect(result.status, AgentStatus.refused);
    expect(controller.selected, 'other');
  });
  test('reveal expands ancestors and row navigation preserves the column', () {
    final c = WaterfallController([root, other]);
    c.reveal('child');
    expect(c.active, 'child');
    expect(c.expanded, ['root']);
    c.key('ArrowRight');
    c.key('ArrowDown');
    expect(c.active, 'other');
    expect(c.column, 1);
    c.key('End');
    expect(c.column, 2);
    c.key('Home', modifier: true);
    expect(c.active, 'root');
    expect(c.column, 2);
    c.key('Enter');
    expect(c.selected, 'root');
    c.focus('child', 1);
    c.collapseAll();
    expect(c.active, 'root');
    expect(c.column, 0);
  });
  test(
    'replacing trace data keeps focus and controlled selections by span ID',
    () {
      final c = WaterfallController(
        [root, other],
        expanded: ['root'],
        controlledSelection: true,
      );
      c.focus('child', 3);
      c.setValue('child');
      expect(c.selected, isNull);
      c.syncValue('child');
      final window = WaterfallWindow(c);
      c.replaceItems([other, root]);
      window.sync(c);
      expect(window.layout.keys, ['other', 'root', 'child']);
      expect(c.active, 'child');
      expect(c.column, 3);
      expect(c.selected, 'child');
      expect(() => c.replaceItems([root, root]), throwsArgumentError);
      expect(c.selected, 'child');
      c.replaceItems([other]);
      expect(c.selected, isNull);
      expect(c.active, 'other');
      expect(c.column, 0);
    },
  );
  test('vetoed reveal keeps the focused row', () {
    final c = WaterfallController([root, other], onExpand: (e) => e.cancel());
    c.focus('other');
    c.reveal('child');
    expect(c.active, 'other');
    expect(c.expanded, isEmpty);
  });

  test('spans at both ends of the number range still lay out', () {
    final c = WaterfallController([
      WaterfallSpan('a', 'A', -1e308, 1),
      WaterfallSpan('b', 'B', 1e308, 1),
    ]);
    for (final tick in c.ticks()) {
      expect(tick.position, inInclusiveRange(0, 100));
    }
    for (final row in c.allRows) {
      expect(c.placement(row.span).start, inInclusiveRange(0, 100));
      expect(c.barLabel(row.span), isNotEmpty);
    }
    expect(() => c.setRange((start: -1e308, end: 1e308)), throwsArgumentError);
  });

  test('a very deep trace indexes and expands', () {
    const depth = 50000;
    var span = WaterfallSpan('$depth', 'Span', 0, 1);
    for (var i = depth - 1; i > 0; i--) {
      span = WaterfallSpan('$i', 'Span', 0, 1, children: [span]);
    }
    final c = WaterfallController([span]);
    expect(c.rows, hasLength(1));
    c.expandAll();
    expect(c.rows, hasLength(depth));
    expect(c.rowOf('$depth')!.level, depth);
    expect(c.rows.last.parent, '${depth - 1}');
  });
}
