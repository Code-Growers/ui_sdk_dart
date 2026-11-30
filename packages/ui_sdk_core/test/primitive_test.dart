import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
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
