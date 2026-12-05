import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream store-order.test.ts cases with a Dart
/// counterpart.
void main() {
  test('an api listener writes before the narrowed parts hear a change', () {
    final heard = <String>[];
    final panels =
        PrimitiveDefinition<
          void,
          ({String value, List<String> exiting}),
          void Function(String),
          void
        >(
          name: 'panels',
          initial: (_) => (value: 'a', exiting: const []),
          api: (ctx) {
            var previous = ctx.state.value;
            ctx.listenTo(ctx, () {
              final value = ctx.state.value;
              if (value == previous) return;
              final from = previous;
              previous = value;
              heard.add('api');
              ctx.setState((value: value, exiting: [from]));
            });
            return (value) =>
                ctx.setState((value: value, exiting: ctx.state.exiting));
          },
          parts: (_, _) {},
        );
    final instance = panels.create(null);
    for (final value in ['a', 'b']) {
      instance.context.addListener(() {
        final state = instance.context.state;
        heard.add('panel-$value sees ${state.value}, exiting ${state.exiting}');
      });
    }
    instance.api('b');
    expect(heard.first, 'api');
    // Every panel hears the switch only after the api wrote its exit.
    expect(heard.skip(1), isNotEmpty);
    expect(heard.skip(1), everyElement(endsWith('sees b, exiting [a]')));
    expect(heard.where((line) => line == 'api'), hasLength(1));
    instance.dispose();
  });
}
