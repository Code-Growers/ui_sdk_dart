import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream store.test.ts cases with a Dart counterpart.
/// Dart primitive state is an immutable value held by [PrimitiveContext].
void main() {
  test('setting a value the state already has reaches no listener', () {
    final instance =
        PrimitiveDefinition<
              void,
              ({bool open, String? highlighted}),
              void,
              void
            >(
              name: 'store',
              initial: (_) => (open: false, highlighted: null),
              api: (_) {},
              parts: (_, _) {},
            )
            .create(null);
    var runs = 0;
    instance.context.addListener(() => runs++);
    expect(instance.context.setState((open: true, highlighted: null)), isTrue);
    expect(instance.context.setState((open: true, highlighted: null)), isFalse);
    expect(runs, 1);
    instance.dispose();
  });
}
