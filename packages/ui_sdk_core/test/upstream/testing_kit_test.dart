import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Kernel counterparts of pinned upstream testing-kit.test.ts lifecycle
/// cases. Dart has no markup testing kit; these check the instance lifecycle
/// the kit relies on.
void main() {
  test(
    'a mount that throws leaves no markup and gives announcements back to the page',
    () {
      var cleaned = 0;
      final failing = PrimitiveDefinition<void, int, void, void>(
        name: 'failing',
        initial: (_) => 0,
        api: (ctx) {
          ctx.onDispose(() => cleaned++);
          throw StateError('broken api');
        },
        parts: (_, _) {},
      );
      expect(() => failing.create(null), throwsStateError);
      expect(cleaned, 1);
    },
  );

  test('unmount runs every step when a cleanup throws, once', () {
    var destroyed = 0;
    final leaky = PrimitiveDefinition<void, int, void, void>(
      name: 'leaky',
      initial: (_) => 0,
      api: (ctx) {
        ctx.onDispose(() => destroyed++);
        ctx.onDispose(() => throw StateError('broken cleanup'));
      },
      parts: (_, _) {},
    );
    final instance = leaky.create(null);
    expect(instance.dispose, throwsStateError);
    expect(destroyed, 1);
    instance.dispose();
    expect(destroyed, 1);
    expect(instance.context.mounted, isFalse);
  });
}
