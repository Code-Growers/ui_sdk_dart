@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'agent navigation panels follow live trigger order, names and availability',
    (tester) async {
      final registry = ObservationRegistry();
      final menu = NavigationMenuController(const [
        NavigationItem('first', 'First'),
        NavigationItem('second', 'Second'),
        NavigationItem('plain', 'Pricing', href: '#pricing'),
        NavigationItem('third', 'Third'),
      ]);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkNavigationMenu(
            id: 'links',
            label: 'Main',
            controller: menu,
          ),
        ),
      );
      await pumpEventQueue();
      final first = web.document.getElementById('links-first')!;
      final second = web.document.getElementById('links-second')!;
      final third = web.document.getElementById('links-third')!;
      final list = first.parentElement!.parentElement!;
      list.insertBefore(third.parentElement!, first.parentElement!);
      third.setAttribute('aria-label', 'Überblick');
      second.setAttribute('aria-disabled', 'true');
      AgentComponent query() => registry.query(within: 'Main').single;
      Future<AgentStatus> open(Object? target) async => (await registry.act([
        AgentStep('Main', 'setValue', [target]),
      ])).status;
      expect(query().items.map((i) => i.value), ['third', 'first', 'second']);
      expect(query().items.first.label, 'Überblick');
      expect(query().items.last.disabled, true);
      expect(await open('second'), AgentStatus.refused);
      expect(await open('Pricing'), AgentStatus.refused);
      first.setAttribute('aria-label', 'Überblick');
      expect(await open('UBERBLICK'), AgentStatus.refused);
      first.parentElement!.setAttribute('hidden', '');
      expect(query().items.map((i) => i.value), ['third', 'second']);
      third.setAttribute('aria-label', 'first');
      expect(await open('first'), AgentStatus.refused);
      third.setAttribute('aria-label', 'Überblick');
      expect(await open('uberblick'), AgentStatus.completed);
      expect(menu.value, 'third');
      expect(await open(null), AgentStatus.completed);
      expect(menu.value, isNull);
    },
  );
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

  testClient(
    'switching panels resizes the viewport without a ResizeObserver loop',
    (tester) async {
      final style = web.document.createElement('style')
        ..textContent =
            '#nav-viewport { width: var(--viewport-width); height: var(--viewport-height) }'
            '#nav-a-panel, #nav-b-panel { width: max-content }';
      web.document.head!.appendChild(style);
      addTearDown(() => style.remove());
      final errors = <String>[];
      final listener = ((web.Event event) {
        errors.add((event as web.ErrorEvent).message);
        event.stopImmediatePropagation();
      }).toJS;
      web.window.addEventListener('error', listener, true.toJS);
      addTearDown(
        () => web.window.removeEventListener('error', listener, true.toJS),
      );
      final c = NavigationMenuController(const [
        NavigationItem('a', 'Products'),
        NavigationItem('b', 'Resources'),
      ], openOnHover: false);
      tester.pumpComponent(
        div([
          div(id: 'navigation-target', []),
          SdkNavigationMenu(
            id: 'nav',
            label: 'Site',
            controller: c,
            container: '#navigation-target',
            sharedViewport: true,
            panelContent: (id) => div(
              id: 'size-$id',
              attributes: {
                'style': id == 'a'
                    ? 'width:320px;height:180px'
                    : 'width:200px;height:90px',
              },
              [],
            ),
          ),
        ]),
      );
      await pumpEventQueue();
      final viewport = web.document.getElementById('nav-viewport')!;
      Future<void> frames() async {
        for (var i = 0; i < 6; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
        }
      }

      for (final (id, width) in [('a', 320), ('b', 200), ('a', 320)]) {
        web.document
            .getElementById('nav-$id')!
            .dispatchEvent(
              web.MouseEvent('click', web.MouseEventInit(bubbles: true)),
            );
        await frames();
        expect(viewport.getBoundingClientRect().width, closeTo(width, 1));
      }
      // Content that grows while its panel stays open.
      web.document
          .getElementById('size-a')!
          .setAttribute('style', 'width:360px;height:220px');
      await frames();
      expect(viewport.getBoundingClientRect().width, closeTo(360, 1));
      expect(errors, isEmpty);
    },
  );
}
