@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/input_source.dart';
import 'package:ui_sdk_jaspr/src/scrollbar_press.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';

import 'dart:js_interop_unsafe';

import 'package:universal_web/web.dart' as web;

// Ports of upstream popup.test.ts, popover.test.ts, popup-asleep.test.ts and
// popup-in-form.test.ts cases that need a browser.

@JS('Object.defineProperty')
external JSObject _define(JSObject obj, JSString key, JSObject descriptor);

@JS('Reflect.deleteProperty')
external bool _remove(JSObject obj, JSString key);

@JS('CSS')
external JSObject get _css;

web.HTMLElement _el(String id) =>
    web.document.getElementById(id)! as web.HTMLElement;

web.KeyboardEvent _key(web.EventTarget target, String key) {
  final event = web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
  );
  target.dispatchEvent(event);
  return event;
}

void _pointer(
  web.EventTarget target,
  String type,
  num x,
  num y, {
  String kind = 'mouse',
}) => target.dispatchEvent(
  web.PointerEvent(
    type,
    web.PointerEventInit(
      bubbles: true,
      cancelable: true,
      composed: true,
      pointerType: kind,
      isPrimary: true,
      button: 0,
      buttons: type == 'pointerdown' ? 1 : 0,
      width: kind == 'touch' ? 20 : 1,
      height: kind == 'touch' ? 20 : 1,
      pressure: type == 'pointerdown' ? 0.5 : 0,
      clientX: x.round(),
      clientY: y.round(),
    ),
  ),
);

void _click(web.EventTarget target, num x, num y) => target.dispatchEvent(
  web.MouseEvent(
    'click',
    web.MouseEventInit(
      bubbles: true,
      cancelable: true,
      detail: 1,
      clientX: x.round(),
      clientY: y.round(),
    ),
  ),
);

Component _popover(PopoverController<void, void> c, {bool modal = false}) =>
    div([
      div(
        id: 'empty',
        styles: const Styles(raw: {'height': '40px', 'width': '200px'}),
        [],
      ),
      SdkPopover<void, void>(
        id: 'p',
        label: 'Filters',
        trigger: 'Filters',
        modal: modal,
        controller: c,
        content: (_) => button(id: 'inside', [Component.text('Inside')]),
      ),
    ]);

void main() {
  testClient(
    'the shortcut part is hidden from screen readers, which hear aria-keyshortcuts',
    (tester) async {
      tester.pumpComponent(
        SdkPopover<void, void>(
          id: 'p',
          label: 'Info',
          trigger: 'Info',
          triggerShortcut: 'mod+i',
          showShortcut: true,
          controller: PopoverController<void, void>(),
          content: (_) => span([]),
        ),
      );
      await pumpEventQueue();
      final hint = web.document.querySelector('[data-slot=popover-shortcut]')!;
      expect(hint.getAttribute('aria-hidden'), 'true');
      expect(hint.textContent, isNotEmpty);
      expect(_el('p-trigger').getAttribute('aria-keyshortcuts'), isNotEmpty);
    },
  );

  group('openers', () {
    testClient('no event is an imperative open, like a controller', (
      tester,
    ) async {
      final c = DialogController<void, void>();
      tester.pumpComponent(
        SdkDialog<void, void>(
          id: 'd',
          title: 'Settings',
          controller: c,
          content: (_) => span([]),
        ),
      );
      await pumpEventQueue();
      c.open();
      expect(c.openingReason, PopupReason.imperative);
      expect(c.openingSource, ChangeSource.programmatic);
    });

    test('Enter opens from the keyboard', () {
      expect(InputSource.classify(type: 'keydown'), ChangeSource.keyboard);
    });

    testClient(
      "a screen reader's click, with no key or pointer press behind it, opens like a key",
      (tester) async {
        // Dart reports the click as virtual. Popups treat a virtual open as
        // they treat a key: only touch focuses the popup itself.
        expect(
          InputSource.classify(type: 'click', mouse: true, detail: 0),
          ChangeSource.virtual,
        );
        final c = DialogController<void, void>();
        tester.pumpComponent(
          SdkDialog<void, void>(
            id: 'd',
            title: 'Settings',
            trigger: 'Open',
            controller: c,
            content: (_) => input(id: 'field'),
          ),
        );
        await pumpEventQueue();
        for (final source in [
          ChangeSource.keyboard,
          ChangeSource.virtual,
          ChangeSource.touch,
        ]) {
          withChangeSource(source, () => _el('d-trigger').click());
          await pumpEventQueue();
          expect(c.openingSource, source);
          expect(
            web.document.activeElement?.id,
            source == ChangeSource.touch ? 'd' : 'field',
            reason: '$source',
          );
          c.close();
          await pumpEventQueue();
        }
      },
    );

    test('a pointerdown is a pointer open, even though its detail is 0', () {
      expect(
        InputSource.classify(
          type: 'pointerdown',
          mouse: true,
          pointerType: 'mouse',
          width: 1,
          height: 1,
          pressure: 0.5,
          detail: 0,
        ),
        ChangeSource.mouse,
      );
    });

    test('touch is told apart from other pointers', () {
      expect(
        InputSource.classify(
          type: 'pointerdown',
          mouse: true,
          pointerType: 'touch',
          width: 20,
          height: 20,
          pressure: 0.5,
        ),
        ChangeSource.touch,
      );
      expect(
        InputSource.classify(
          type: 'pointerdown',
          mouse: true,
          pointerType: 'pen',
          width: 1,
          height: 1,
          pressure: 0.5,
        ),
        ChangeSource.pen,
      );
    });

    test('a click a script sent is an imperative open', () {
      expect(
        InputSource.classify(
          type: 'click',
          isTrusted: false,
          mouse: true,
          detail: 0,
        ),
        ChangeSource.programmatic,
      );
    });
  });

  group('focus after an outside press', () {
    testClient(
      'a mouse press on empty space returns focus once the press is over',
      (tester) async {
        final c = PopoverController<void, void>();
        tester.pumpComponent(_popover(c));
        await pumpEventQueue();
        _el('p-trigger').click();
        await pumpEventQueue();
        _el('inside').focus();
        final empty = _el('empty'), box = empty.getBoundingClientRect();
        _pointer(empty, 'pointerdown', box.left + 5, box.top + 5);
        // The mousedown on empty space takes focus off the popup.
        (web.document.activeElement as web.HTMLElement?)?.blur();
        _pointer(empty, 'pointerup', box.left + 5, box.top + 5);
        _click(empty, box.left + 5, box.top + 5);
        await pumpEventQueue();
        expect(c.isOpen, isFalse);
        expect(web.document.activeElement, _el('p-trigger'));
      },
    );

    testClient('a tap returns focus at once, since it dismisses on click', (
      tester,
    ) async {
      final c = PopoverController<void, void>();
      tester.pumpComponent(_popover(c));
      await pumpEventQueue();
      _el('p-trigger').click();
      await pumpEventQueue();
      _el('inside').focus();
      final empty = _el('empty'), box = empty.getBoundingClientRect();
      _pointer(empty, 'pointerdown', box.left + 5, box.top + 5, kind: 'touch');
      _pointer(empty, 'pointerup', box.left + 5, box.top + 5, kind: 'touch');
      _click(empty, box.left + 5, box.top + 5);
      expect(c.isOpen, isFalse);
      expect(web.document.activeElement, _el('p-trigger'));
    });

    testClient('a consumed press never reached its target, so focus returns', (
      tester,
    ) async {
      final c = DialogController<void, void>();
      tester.pumpComponent(
        div([
          input(id: 'page-field'),
          SdkDialog<void, void>(
            id: 'd',
            title: 'Settings',
            trigger: 'Open',
            controller: c,
            content: (_) => input(id: 'field'),
          ),
        ]),
      );
      await pumpEventQueue();
      _el('d-trigger').focus();
      _el('d-trigger').click();
      await pumpEventQueue();
      expect(web.document.activeElement?.id, 'field');
      // The modal's backdrop takes the press meant for the page's field.
      final panel = _el('d');
      _pointer(panel, 'pointerdown', 2, 2);
      _pointer(panel, 'pointerup', 2, 2);
      _click(panel, 2, 2);
      await pumpEventQueue();
      expect(c.isOpen, isFalse);
      expect(web.document.activeElement, _el('d-trigger'));
    });
  });

  group('scrollbar presses', () {
    const box = (
      width: 200.0,
      height: 100.0,
      clientLeft: 1.0,
      clientTop: 1.0,
      clientWidth: 183.0,
      clientHeight: 98.0,
    );
    const borders = (top: 1.0, right: 1.0, bottom: 1.0, left: 1.0);
    bool on(
      double x,
      double y, {
      double clientLeft = 1,
      double clientWidth = 183,
    }) => onScrollbar(
      x: x,
      y: y,
      width: box.width,
      height: box.height,
      clientLeft: clientLeft,
      clientTop: box.clientTop,
      clientWidth: clientWidth,
      clientHeight: box.clientHeight,
      borders: borders,
    );

    test("a press on the vertical scrollbar isn't on the content", () {
      expect(on(190, 50), isTrue);
    });

    test("a press on the content or the border isn't on the scrollbar", () {
      expect(on(100, 50), isFalse);
      expect(on(199.5, 50), isFalse);
    });

    test('in right-to-left layouts the scrollbar is on the left', () {
      expect(on(8, 50, clientLeft: 17), isTrue);
      expect(on(190, 50, clientLeft: 17), isFalse);
    });

    test('an element without scrollbars has none to press', () {
      expect(on(190, 50, clientWidth: 198), isFalse);
    });

    testClient(
      "a press on a scrollbar beside an open popover doesn't close it",
      (tester) async {
        final c = PopoverController<void, void>();
        tester.pumpComponent(
          div([
            Component.element(
              tag: 'style',
              children: [
                Component.text(
                  '#scroller::-webkit-scrollbar{width:16px;height:16px}'
                  '#scroller::-webkit-scrollbar-thumb{background:#888}',
                ),
              ],
            ),
            div(
              id: 'scroller',
              styles: const Styles(
                raw: {
                  'width': '200px',
                  'height': '100px',
                  'overflow': 'scroll',
                },
              ),
              [
                div(styles: const Styles(raw: {'height': '400px'}), []),
              ],
            ),
            SdkPopover<void, void>(
              id: 'p',
              label: 'Filters',
              trigger: 'Filters',
              controller: c,
              content: (_) => span([]),
            ),
          ]),
        );
        await pumpEventQueue();
        _el('p-trigger').click();
        await pumpEventQueue();
        expect(c.isOpen, isTrue);
        final scroller = _el('scroller'),
            rect = scroller.getBoundingClientRect();
        // Overlay scrollbars, like Firefox headless draws, take no room and
        // can't be told from the content beneath them.
        if (scroller.clientWidth >= 200) {
          markTestSkipped('This browser draws overlay scrollbars.');
          return;
        }
        _pointer(scroller, 'pointerdown', rect.left + 192, rect.top + 40);
        await pumpEventQueue();
        expect(c.isOpen, isTrue, reason: 'The scrollbar is not the page.');
        _pointer(scroller, 'pointerdown', rect.left + 50, rect.top + 40);
        await pumpEventQueue();
        expect(c.isOpen, isFalse);
      },
    );
  });

  group('scroll lock', () {
    void fakeGutter(int width) {
      final root = web.document.documentElement!;
      _define(
        root,
        'clientWidth'.toJS,
        {'configurable': true, 'value': web.window.innerWidth - width}.jsify()!
            as JSObject,
      );
      addTearDown(() => _remove(root, 'clientWidth'.toJS));
    }

    Component modal(DialogController<void, void> c) => SdkDialog<void, void>(
      id: 'd',
      title: 'Settings',
      controller: c,
      content: (_) => span([]),
    );

    testClient(
      "a classic scrollbar keeps its gutter, so the page doesn't shift",
      (tester) async {
        final c = DialogController<void, void>();
        tester.pumpComponent(modal(c));
        await pumpEventQueue();
        fakeGutter(15);
        c.open();
        await pumpEventQueue();
        final style = (web.document.documentElement! as web.HTMLElement).style;
        expect(style.getPropertyValue('overflow-y'), 'hidden');
        expect(style.getPropertyValue('scroll-behavior'), 'auto');
        expect(style.getPropertyValue('scrollbar-gutter'), 'stable');
        expect(style.getPropertyValue('padding-right'), isEmpty);
        c.close();
        await pumpEventQueue();
        expect(style.getPropertyValue('scrollbar-gutter'), isEmpty);
      },
    );

    testClient(
      "without scrollbar-gutter support, padding takes the scrollbar's place",
      (tester) async {
        final supports = _css.getProperty<JSFunction>('supports'.toJS);
        _css.setProperty(
          'supports'.toJS,
          ((JSAny? property, JSAny? value) => false.toJS).toJS,
        );
        addTearDown(() => _css.setProperty('supports'.toJS, supports));
        final root = web.document.documentElement! as web.HTMLElement;
        root.style.setProperty('padding-right', '10px');
        addTearDown(() => root.style.removeProperty('padding-right'));
        final c = DialogController<void, void>();
        tester.pumpComponent(modal(c));
        await pumpEventQueue();
        fakeGutter(15);
        c.open();
        await pumpEventQueue();
        expect(root.style.getPropertyValue('padding-right'), '25px');
        expect(root.style.getPropertyValue('scrollbar-gutter'), isEmpty);
        c.close();
        await pumpEventQueue();
        expect(root.style.getPropertyValue('padding-right'), '10px');
      },
    );
  });

  testClient(
    'presets: a dialog and a popover trap Tab only when modal, and a dialog blocks shortcuts only when it locks the page',
    (tester) async {
      var calls = 0;
      final registry = SdkShortcutRegistry()
        ..register(ShortcutBinding('k', () => calls++));
      final c = DialogController<void, void>();
      late void Function(void Function()) update;
      var mode = 'modal';
      tester.pumpComponent(
        SdkShortcutHost(
          registry: registry,
          child: StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return div([
                button(id: 'page', [Component.text('Page')]),
                SdkDialog<void, void>(
                  id: 'd',
                  title: 'Settings',
                  trigger: 'Open',
                  modal: mode == 'modal',
                  trapFocus: mode == 'trap-focus',
                  defaultParts: false,
                  controller: c,
                  content: (_) => div([
                    button(id: 'first', [Component.text('First')]),
                    button(id: 'last', [Component.text('Last')]),
                  ]),
                ),
              ]);
            },
          ),
        ),
      );
      await pumpEventQueue();
      final results = <String, (bool, int)>{};
      for (final next in ['modal', 'none', 'trap-focus']) {
        update(() => mode = next);
        await pumpEventQueue();
        c.open();
        await pumpEventQueue();
        final last = _el('last')..focus();
        final wrapped =
            _key(last, 'Tab').defaultPrevented &&
            web.document.activeElement?.id == 'first';
        final before = calls;
        _key(_el('first'), 'k');
        results[next] = (wrapped, calls - before);
        c.close();
        await pumpEventQueue();
      }
      expect(results, {
        'modal': (true, 0),
        'none': (false, 1),
        'trap-focus': (true, 1),
      });
    },
  );

  testClient(
    "a tooltip's shortcut that arrives after its trigger binds takes the platform's names",
    (tester) async {
      final navigator = web.window.navigator as JSObject;
      _define(
        navigator,
        'platform'.toJS,
        {'configurable': true, 'value': 'MacIntel'}.jsify()! as JSObject,
      );
      addTearDown(() => _remove(navigator, 'platform'.toJS));
      String? shortcut;
      late void Function(void Function()) update;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkTooltip<void>(
              id: 'tip',
              trigger: 'Save',
              message: 'Save the file',
              shortcut: shortcut,
              controller: TooltipController<void>(),
            );
          },
        ),
      );
      await pumpEventQueue();
      expect(_el('tip-trigger').hasAttribute('aria-keyshortcuts'), isFalse);
      update(() => shortcut = 'mod+s');
      await pumpEventQueue();
      expect(_el('tip-trigger').getAttribute('aria-keyshortcuts'), 'Meta+S');
    },
  );

  testClient('canceled hover events skip popover and submenu hover handlers', (
    tester,
  ) async {
    final pop = PopoverController<void, void>(
      openOnHover: true,
      delay: Duration.zero,
    );
    final menu = SdkMenuController(const [
      MenuEntry('a', 'Alpha'),
      MenuEntry(
        'more',
        'More',
        kind: MenuEntryKind.submenu,
        children: [MenuEntry('inside', 'Inside')],
      ),
    ]);
    tester.pumpComponent(
      div([
        SdkPopover<void, void>(
          id: 'pop',
          label: 'Info',
          trigger: 'Info',
          controller: pop,
          content: (_) => span([]),
        ),
        SdkMenu(id: 'm', label: 'Tools', controller: menu),
      ]),
    );
    await pumpEventQueue();
    // An app's capturing listener cancels the hover before the parts hear it.
    final cancel = ((web.Event event) => event.preventDefault()).toJS;
    for (final type in ['pointerenter', 'pointermove']) {
      web.document.addEventListener(type, cancel, true.toJS);
    }
    addTearDown(() {
      for (final type in ['pointerenter', 'pointermove']) {
        web.document.removeEventListener(type, cancel, true.toJS);
      }
    });
    _pointer(_el('pop-trigger'), 'pointerenter', 5, 5);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(pop.isOpen, isFalse);

    _el('m-trigger').click();
    await pumpEventQueue();
    final active = menu.active;
    _pointer(_el('m-entry-more'), 'pointermove', 5, 5);
    await pumpEventQueue();
    expect(menu.active, active);
    expect(menu.path, isEmpty);
  });

  testClient(
    'Enter in a command search with nothing highlighted submits no form',
    (tester) async {
      tester.pumpComponent(
        form([
          SdkPrimitive(
            definition: commandPrimitive,
            options: SdkCommandOptions.declarative(
              id: 'cmd',
              items: const [CommandItem('name', 'Name')],
            ),
            builder: (_) => const SdkCommandPart(),
          ),
        ]),
      );
      await pumpEventQueue();
      final search = _el('cmd-search') as web.HTMLInputElement;
      search.focus();
      search.value = 'zzz';
      search.dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(web.document.querySelector('[data-highlighted]'), isNull);
      expect(_key(search, 'Enter').defaultPrevented, isTrue);
    },
  );
}
