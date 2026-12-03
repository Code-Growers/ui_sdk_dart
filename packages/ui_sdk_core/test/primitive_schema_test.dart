import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

class _Item {
  const _Item(this.id);
  final int id;
}

void main() {
  test('keyed slot values keep their original type and export a stable id', () {
    const schema = PrimitiveSchema({}, {
      'item': {'value': SchemaField('key')},
      'detail': {
        'value': SchemaField('string', from: 'item'),
        'source': SchemaField('string', from: 'item.value'),
      },
    });
    PrimitiveDefinition<String, int, String, int> definition([
      String Function(String, Object?)? keyOf,
    ]) => PrimitiveDefinition(
      name: 'cards',
      schema: schema,
      initial: (_) => 0,
      api: (ctx) => ctx.options,
      parts: (_, _) => 0,
      keyOf: keyOf,
    );
    final instance = definition().create('owner');
    for (final (raw, expected) in <(Object?, String)>[
      ('raw', 'raw'),
      (null, ''),
      (4.0, '4'),
      (false, 'false'),
      ({'value': 'preferred', 'id': 42}, 'preferred'),
      ({'value': null, 'id': 42}, '42'),
      (const _Item(9), '9'),
    ]) {
      final item = instance.resolvePart('item', {}, {'value': raw}, {});
      expect(item.own['value'], same(raw));
      expect(item.own['id'], expected);
      expect(
        instance.resolvePart('detail', {}, {}, {'item': item.inherited}).own,
        {'value': expected, 'source': expected},
      );
    }
    final custom = definition(
      (owner, value) => '$owner-$value',
    ).create('typed');
    expect(
      custom.resolvePart('item', {'value': 'a'}, {}, {}).own['id'],
      'typed-a',
    );
    expect(
      custom.resolvePart('item', {}, {
        'value': 'a',
        'id': 'explicit',
      }, {}).inherited['value'],
      'explicit',
    );
    custom.dispose();
    instance.dispose();
  });

  test(
    'pinned primitive definitions carry public schemas and bind inherited slot properties',
    () {
      expect(togglePrimitive.schema, same(primitiveSchemas['toggle']));
      expect(primitiveSchemas.length, greaterThan(50));
      final select = primitiveSchemas['select']!;
      expect(
        select.readAttributes({
          'required': 'false',
          'read-only': 'false',
          'filter': 'bad',
          'unknown': 'x',
        }),
        {'required': true, 'readOnly': false, 'filter': 'contains'},
      );
      expect(
        select.readAttributes({
          'side-offset': '5.5',
          'keep-mounted': 'false',
        }, slot: 'content'),
        {'sideOffset': 5.5, 'keepMounted': false},
      );
      expect(
        select.readAttributes(
          {},
          slot: 'group-label',
          ancestors: {
            'group': {'id': 'letters'},
          },
        ),
        containsPair('group', 'letters'),
      );
      expect(
        select.readAttributes(
          {'group': 'override'},
          slot: 'group-label',
          ancestors: {
            'group': {'id': 'letters'},
          },
        ),
        containsPair('group', 'override'),
      );
    },
  );

  test('custom parsers distinguish an absent value from an explicit null', () {
    expect(primitiveSchemas['numberInput']!.readAttributes({'value': '?'}), {
      'value': null,
    });
    expect(primitiveSchemas['numberInput']!.readAttributes({}), isEmpty);
    expect(primitiveSchemas['slider']!.readAttributes({'value': '1 / 5'}), {
      'value': [1, 5],
    });
    expect(
      primitiveSchemas['slider']!.readAttributes({'value': 'wrong'}),
      isEmpty,
    );
    expect(
      primitiveSchemas['drawer']!.readAttributes({
        'snap-points': '0.5, 12rem,content',
      }),
      {
        'snapPoints': [.5, '12rem', 'content'],
      },
    );
    expect(primitiveSchemas['menu']!.readAttributes({'modal': 'trap-focus'}), {
      'modal': true,
    });
    expect(
      primitiveSchemas['popover']!.readAttributes({'modal': 'trap-focus'}),
      {'modal': 'trap-focus'},
    );
    expect(
      primitiveSchemas['toastRegion']!.readAttributes({'shortcut': 'none'}),
      {'shortcut': null},
    );
  });
}
