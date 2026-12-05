import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of the pinned upstream follow-after-destroy.test.ts case.
void main() {
  test(
    'a destroyed instance keeps what its framework last delivered, without asking again',
    () {
      final popover = PrimitiveDefinition<bool, bool, void, void>(
        name: 'popover',
        initial: (open) => open,
        sync: (open, _) => open,
        api: (_) {},
        parts: (_, _) {},
      );
      final instance = popover.create(false);
      instance.updateOptions(true);
      expect(instance.context.state, isTrue);
      instance.dispose();
      expect(instance.context.options, isTrue);
      expect(instance.context.state, isTrue);
    },
  );
}
