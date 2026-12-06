import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'a custom list setter shares its attribute parser and refuses invalid scalar values before invoking the API',
    () async {
      final registry = ObservationRegistry();
      final calls = <List<Object?>>[];
      List<Object?>? widths(String text) => text.isEmpty
          ? null
          : text.split(',').map((part) => double.parse(part.trim())).toList();
      for (final (label, field) in [
        ('Columns', SchemaField.parsedList(widths)),
        ('Tags', const SchemaField('list')),
      ]) {
        final key = label == 'Columns' ? 'widths' : 'value';
        final action = label == 'Columns' ? 'setWidths' : 'setValue';
        final schema = PrimitiveSchema({key: field}, const {});
        final definition =
            PrimitiveDefinition<void, List<Object?>, AgentMethod, void>(
              name: 'custom',
              schema: schema,
              observedKey: key,
              initial: (_) => const [],
              api: (ctx) => (args) {
                if (args.length != 1 || args.single is! List<Object?>) {
                  return false;
                }
                final value = args.single as List<Object?>;
                calls.add(value);
                return ctx.setState(value);
              },
              agentActions: (_, api) => {action: api},
              parts: (_, _) {},
            );
        final instance = definition.create(
          null,
          observer: registry,
          label: label,
        );
        addTearDown(instance.dispose);
        Future<AgentStatus> set(Object? value) async => (await registry.act([
          AgentStep(label, action, [value]),
        ])).status;
        final expected = label == 'Columns' ? [60.0, 40.0] : ['60,40'];
        expect(await set('60,40'), AgentStatus.completed);
        expect(instance.context.state, expected);
        final count = calls.length;
        for (final invalid in [
          false,
          3,
          null,
          {'id': 'x'},
          if (label == 'Columns') ...['', 'a,b'],
        ]) {
          expect(await set(invalid), AgentStatus.refused);
        }
        expect(calls.length, count);
        expect(instance.context.state, expected);
        if (label == 'Columns') {
          expect(schema.readAttributes({key: '60,40'})[key], expected);
        }
        expect(await set([20, 80]), AgentStatus.completed);
        expect(instance.context.state, [20, 80]);
      }
    },
  );

  test(
    'instance isolation, slot resolution, owner synchronization and veto',
    () {
      final a = togglePrimitive.create(const ToggleOptions()),
          b = togglePrimitive.create(const ToggleOptions(pressed: false));
      var renders = 0;
      a.context.addListener(() => renders++);
      expect(a.parts.root.resolve(null).press(), true);
      expect(a.context.state, true);
      expect(renders, 1);
      expect(b.context.state, false);
      b.api.press();
      expect(b.context.state, false);
      b.updateOptions(const ToggleOptions(pressed: true));
      expect(b.parts.root.resolve(null).pressed, true);
      a.updateOptions(ToggleOptions(onChange: (change) => change.cancel()));
      expect(a.api.press(), false);
      a.updateOptions(const ToggleOptions(disabled: true));
      expect(a.parts.root.resolve(null).disabled, true);
      a.dispose();
      expect(a.api.press(), false);
      b.dispose();
    },
  );
  test(
    'typed custom slots share one API and dispose resources in reverse order',
    () {
      final cleanups = <int>[];
      final primitive =
          PrimitiveDefinition<
            int,
            int,
            void Function(int),
            PrimitiveSlot<int, bool>
          >(
            name: 'threshold',
            initial: (v) => v,
            api: (ctx) {
              ctx.onDispose(() => cleanups.add(1));
              ctx.onDispose(() => cleanups.add(2));
              return (next) => ctx.setState(next);
            },
            parts: (ctx, api) => PrimitiveSlot((min) => ctx.state >= min),
          );
      final i = primitive.create(5);
      expect(i.parts.resolve(6), false);
      i.api(9);
      expect(i.parts.resolve(6), true);
      i.dispose();
      i.dispose();
      expect(cleanups, [2, 1]);
      i.api(0);
      expect(i.context.state, 9);
    },
  );
}
