import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream destroy.test.ts cases with a Dart counterpart.
void main() {
  test('a destroyed instance never takes its controller back', () {
    final registry = ObservationRegistry();
    final thing = PrimitiveDefinition<void, bool, void, void>(
      name: 'thing',
      observedKey: 'value',
      initial: (_) => false,
      api: (_) {},
      parts: (_, _) {},
    );
    final instance = thing.create(null, observer: registry, label: 'Thing');
    expect(registry.snapshot(), hasLength(1));
    instance.dispose();
    // What left the page stays listed as off the page (agent 517).
    List<AgentComponent> onPage() => [
      for (final component in registry.snapshot())
        if (!component.offPage) component,
    ];
    expect(onPage(), isEmpty);
    instance.setObserver(registry, label: 'Again');
    instance.setObserver(ObservationRegistry(), label: 'Other');
    expect(onPage(), isEmpty);
    expect(() => instance.updateOptions(null), throwsStateError);
  });

  test(
    "destroy() runs each onDestroy cleanup once, however often it's called",
    () {
      final runs = <String>[];
      final thing = PrimitiveDefinition<void, bool, void, void>(
        name: 'thing',
        initial: (_) => false,
        api: (context) {
          context.onDispose(() => runs.add('first'));
          context.onDispose(() => runs.add('second'));
        },
        parts: (_, _) {},
      );
      final instance = thing.create(null);
      instance.dispose();
      instance.dispose();
      expect(runs, ['second', 'first']);
      expect(instance.context.mounted, isFalse);
    },
  );
}
