import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream toolbar-disabled.test.ts cases.
void main() {
  test(
    'a button that becomes disabled and unfocusable hands the tab stop to the next one',
    () async {
      final bar = toolbarPrimitive.create(
        const SdkToolbarOptions.declarative(),
      );
      addTearDown(bar.dispose);
      final a = bar.mountPart('button')
        ..update(const {}, {'id': 'a'}, const {});
      bar.mountPart('button').update(const {}, {'id': 'b'}, const {});
      await Future<void>.delayed(Duration.zero);
      expect(bar.parts.button.resolve('a').tabStop, isTrue);
      a.update(const {}, {
        'id': 'a',
        'disabled': true,
        'focusableWhenDisabled': false,
      }, const {});
      await Future<void>.delayed(Duration.zero);
      expect(bar.parts.button.resolve('b').tabStop, isTrue);
      expect(bar.parts.button.resolve('a').tabStop, isFalse);
    },
  );
}
