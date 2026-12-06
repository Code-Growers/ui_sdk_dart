@TestOn('browser')
library;

// Ports of upstream agent-tree-item-names.test.ts and
// agent-waterfall-spans.test.ts: an agent names a tree's or a waterfall's
// items by key or label, and a name no item has changes nothing. The cases
// about a held name no item has don't apply: a TreeController holds only
// keys its items have.
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show Component;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  Future<ObservationRegistry> mount(
    ClientTester tester,
    Component Function() build,
  ) async {
    final registry = ObservationRegistry();
    tester.pumpComponent(
      SdkObservationScope(registry: registry, child: div([build()])),
    );
    await pumpEventQueue();
    return registry;
  }

  Future<(ObservationRegistry, TreeController)> mountTree(
    ClientTester tester,
  ) async {
    final c = TreeController([
      TreeItem('src', 'Source', children: [TreeItem('page', 'Page')]),
      TreeItem('readme', 'Readme'),
    ], checkable: true);
    final registry = await mount(
      tester,
      () => SdkTree(id: 'files', label: 'Files', controller: c),
    );
    return (registry, c);
  }

  Future<(ObservationRegistry, WaterfallController)> mountWaterfall(
    ClientTester tester,
  ) async {
    final c = WaterfallController([
      WaterfallSpan(
        'src',
        'Source',
        0,
        900,
        children: [WaterfallSpan('page', 'Page', 0, 240)],
      ),
    ]);
    final registry = await mount(
      tester,
      () => SdkWaterfall(id: 'files', label: 'Files', controller: c),
    );
    return (registry, c);
  }

  Future<AgentResult> run(
    ObservationRegistry registry,
    String action,
    Object? value,
  ) => registry.act([
    AgentStep('Files', action, [value]),
  ]);

  group('agent-tree-item-names', () {
    for (final (kind, action) in [
      ('tree', 'setExpanded'),
      ('tree', 'setChecked'),
      ('waterfall', 'setExpanded'),
    ]) {
      for (final value in [
        'Source',
        ['Source'],
      ]) {
        testClient("$kind $action takes an item's label ($value)", (
          tester,
        ) async {
          if (kind == 'tree') {
            final (registry, c) = await mountTree(tester);
            final outcome = await run(registry, action, value);
            expect(outcome.ok, isTrue, reason: outcome.message);
            if (action == 'setChecked') {
              expect(c.checkState('src'), CheckState.checked);
            } else {
              expect(c.expanded, ['src']);
            }
          } else {
            final (registry, c) = await mountWaterfall(tester);
            final outcome = await run(registry, action, value);
            expect(outcome.ok, isTrue, reason: outcome.message);
            expect(c.expanded, ['src']);
          }
        });
      }

      testClient('$kind $action refuses a name no item has', (tester) async {
        final ObservationRegistry registry;
        final List<String> Function() read;
        if (kind == 'tree') {
          final (r, c) = await mountTree(tester);
          registry = r;
          read = () => action == 'setChecked' ? c.checked : c.expanded;
        } else {
          final (r, c) = await mountWaterfall(tester);
          registry = r;
          read = () => c.expanded;
        }
        final outcome = await run(registry, action, ['nope']);
        expect(outcome.ok, isFalse);
        expect(outcome.message, contains('No item "nope" in Files'));
        expect(read(), isEmpty);
      });
    }

    for (final (kind, leaf) in [('tree', 'readme'), ('waterfall', 'page')]) {
      testClient(
        '$kind setExpanded refuses an item with no children, as expand does',
        (tester) async {
          final ObservationRegistry registry;
          final List<String> Function() expanded;
          if (kind == 'tree') {
            final (r, c) = await mountTree(tester);
            registry = r;
            expanded = () => c.expanded;
          } else {
            final (r, c) = await mountWaterfall(tester);
            registry = r;
            expanded = () => c.expanded;
          }
          expect((await run(registry, 'expand', leaf)).ok, isFalse);
          final outcome = await run(registry, 'setExpanded', ['src', leaf]);
          expect(outcome.ok, isFalse);
          expect(
            outcome.message,
            endsWith('takes items with children, and "$leaf" has none.'),
          );
          expect(expanded(), isEmpty);
        },
      );
    }
  });

  group('agent-waterfall-spans', () {
    Future<(ObservationRegistry, WaterfallController)> mountTrace(
      ClientTester tester,
    ) async {
      final c = WaterfallController([
        WaterfallSpan(
          'build',
          'Build',
          0,
          900,
          children: [WaterfallSpan('test', 'Test', 0, 300)],
        ),
      ], selected: 'build');
      final registry = await mount(
        tester,
        () => SdkWaterfall(id: 'trace', label: 'Trace', controller: c),
      );
      return (registry, c);
    }

    for (final (action, value) in [
      ('setValue', 'nope'),
      ('setValue', ['build']),
      ('setValue', <String, Object?>{}),
      ('expand', 'nope'),
    ]) {
      testClient('$action with $value fails and changes nothing', (
        tester,
      ) async {
        final (registry, c) = await mountTrace(tester);
        final outcome = await registry.act([
          AgentStep('Trace', action, [value]),
        ]);
        expect(outcome.ok, isFalse);
        expect(c.selected, 'build');
        expect(c.expanded, isEmpty);
      });
    }

    testClient("setValue with a span's label selects it", (tester) async {
      final (registry, c) = await mountTrace(tester);
      final outcome = await registry.act([
        AgentStep('Trace', 'setValue', ['Test']),
      ]);
      expect(outcome.ok, isTrue, reason: outcome.message);
      expect(c.selected, 'test');
    });
  });
}
