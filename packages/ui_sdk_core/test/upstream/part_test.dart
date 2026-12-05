import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream part.test.ts cases that have a Dart
/// counterpart. Dart parts are owned by one rendered element through
/// [MountedPrimitivePart] instead of a keyed registry.
void main() {
  test(
    "renders of one key share a part, which reads the newest render's props",
    () {
      final bound = <Map<String, Object?>>[],
          updated = <Map<String, Object?>>[];
      final list = PrimitiveDefinition<void, int, void, void>(
        name: 'list',
        schema: const PrimitiveSchema({}, {
          'item': {'label': SchemaField('string')},
        }),
        initial: (_) => 0,
        api: (_) {},
        parts: (_, _) {},
        bindings: (_) => {
          'item': (props) {
            bound.add(props);
            return (update: updated.add, dispose: () {});
          },
        },
      );
      final instance = list.create(null);
      final part = instance.mountPart('item');
      part.update(const {}, {'id': 'a', 'label': 'First'}, const {});
      final last = part.update(const {}, {
        'id': 'a',
        'label': 'Last',
      }, const {});
      expect(last.own['label'], 'Last');
      expect(bound.map((props) => props['label']), ['First']);
      expect(updated.map((props) => props['label']), ['Last']);
      instance.dispose();
    },
  );

  test(
    "reads with the props they're given, like the ones a framework committed",
    () {
      final list = PrimitiveDefinition<void, int, void, void>(
        name: 'list',
        schema: const PrimitiveSchema({}, {
          'item': {'label': SchemaField('string')},
        }),
        initial: (_) => 0,
        api: (_) {},
        parts: (_, _) {},
      );
      final instance = list.create(null);
      instance.mountPart('item').update(const {}, {
        'id': 'a',
        'label': 'Newest',
      }, const {});
      expect(
        instance.resolvePart('item', const {}, {
          'id': 'a',
          'label': 'Committed',
        }, const {}).own['label'],
        'Committed',
      );
      instance.dispose();
    },
  );
}
