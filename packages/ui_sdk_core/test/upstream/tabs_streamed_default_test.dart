import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream tabs-streamed-default.test.ts cases. The
/// first case reads a tab the server streamed into the page before it
/// hydrated, which has no Dart counterpart; see the parity report.
void main() {
  test(
    "without the default's tab in the page, the first tab stands in",
    () async {
      final instance = tabsPrimitive.create(
        const SdkTabsOptions.declarative(
          id: 'settings',
          defaultValue: 'billing',
        ),
      );
      addTearDown(instance.dispose);
      instance.api.bindItemOrder(() => ['general']);
      instance.mountPart('tab').update(const {}, {
        'value': 'general',
      }, const {});
      await Future<void>.delayed(Duration.zero);
      expect(instance.api.value, 'general');
    },
  );
}
