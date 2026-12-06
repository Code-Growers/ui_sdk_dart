import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream radio.test.ts cases.
void main() {
  group('radio group', () {
    test("a controller can't check a disabled radio", () {
      // Upstream reads the rendered props before any element binds. Dart
      // renderers register each radio part while they build.
      final instance = radioGroupPrimitive.create(
        const SdkRadioGroupOptions.declarative(),
      );
      addTearDown(instance.dispose);
      instance.mountPart('root').update(const {}, {
        'value': 'a',
        'disabled': true,
      }, const {});
      instance.mountPart('root').update(const {}, {'value': 'b'}, const {});
      expect(instance.api.setValue('a'), isFalse);
      expect(instance.api.value, isNull);
      expect(instance.api.setValue('b'), isTrue);
      expect(instance.api.value, 'b');
    });
  });
}
