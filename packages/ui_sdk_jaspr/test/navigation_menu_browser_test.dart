@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'a portalled navigation viewport preserves logical Tab order and outside dismissal',
    (tester) async {
      final c = NavigationMenuController(const [
        NavigationItem(
          'a',
          'First',
          links: [
            NavigationLink('one', 'One', '#one'),
            NavigationLink('two', 'Two', '#two'),
          ],
        ),
        NavigationItem('b', 'Next', href: '#next'),
      ], openOnHover: false);
      tester.pumpComponent(
        div([
          div(id: 'navigation-target', []),
          SdkNavigationMenu(
            id: 'ported-nav',
            label: 'Site',
            controller: c,
            container: '#navigation-target',
            sharedViewport: true,
            gap: 8,
          ),
          button(id: 'after-navigation', [.text('Outside')]),
        ]),
      );
      await pumpEventQueue();
      web.HTMLElement element(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final trigger = element('ported-nav-a');
      trigger.focus();
      trigger.click();
      await pumpEventQueue();
      final target = element('navigation-target');
      final viewport = element('ported-nav-viewport');
      final first = element('ported-nav-one');
      final last = element('ported-nav-two');
      final next = element('ported-nav-b');
      expect(target.contains(viewport), true);
      expect(
        viewport.getBoundingClientRect().top,
        closeTo(trigger.getBoundingClientRect().bottom + 8, 1),
      );
      expect(viewport.style.getPropertyValue('--viewport-height'), isNotEmpty);
      bool tab(web.HTMLElement element, {bool reverse = false}) =>
          element.dispatchEvent(
            web.KeyboardEvent(
              'keydown',
              web.KeyboardEventInit(
                key: 'Tab',
                composed: true,
                shiftKey: reverse,
                bubbles: true,
                cancelable: true,
              ),
            ),
          );
      expect(tab(trigger), false);
      expect(web.document.activeElement, first);
      expect(c.value, 'a');
      expect(tab(first, reverse: true), false);
      expect(web.document.activeElement, trigger);
      last.focus();
      expect(tab(last), false);
      expect(web.document.activeElement, next);
      expect(tab(next, reverse: true), false);
      expect(web.document.activeElement, last);
      final host = web.HTMLDivElement();
      element('ported-nav-a-panel').appendChild(host);
      final shadow = host.attachShadow(web.ShadowRootInit(mode: 'open'));
      final action = web.HTMLButtonElement()..textContent = 'Panel action';
      shadow.appendChild(action);
      next.focus();
      expect(tab(next, reverse: true), false);
      expect(shadow.activeElement, action);
      expect(tab(action), false);
      expect(web.document.activeElement, next);
      first.dispatchEvent(
        web.PointerEvent('pointerdown', web.PointerEventInit(bubbles: true)),
      );
      expect(c.value, 'a');
      element('after-navigation').dispatchEvent(
        web.PointerEvent('pointerdown', web.PointerEventInit(bubbles: true)),
      );
      expect(c.value, isNull);
    },
  );

  testClient(
    'navigation completion skips item switches and link icons stay decorative',
    (tester) async {
      final c = NavigationMenuController(const [
        NavigationItem(
          'a',
          'Section A',
          links: [NavigationLink('home', 'Home', '#home')],
        ),
        NavigationItem('b', 'Section B'),
      ]);
      final completed = <bool>[];
      tester.pumpComponent(
        div(
          attributes: {'dir': 'rtl'},
          [
            SdkNavigationMenu(
              id: 'nav-test',
              label: 'Site',
              controller: c,
              onOpenChangeComplete: completed.add,
              keepPanelMounted: (id) => id == 'a',
              linkIcon: (id) => id == 'home' ? span([.text('Arrow')]) : null,
              mirrorLinkIcon: (id) => true,
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final icon = web.document.querySelector(
        '[data-slot=navigation-menu-link-icon]',
      )!;
      expect(icon.getAttribute('aria-hidden'), 'true');
      expect(
        web.window.getComputedStyle(icon).getPropertyValue('scale'),
        '-1 1',
      );
      c.setValue('a');
      await pumpEventQueue();
      expect(completed, [true]);
      c.setValue('b');
      await pumpEventQueue();
      expect(completed, [true]);
      c.setValue(null);
      await pumpEventQueue();
      expect(completed, [true, false]);
    },
  );

  testClient(
    'find reveals content in a measured shared viewport and a nested link dismisses both levels',
    (tester) async {
      final nested = NavigationMenuController(const [
        NavigationItem(
          'reports',
          'Reports',
          links: [NavigationLink('summary', 'Summary', '#summary')],
        ),
      ]);
      final c = NavigationMenuController([
        NavigationItem('products', 'Products', submenu: nested),
        const NavigationItem('support', 'Support'),
      ]);
      tester.pumpComponent(
        SdkNavigationMenu(
          id: 'site',
          controller: c,
          label: 'Site',
          sharedViewport: true,
          hiddenUntilFound: true,
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      el('site-products-panel').dispatchEvent(web.Event('beforematch'));
      await pumpEventQueue();
      expect(c.value, 'products');
      expect(
        el('site-viewport').style.getPropertyValue('--viewport-width'),
        isNotEmpty,
      );
      expect(
        el('site-indicator').style.getPropertyValue('--active-item-width'),
        isNotEmpty,
      );
      el('site-products-nested-reports').click();
      await pumpEventQueue();
      expect(nested.value, 'reports');
      el('site-products-nested-summary').click();
      await pumpEventQueue();
      expect(nested.value, isNull);
      expect(c.value, isNull);
    },
  );
}
