@TestOn('vm')
library;

import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testServer(
    'toggle icons render their accessible and directional attributes before hydration',
    (tester) async {
      tester.pumpComponent(
        const SdkToggle(
          child: Component.fragment([
            SdkToggleIcon(mirror: true, child: Component.text('Arrow')),
            SdkToggleIcon(child: Component.text('Check')),
            Component.text('Back'),
          ]),
        ),
      );
      final page = await tester.request('/');
      expect(page.statusCode, 200);
      final icons = page.document!.querySelectorAll(
        'button > [data-slot=toggle-icon]',
      );
      expect(icons, hasLength(2));
      expect(icons.map((icon) => icon.attributes['aria-hidden']), [
        'true',
        'true',
      ]);
      expect(icons.map((icon) => icon.attributes.containsKey('data-mirror')), [
        true,
        false,
      ]);
    },
  );
}
