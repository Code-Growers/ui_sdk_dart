import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  final spans = [
    WaterfallSpan(
      'req',
      'Request',
      0,
      100,
      children: [
        WaterfallSpan('db', 'Query', 10, 40),
        WaterfallSpan('render', 'Render', 60, 40),
      ],
    ),
    WaterfallSpan('log', 'Log', 100, 100),
  ];

  test('a waterfall places bars, roves focus, expands and selects', () {
    final focused = <String>[];
    final selections = <List<String>>[];
    final instance = waterfallPrimitive.create(
      SdkWaterfallOptions.declarative(
        id: 'trace',
        items: spans,
        columns: 1,
        onValueChange: (change) => selections.add(change.value),
      ),
    );
    addTearDown(instance.dispose);
    instance.api.bindFocusHandler((_, _, id) => focused.add(id));
    final parts = instance.parts;
    expect(
      [for (final r in parts.root.resolve(null).rows) r.span.value],
      ['req', 'log'],
    );
    final log = parts.bar.resolve('log');
    expect((log.start, log.size), (50, 50));
    expect(parts.row.resolve('req').expanded, isFalse);
    expect(parts.row.resolve('req').tabbable, isTrue);
    expect(parts.tick.resolve(100).position, 50);

    expect(parts.root.resolve(null).key('ArrowRight'), isTrue);
    expect(parts.row.resolve('req').expanded, isTrue);
    expect(parts.root.resolve(null).rows, hasLength(4));
    expect(parts.root.resolve(null).key('ArrowDown'), isTrue);
    expect(focused.last, 'trace-db-0');
    expect(parts.row.resolve('db').tabbable, isTrue);
    expect(parts.row.resolve('db').level, 2);

    parts.cell.resolve(('db', 0)).focused();
    expect(parts.cell.resolve(('db', 0)).tabbable, isTrue);
    expect(parts.root.resolve(null).key('Home'), isTrue);
    expect(focused.last, 'trace-db-1');

    parts.row.resolve('render').press();
    expect(selections.last, ['render']);
    expect(instance.context.state, 'render');
    parts.indicator.resolve('req').press();
    expect(parts.row.resolve('req').expanded, isFalse);
  });

  test('agents select spans by label and reveal nested ones', () {
    final instance = waterfallPrimitive.create(
      SdkWaterfallOptions.declarative(id: 't', items: spans),
    );
    addTearDown(instance.dispose);
    final actions = waterfallPrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(actions['setValue']!(['Query']), isTrue);
    expect(instance.context.state, 'db');
    expect(actions['reveal']!(['render']), isTrue);
    expect(instance.parts.row.resolve('req').expanded, isTrue);
    expect(actions['setValue']!(['missing']), isFalse);
  });
}
