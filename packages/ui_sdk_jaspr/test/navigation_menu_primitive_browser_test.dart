@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored navigation menu opens its panel from its trigger', (
    tester,
  ) async {
    late NavigationMenuApi api;
    tester.pumpComponent(
      SdkPrimitive(
        definition: navigationMenuPrimitive,
        options: const SdkNavigationMenuOptions.declarative(
          id: 'nav',
          items: [
            NavigationItem(
              'learn',
              'Learn',
              links: [NavigationLink('docs', 'Docs', '#docs')],
            ),
          ],
        ),
        builder: (instance) {
          api = instance.api;
          return const SdkNavigationMenuPart();
        },
      ),
    );
    await pumpEventQueue();
    final trigger = web.document.querySelector(
      '[data-slot=navigation-menu-trigger]',
    ) as web.HTMLElement;
    trigger.click();
    await pumpEventQueue();
    expect(api.controller.value, 'learn');
    expect(trigger.getAttribute('aria-expanded'), 'true');
    expect(web.document.body!.textContent, contains('Docs'));
  });
}
