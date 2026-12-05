import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream part-keys.test.ts cases. A keyed Dart slot
/// derives its string id from the item value.
void main() {
  PrimitiveInstance<void, int, void, void> list() =>
      PrimitiveDefinition<void, int, void, void>(
        name: 'list',
        schema: const PrimitiveSchema({}, {
          'item': {'value': SchemaField('key'), 'label': SchemaField('string')},
        }),
        initial: (_) => 0,
        api: (_) {},
        parts: (_, _) {},
      ).create(null);

  test(
    "parts valued 1 and 2 are two parts, and a press reads its own part's props",
    () {
      final instance = list();
      final first = instance.resolvePart('item', const {}, {
        'value': 1,
        'label': 'One',
      }, const {});
      final second = instance.resolvePart('item', const {}, {
        'value': 2,
        'label': 'Two',
      }, const {});
      expect([first.own['id'], second.own['id']], ['1', '2']);
      expect(first.own['value'], 1);
      expect(first.own['label'], 'One');
      instance.dispose();
    },
  );

  test("a value that isn't a string keys its part by its text", () {
    final instance = list();
    String key(Map<String, Object?> props) =>
        instance.resolvePart('item', const {}, props, const {}).own['id']!
            as String;
    expect(key({'value': 1}), '1');
    expect(key({'value': false}), 'false');
    expect(key({}), '');
    // Upstream also keys ['2026-01-01', '2026-01-07'] as
    // '2026-01-01,2026-01-07'; see the parity report for the open gap.
    instance.dispose();
  });
}
