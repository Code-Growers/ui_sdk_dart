@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

web.HTMLElement? _find(String id) =>
    web.document.getElementById(id) as web.HTMLElement?;
web.HTMLElement _el(String id) => _find(id)!;

web.KeyboardEvent _key(
  web.EventTarget target,
  String key, {
  bool alt = false,
  bool ctrl = false,
  bool meta = false,
  bool shift = false,
}) {
  final event = web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(
      key: key,
      altKey: alt,
      ctrlKey: ctrl,
      metaKey: meta,
      shiftKey: shift,
      bubbles: true,
      cancelable: true,
    ),
  );
  target.dispatchEvent(event);
  return event;
}

const _learn = NavigationItem(
  'learn',
  'Learn',
  links: [NavigationLink('docs', 'Docs', '#docs')],
);
const _about = NavigationItem(
  'about',
  'About',
  links: [NavigationLink('team', 'Team', '#team')],
);
const _blog = NavigationItem('blog', 'Blog', href: '#blog');

Component _exitStyle() => Component.element(
  tag: 'style',
  children: [
    .text(
      '@keyframes navExit {to{opacity:0}} [data-slot=navigation-menu-content][data-ending-style]{animation:navExit 10s linear}',
    ),
  ],
);

void main() {
  // navigation-menu.test.ts
  testClient(
    'keys with a modifier are left to the browser, like Alt+Left for Back',
    (tester) async {
      final c = NavigationMenuController(const [_learn, _blog, _about]);
      tester.pumpComponent(
        SdkNavigationMenu(id: 'nav', label: 'Main', controller: c),
      );
      await pumpEventQueue();
      final learn = _el('nav-learn')..focus();
      for (final modifier in [
        (alt: true, ctrl: false, meta: false, shift: false),
        (alt: false, ctrl: true, meta: false, shift: false),
        (alt: false, ctrl: false, meta: true, shift: false),
        (alt: false, ctrl: false, meta: false, shift: true),
      ]) {
        for (final key in ['ArrowRight', 'ArrowLeft', 'ArrowDown', 'End']) {
          final event = _key(
            learn,
            key,
            alt: modifier.alt,
            ctrl: modifier.ctrl,
            meta: modifier.meta,
            shift: modifier.shift,
          );
          await pumpEventQueue();
          expect(event.defaultPrevented, isFalse, reason: '$modifier $key');
          expect(web.document.activeElement, learn);
          expect(c.value, isNull);
        }
      }
      final plain = _key(learn, 'ArrowRight');
      await pumpEventQueue();
      expect(plain.defaultPrevented, isTrue);
      expect(web.document.activeElement?.id, 'nav-blog');
    },
  );

  testClient(
    'a press with a modifier key or the middle button opens elsewhere',
    (tester) async {
      final c = NavigationMenuController(const [_learn], initial: 'learn');
      tester.pumpComponent(
        SdkNavigationMenu(id: 'nav', label: 'Main', controller: c),
      );
      await pumpEventQueue();
      // Keep the test page where it is.
      final stay = ((web.Event event) => event.preventDefault()).toJS;
      web.document.addEventListener('click', stay);
      addTearDown(() => web.document.removeEventListener('click', stay));
      final link = _el('nav-docs');
      for (final press in [
        web.MouseEventInit(bubbles: true, cancelable: true, metaKey: true),
        web.MouseEventInit(bubbles: true, cancelable: true, ctrlKey: true),
        web.MouseEventInit(bubbles: true, cancelable: true, button: 1),
      ]) {
        link.dispatchEvent(web.MouseEvent('click', press));
        await Future<void>.delayed(Duration.zero);
        expect(c.value, 'learn');
      }
      link.dispatchEvent(
        web.MouseEvent(
          'click',
          web.MouseEventInit(bubbles: true, cancelable: true),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(c.value, isNull);
    },
  );

  testClient(
    'with a viewport, the last open content stays shown while the viewport animates out',
    (tester) async {
      final c = NavigationMenuController(const [_learn, _about]);
      tester.pumpComponent(
        div([
          _exitStyle(),
          SdkNavigationMenu(
            id: 'nav',
            label: 'Main',
            controller: c,
            sharedViewport: true,
          ),
        ]),
      );
      await pumpEventQueue();
      c.setValue('learn');
      await pumpEventQueue();
      final panel = _el('nav-learn-panel');
      expect(panel.hasAttribute('hidden'), isFalse);
      c.setValue(null);
      await pumpEventQueue();
      expect(_el('nav-viewport').hasAttribute('data-closed'), isTrue);
      expect(_find('nav-learn-panel'), isNotNull);
      expect(_el('nav-learn-panel').hasAttribute('hidden'), isFalse);
      expect(_el('nav-learn-panel').hasAttribute('data-ending-style'), isTrue);
      for (final animation in _el('nav-learn-panel').getAnimations().toDart) {
        animation.finish();
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await pumpEventQueue();
      final gone = _find('nav-learn-panel');
      expect(gone == null || gone.hasAttribute('hidden'), isTrue);
    },
  );

  testClient(
    'with a viewport, a content that gave way stays shown while it animates out',
    (tester) async {
      final c = NavigationMenuController(const [_learn, _about]);
      tester.pumpComponent(
        div([
          _exitStyle(),
          SdkNavigationMenu(
            id: 'nav',
            label: 'Main',
            controller: c,
            sharedViewport: true,
          ),
        ]),
      );
      await pumpEventQueue();
      c.setValue('learn');
      await pumpEventQueue();
      c.setValue('about');
      await pumpEventQueue();
      expect(_el('nav-about-panel').hasAttribute('hidden'), isFalse);
      final leaving = _el('nav-learn-panel');
      expect(leaving.hasAttribute('hidden'), isFalse);
      expect(leaving.hasAttribute('data-ending-style'), isTrue);
      for (final animation in leaving.getAnimations().toDart) {
        animation.finish();
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await pumpEventQueue();
      final gone = _find('nav-learn-panel');
      expect(gone == null || gone.hasAttribute('hidden'), isTrue);
      expect(_el('nav-about-panel').hasAttribute('hidden'), isFalse);
    },
  );

  testClient(
    'without a viewport, a content is shown while open or in the page',
    (tester) async {
      final c = NavigationMenuController(const [
        _learn,
        _about,
        NavigationItem(
          'more',
          'More',
          links: [NavigationLink('faq', 'FAQ', '#faq')],
        ),
      ], initial: 'learn');
      tester.pumpComponent(
        SdkNavigationMenu(
          id: 'nav',
          label: 'Main',
          controller: c,
          keepPanelMounted: (id) => id == 'about',
        ),
      );
      await pumpEventQueue();
      expect(_el('nav-learn-panel').hasAttribute('hidden'), isFalse);
      // Kept in the page, though closed.
      expect(_find('nav-about-panel'), isNotNull);
      expect(_el('nav-about-panel').hasAttribute('hidden'), isTrue);
      expect(_find('nav-more-panel'), isNull);
    },
  );

  // navigation-menu-hidden-items.test.ts
  testClient('arrow keys skip a top-level item the bar hides', (tester) async {
    final c = NavigationMenuController(const [_learn, _blog, _about]);
    tester.pumpComponent(
      SdkNavigationMenu(id: 'nav', label: 'Main', controller: c),
    );
    await pumpEventQueue();
    // The bar's styles hide the item.
    final style = web.document.createElement('style')
      ..textContent = '#nav-blog{display:none}';
    web.document.head!.appendChild(style);
    addTearDown(() => style.remove());
    final learn = _el('nav-learn')..focus();
    _key(learn, 'ArrowRight');
    await pumpEventQueue();
    expect(web.document.activeElement?.id, 'nav-about');
    _key(web.document.activeElement!, 'ArrowLeft');
    await pumpEventQueue();
    expect(web.document.activeElement?.id, 'nav-learn');
  });

  // navigation-menu-links.test.ts
  group('navigation-menu-links', () {
    NavigationMenuController render(ClientTester tester) {
      final c = NavigationMenuController(const [_learn], initial: 'learn');
      tester.pumpComponent(
        SdkNavigationMenu(id: 'nav', label: 'Main', controller: c),
      );
      return c;
    }

    testClient(
      'a pressed link closes the menu once the click has reached every handler',
      (tester) async {
        final c = render(tester);
        await pumpEventQueue();
        bool? openWhenDelegated;
        final delegated = ((web.Event event) {
          event.preventDefault();
          openWhenDelegated = c.value != null;
        }).toJS;
        web.document.addEventListener('click', delegated);
        _el('nav-docs').click();
        web.document.removeEventListener('click', delegated);
        expect(openWhenDelegated, isTrue);
        expect(c.value, isNull);
      },
    );

    testClient(
      'a pressed link still closes the menu when a handler stops the click',
      (tester) async {
        final c = render(tester);
        await pumpEventQueue();
        final link = _el('nav-docs');
        link.parentElement!.addEventListener(
          'click',
          ((web.Event event) {
            event.preventDefault();
            event.stopPropagation();
          }).toJS,
        );
        link.click();
        await Future<void>.delayed(Duration.zero);
        expect(c.value, isNull);
      },
    );
  });

  // react/test/navigation-menu-indicator-current.test.tsx
  testClient('the indicator moves to the link that becomes current', (
    tester,
  ) async {
    const pages = [('Home', 39), ('Stores', 50), ('Reports', 60)];
    final style = web.document.createElement('style')
      ..textContent = [
        '#main > ul {display:flex;gap:8px;margin:0;padding:0;list-style:none}',
        for (final (name, width) in pages)
          '#main-$name {display:block;width:${width}px}',
      ].join();
    web.document.head!.appendChild(style);
    addTearDown(() => style.remove());
    List<NavigationItem> items(String current) => [
      for (final (name, _) in pages)
        NavigationItem(name, name, href: '#$name', current: name == current),
    ];
    final c = NavigationMenuController(items('Home'));
    tester.pumpComponent(
      SdkNavigationMenu(id: 'main', label: 'Main', controller: c),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final indicator = _el('main-indicator');
    String box(String side) =>
        indicator.style.getPropertyValue('--active-item-$side');
    expect(indicator.hasAttribute('data-visible'), isTrue);
    expect(box('width'), '39px');
    final home = box('left');
    c.replaceItems(items('Reports'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(
      web.document.querySelector('#main [aria-current=page]')?.textContent,
      'Reports',
    );
    expect(box('width'), '60px');
    expect(box('left'), isNot(home));
  });

  // navigation-menu-viewport.test.ts and
  // react/test/navigation-menu-controlled-reopen.test.tsx
  group('the viewport opens at its content size', () {
    // A link icon changes its content's size, as upstream's icon part does
    // once it binds.
    Future<({NavigationMenuController menu, List<String> Function() heights})>
    render(ClientTester tester) async {
      final style = web.document.createElement('style')
        ..textContent =
            '[data-slot=navigation-menu-content] {height:40px}'
            '[data-slot=navigation-menu-content]:has([data-has-icon]) {height:120px}';
      web.document.head!.appendChild(style);
      addTearDown(() => style.remove());
      final c = NavigationMenuController(const [
        NavigationItem(
          'learn',
          'Learn',
          links: [NavigationLink('docs', 'Docs', '#docs')],
        ),
        NavigationItem(
          'about',
          'About',
          links: [NavigationLink('team', 'Team', '#team')],
        ),
      ]);
      tester.pumpComponent(
        SdkNavigationMenu(
          id: 'main',
          label: 'Main',
          controller: c,
          sharedViewport: true,
          linkIcon: (id) => id == 'team' ? const Component.text('*') : null,
        ),
      );
      await pumpEventQueue();
      final viewport = _el('main-viewport');
      // Each record holds the style before its write, so the styles after
      // each write are the next record's old value and, last, the current one.
      final before = <String?>[];
      void collect(JSArray<web.MutationRecord> records) {
        for (final record in records.toDart) {
          before.add(record.oldValue);
        }
      }

      final observer = web.MutationObserver(
        ((
          JSArray<web.MutationRecord> records,
          web.MutationObserver _,
        ) => collect(records)).toJS,
      );
      observer.observe(
        viewport,
        web.MutationObserverInit(
          attributes: true,
          attributeOldValue: true,
          attributeFilter: ['style'.toJS].toJS,
        ),
      );
      addTearDown(() => observer.disconnect());
      final height = RegExp(r'--viewport-height:\s*([^;]+)');
      return (
        menu: c,
        heights: () {
          collect(observer.takeRecords());
          final written = <String>[];
          for (final style in [
            ...before.skip(1),
            viewport.getAttribute('style'),
          ]) {
            final value = height.firstMatch(style ?? '')?.group(1)?.trim();
            if (value != null && value != written.lastOrNull) {
              written.add(value);
            }
          }
          return written;
        },
      );
    }

    testClient(
      "the viewport opens at its content's size once the parts inside it have bound",
      (tester) async {
        final (:menu, :heights) = await render(tester);
        menu.setValue('about');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(heights(), ['120px']);
      },
    );

    testClient(
      'the viewport opens at the size of the content opened last in the same task',
      (tester) async {
        final (:menu, :heights) = await render(tester);
        menu.setValue('learn');
        menu.setValue('about');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(heights(), ['120px']);
      },
    );

    testClient(
      'a menu opened again after a close opens the viewport at its content size',
      (tester) async {
        final (:menu, :heights) = await render(tester);
        menu.setValue('about');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        menu.setValue(null);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        menu.setValue('about');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        // Every size written, whether opening or closed, is the content's.
        expect(heights(), ['120px']);
      },
    );
  });
}
