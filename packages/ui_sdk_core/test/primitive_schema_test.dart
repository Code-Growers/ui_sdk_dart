import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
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
