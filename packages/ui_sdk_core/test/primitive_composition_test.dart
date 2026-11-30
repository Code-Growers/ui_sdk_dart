import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a composed controller updates a slot and unsubscribes on disposal', () {
    final source = InputController();
    final lengths = <int>[], updates = <int>[];
    final primitive =
        PrimitiveDefinition<int, String, void, PrimitiveSlot<void, int>>(
          name: 'text-length',
          initial: (_) => '',
          api: (ctx) {
            ctx.listenTo(source, () => ctx.setState(source.value));
            ctx.watch((s) => s.length, lengths.add);
            ctx.onOptions(updates.add);
          },
          parts: (ctx, _) =>
              PrimitiveSlot((_) => ctx.state.length + ctx.options),
        );
    final instance = primitive.create(2);
    source.setValue('hi');
    source.setValue('ok');
    expect(instance.parts.resolve(null), 4);
    expect(lengths, [2]);
    instance.updateOptions(3);
    expect(instance.parts.resolve(null), 5);
    expect(updates, [3]);
    instance.dispose();
    source.setValue('new');
    expect(lengths, [2]);
    expect(instance.context.state, 'ok');
  });
}
