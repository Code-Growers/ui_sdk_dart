import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream primitive-props.test.ts cases with a Dart
/// counterpart. A Dart part is a [MountedPrimitivePart] owned by one element.
void main() {
  late List<String> events;
  PrimitiveDefinition<void, int, void, void> list() =>
      PrimitiveDefinition<void, int, void, void>(
        name: 'list',
        schema: const PrimitiveSchema({}, {
          'item': {'label': SchemaField('string')},
        }),
        initial: (_) => 0,
        api: (_) {},
        parts: (_, _) {},
        bindings: (_) => {
          'item': (props) {
            final id = props['id'];
            events.add('bind $id');
            return (
              update: (props) => events.add('update ${props['id']}'),
              dispose: () => events.add('dispose $id'),
            );
          },
        },
      );
  setUp(() => events = []);

  test(
    'binding and unbinding 100 parts with new keys keeps nothing of them',
    () {
      final instance = list().create(null);
      var disposals = 0;
      instance.context.onDispose(() => disposals++);
      for (var i = 0; i < 100; i++) {
        instance.mountPart('item')
          ..update(const {}, {'id': 'item-$i'}, const {})
          ..dispose();
      }
      expect(events.where((e) => e.startsWith('bind')), hasLength(100));
      expect(events.where((e) => e.startsWith('dispose')), hasLength(100));
      events.clear();
      // Disposing the instance releases no forgotten part a second time.
      instance.dispose();
      expect(events, isEmpty);
      expect(disposals, 1);
    },
  );

  test(
    'a part whose key changes needs a new subscription, so the old key is let go',
    () {
      final instance = list().create(null);
      instance.mountPart('item')
        ..update(const {}, {'id': 'a'}, const {})
        ..update(const {}, {'id': 'a', 'label': 'A'}, const {})
        ..update(const {}, {'id': 'b'}, const {});
      expect(events, ['bind a', 'update a', 'dispose a', 'bind b']);
      instance.dispose();
      expect(events.last, 'dispose b');
    },
  );
}
