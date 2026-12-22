@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'remount.dart';

// Upstream cases that the parity docs had marked N/A but whose behavior a
// Jaspr page can show: selects, popup-in-form, popup, popup-asleep,
// shortcut-slot, page-keys, navigation-menu-fields and virtualizer-find.

@JS('Object.defineProperty')
external JSObject _define(JSObject obj, JSString key, JSObject descriptor);

web.HTMLElement? _find(String id) =>
    web.document.getElementById(id) as web.HTMLElement?;
web.HTMLElement _el(String id) => _find(id)!;

Future<void> _settle() async {
  await pumpEventQueue();
  await Future<void>.delayed(const Duration(milliseconds: 20));
  await pumpEventQueue();
}

web.KeyboardEvent _key(
  web.EventTarget target,
  String key, {
  bool composing = false,
  bool composed = false,
  int? keyCode,
}) {
  final event = web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(
      key: key,
      isComposing: composing,
      bubbles: true,
      cancelable: true,
      composed: composed,
    ),
  );
  if (keyCode != null) {
    _define(event, 'keyCode'.toJS, {'value': keyCode}.jsify()! as JSObject);
  }
  target.dispatchEvent(event);
  return event;
}

/// What [run] printed, like the development warnings asserts emit.
Future<List<String>> _printed(Future<void> Function() run) async {
  final lines = <String>[];
  await runZoned(
    run,
    zoneSpecification: ZoneSpecification(
      print: (_, _, _, line) => lines.add(line),
    ),
  );
  return lines;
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

/// A navigation menu whose open panel holds [content] after its link.
Future<NavigationMenuController> _panel(
  ClientTester tester,
  Component content, {
  bool sharedViewport = false,
}) async {
  final c = NavigationMenuController(const [_learn, _about]);
  tester.remount(
    div([
      SdkNavigationMenu(
        id: 'nav',
        label: 'Main',
        controller: c,
        sharedViewport: sharedViewport,
        panelContent: (id) => id == 'learn' ? content : null,
      ),
    ]),
  );
  await pumpEventQueue();
  c.setValue('learn');
  await _settle();
  return c;
}

void main() {
  // selects.test.ts
  testClient(
    'the trigger drops aria-controls once an animated close unmounts the content',
    (tester) async {
      final c = SdkMenuController(const [MenuEntry('one', 'One')]);
      tester.pumpComponent(
        div([
          Component.element(
            tag: 'style',
            children: [
              .text(
                '@keyframes menuExit {from {opacity:1} to {opacity:0}} [data-slot=menu-content][data-closed] {animation:menuExit 10s linear}',
              ),
            ],
          ),
          SdkMenu(id: 'm', label: 'Actions', controller: c),
        ]),
      );
      c.setOpen(true);
      await _settle();
      final trigger = _el('m-trigger');
      final controls = trigger.getAttribute('aria-controls');
      expect(controls, isNotNull);
      c.setOpen(false);
      await pumpEventQueue();
      // Exiting: the content is still in the page, and the trigger names it.
      expect(_find(controls!), isNotNull);
      expect(trigger.getAttribute('aria-controls'), controls);
      final nodes = web.document.querySelectorAll('[data-slot=menu-content]');
      for (var i = 0; i < nodes.length; i++) {
        for (final a
            in (nodes.item(i)! as web.Element).getAnimations().toDart) {
          a.finish();
        }
      }
      await _settle();
      expect(web.document.querySelector('[data-slot=menu-content]'), isNull);
      expect(_el('m-trigger').hasAttribute('aria-controls'), isFalse);
    },
  );

  // popup-in-form.test.ts
  for (final (name, holdsForm, warned) in [
    ('holding a form, warns', true, true),
    ('holding only fields, stays quiet', false, false),
  ]) {
    testClient('a popover rendered inside a form, $name', (tester) async {
      final lines = await _printed(() async {
        tester.pumpComponent(
          form([
            SdkPopover<void, void>(
              id: 'filter',
              label: 'Filter',
              trigger: 'Filter',
              controller: PopoverController<void, void>(initialOpen: true),
              content: (_) =>
                  holdsForm ? form([input(attributes: {})]) : input(),
            ),
          ]),
        );
        await _settle();
      });
      expect(lines.any((line) => line.contains('nests forms')), warned);
    });
  }

  testClient(
    'a dialog rendered inside a form says its fields belong to that form',
    (tester) async {
      final lines = await _printed(() async {
        tester.pumpComponent(
          form([
            SdkDialog<void, void>(
              id: 'edit',
              title: 'Edit',
              trigger: 'Edit',
              controller: DialogController<void, void>(initialOpen: true),
              content: (_) => input(),
            ),
          ]),
        );
        await _settle();
      });
      expect(
        lines.where((line) => line.contains('its fields belong to that form')),
        hasLength(1),
      );
      expect(lines.any((line) => line.contains('nests forms')), isFalse);
    },
  );

  // A method="dialog" form: `prevent` calls preventDefault on its submit,
  // `stop` only stops it before it reaches the dialog.
  for (final (name, prevent, stop, changes) in [
    ('closes the dialog', false, false, [false]),
    ('whose submit is prevented leaves the dialog open', true, false, <bool>[]),
    (
      'whose submit a handler stops still closes the dialog',
      false,
      true,
      [false],
    ),
  ]) {
    testClient('a method dialog form $name', (tester) async {
      final changes0 = <bool>[];
      final c = DialogController<String, void>(
        initialOpen: true,
        onOpenChange: (change) => changes0.add(change.value),
      );
      tester.pumpComponent(
        SdkDialog<String, void>(
          id: 'method-dialog',
          title: 'Save',
          controller: c,
          content: (_) => form(
            id: 'method-form',
            attributes: {'method': 'dialog'},
            [
              button(
                id: 'method-save',
                attributes: {'value': 'save'},
                [.text('Save')],
              ),
            ],
          ),
        ),
      );
      await _settle();
      final formEl =
          web.document.getElementById('method-form') as web.HTMLFormElement;
      formEl.addEventListener(
        'submit',
        ((web.Event event) {
          if (prevent) event.preventDefault();
          if (stop) event.stopPropagation();
        }).toJS,
      );
      formEl.requestSubmit(_el('method-save'));
      await _settle();
      expect(changes0, changes);
      expect(c.isOpen, changes.isEmpty);
    });
  }

  // popup.test.ts: modalTriple(true) and modalTriple(false), seen through
  // their three effects.
  testClient('modal: true and false mean all or none of the three effects', (
    tester,
  ) async {
    for (final modal in [true, false]) {
      final c = PopoverController<void, void>();
      var activations = 0;
      tester.remount(
        div([
          SdkPopover<void, void>(
            key: ValueKey(modal),
            id: 'p',
            label: 'Details',
            trigger: 'Details',
            controller: c,
            modal: modal,
            content: (_) => button(id: 'inside', [.text('Inside')]),
          ),
          button(
            id: 'background',
            // Clear of the open popover, so a hit test reaches the page.
            attributes: {'style': 'margin-top:400px'},
            onClick: () => activations++,
            [.text('Background')],
          ),
        ]),
      );
      await pumpEventQueue();
      c.open();
      await _settle();
      final background = _el('background');
      // Inert and scroll lock.
      final inert =
          background.closest('[inert]') != null ||
          web.document.querySelector(':modal') != null;
      expect(inert, modal, reason: 'inert, modal=$modal');
      expect(
        web.window.getComputedStyle(web.document.documentElement!).overflowY ==
            'hidden',
        modal,
        reason: 'scroll lock, modal=$modal',
      );
      // Focus trap: focus can't settle outside the popup.
      background.focus();
      await _settle();
      expect(
        web.document.activeElement == background,
        !modal,
        reason: 'trap, modal=$modal',
      );
      // The outside press is consumed: a modal popup's top layer takes the
      // press where the background sits, so it never reaches the page.
      final box = background.getBoundingClientRect();
      final hit = web.document.elementFromPoint(
        box.left + box.width / 2,
        box.top + box.height / 2,
      );
      expect(hit == background, !modal, reason: 'consumed, modal=$modal');
      if (modal) {
        c.close();
        await _settle();
        continue;
      }
      background.dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            pointerType: 'mouse',
          ),
        ),
      );
      background.dispatchEvent(
        web.MouseEvent(
          'click',
          web.MouseEventInit(detail: 1, bubbles: true, cancelable: true),
        ),
      );
      await _settle();
      expect(c.isOpen, isFalse);
      expect(activations, 1, reason: 'not consumed, modal=$modal');
    }
  });

  // popup-asleep.test.ts
  testClient("a shortcut part inherits its trigger's shortcut while asleep", (
    tester,
  ) async {
    final c = DialogController<void, void>();
    tester.pumpComponent(
      SdkDialogTrigger<void, void>(
        id: 't',
        dialogId: 'cmd',
        label: 'Open',
        controller: c,
        shortcut: 'mod+k',
        child: Component.fragment([
          const SdkShortcutKeys.inherited(),
          .text('Open'),
        ]),
      ),
    );
    await pumpEventQueue();
    final kbd = _el('t').querySelector('[data-slot=shortcut]')!;
    expect(kbd.textContent, isNot(''));
    expect(kbd.textContent, formatShortcut('mod+k', apple: isApple()));
    expect(c.isOpen, isFalse);
  });

  // shortcut-slot.test.ts
  testClient("a part's own shortcut wins over the one it inherits", (
    tester,
  ) async {
    tester.pumpComponent(
      div(id: 'hint', [
        const SdkShortcutScope(keys: 'mod+k', child: SdkShortcutKeys('mod+s')),
      ]),
    );
    await pumpEventQueue();
    expect(_el('hint').textContent, formatShortcut('mod+s', apple: isApple()));
  });

  testClient('an element with content of its own keeps it', (tester) async {
    tester.pumpComponent(
      div(id: 'hint', [
        const SdkShortcutKeys('mod+k', child: Component.text('Search')),
      ]),
    );
    await pumpEventQueue();
    expect(_el('hint').textContent, 'Search');
  });

  // page-keys.test.ts
  testClient('a listbox leaves its page keys to a scroll picker', (
    tester,
  ) async {
    final c = ListboxController(const [
      SelectOption('a', 'A'),
      SelectOption('b', 'B'),
      SelectOption('c', 'C'),
    ]);
    tester.pumpComponent(
      SdkListbox(id: 'letter', label: 'Letter', controller: c),
    );
    await pumpEventQueue();
    final root =
        web.document.querySelector('[role=listbox]')! as web.HTMLElement;
    final unbind = bindScrollPicker(root);
    final handled = <bool>[];
    root.addEventListener(
      'keydown',
      ((web.Event event) => handled.add(event.defaultPrevented)).toJS,
    );
    final option = root.querySelector('[role="option"]')! as web.HTMLElement
      ..focus();
    _key(option, 'PageDown');
    expect(handled, [false]);
    unbind();
  });

  // navigation-menu-fields.test.ts
  testClient('keys in a text field inside a panel move its caret, not focus', (
    tester,
  ) async {
    await _panel(
      tester,
      div([
        a(href: '#a', [.text('A')]),
        input(
          id: 'search',
          attributes: {'aria-label': 'Search', 'value': 'docs'},
        ),
        a(href: '#b', [.text('B')]),
      ]),
    );
    final field = _el('search')..focus();
    for (final key in ['ArrowLeft', 'ArrowRight', 'Home', 'End']) {
      final event = _key(field, key);
      expect(event.defaultPrevented, isFalse, reason: key);
      expect(web.document.activeElement, field, reason: key);
    }
  });

  testClient(
    'keys in a text field inside a focusable shadow host move its caret, not focus',
    (tester) async {
      await _panel(
        tester,
        div([
          a(href: '#a', [.text('A')]),
          Component.element(
            tag: 'x-field',
            id: 'host',
            attributes: {'tabindex': '0'},
          ),
          a(href: '#b', [.text('B')]),
        ]),
      );
      final host = _el('host');
      final shadow = host.attachShadow(
        web.ShadowRootInit(mode: 'open', delegatesFocus: true),
      );
      final field = web.document.createElement('input') as web.HTMLElement;
      shadow.appendChild(field);
      field.focus();
      final event = _key(field, 'ArrowLeft', composed: true);
      expect(event.defaultPrevented, isFalse);
      expect(shadow.activeElement, field);
    },
  );

  testClient(
    'arrow keys on a contenteditable="False" tab stop inside a panel still move to the next link',
    (tester) async {
      await _panel(
        tester,
        div([
          a(href: '#a', [.text('A')]),
          span(
            id: 'note',
            attributes: {'tabindex': '0', 'contenteditable': 'False'},
            [.text('Note')],
          ),
          a(id: 'b', href: '#b', [.text('B')]),
        ]),
      );
      _el('note').focus();
      _key(web.document.activeElement!, 'ArrowDown');
      expect(web.document.activeElement, _el('b'));
    },
  );

  testClient(
    'every panel key on a checkbox or button input does what it does on a link',
    (tester) async {
      Future<bool> handled(
        String key,
        Component middle,
        String selector,
      ) async {
        await _panel(
          tester,
          div([
            a(href: '#a', [.text('A')]),
            middle,
            a(href: '#b', [.text('B')]),
          ]),
        );
        (web.document.querySelector('#nav-learn-panel $selector')!
                as web.HTMLElement)
            .focus();
        return _key(web.document.activeElement!, key).defaultPrevented;
      }

      for (final key in [
        'ArrowDown',
        'ArrowUp',
        'ArrowLeft',
        'ArrowRight',
        'Home',
        'End',
      ]) {
        final onLink = await handled(
          key,
          a(href: '#c', [.text('C')]),
          'a[href="#c"]',
        );
        for (final type in ['checkbox', 'submit', 'button']) {
          expect(
            [
              key,
              type,
              await handled(
                key,
                input(attributes: {'type': type, 'aria-label': 'Pick'}),
                'input',
              ),
            ],
            [key, type, onLink],
          );
        }
      }
    },
  );

  testClient(
    'arrow keys on a checkbox or button input inside a panel still move to the next link',
    (tester) async {
      for (final type in ['checkbox', 'submit', 'button']) {
        await _panel(
          tester,
          div(key: ValueKey(type), [
            a(href: '#a', [.text('A')]),
            input(attributes: {'type': type, 'aria-label': 'Pick'}),
            a(id: 'b', href: '#b', [.text('B')]),
          ]),
        );
        (web.document.querySelector('#nav-learn-panel input')!
                as web.HTMLElement)
            .focus();
        _key(web.document.activeElement!, 'ArrowDown');
        expect(web.document.activeElement, _el('b'), reason: type);
      }
    },
  );

  testClient(
    'Tab while an input method composes in a field inside the viewport stays in the field',
    (tester) async {
      final c = await _panel(
        tester,
        input(id: 'search', attributes: {'aria-label': 'Search'}),
        sharedViewport: true,
      );
      final field = _el('search')..focus();
      for (final (composing, keyCode) in [(true, null), (false, 229)]) {
        final event = _key(
          field,
          'Tab',
          composing: composing,
          keyCode: keyCode,
        );
        expect(event.defaultPrevented, isFalse);
        expect(web.document.activeElement, field);
        expect(c.value, 'learn');
      }
    },
  );

  // virtualizer-find.test.ts: the stand-ins are the list's children, so
  // turning findability off is how the page lets go of them.
  testClient('disconnecting removes the layers', (tester) async {
    final v = Virtualizer(
      keys: [for (var i = 0; i < 1000; i++) 'k$i'],
      estimate: (_) => 20,
    );
    Component list(bool findable) => div(
      attributes: {'style': 'height:100px'},
      [
        SdkVirtualList(
          id: 'rows',
          label: 'Rows',
          controller: v,
          extent: 100,
          findable: findable ? (index) => 'Row $index' : null,
          itemBuilder: (item) => div([.text('Row ${item.index}')]),
        ),
      ],
    );
    tester.pumpComponent(list(true));
    await _settle();
    expect(
      _el('rows').querySelectorAll('[data-findable]').length,
      greaterThan(0),
    );
    tester.remount(list(false));
    await _settle();
    expect(_el('rows').querySelector('[data-findable]'), isNull);
    expect(_el('rows').querySelector('[data-findable-found]'), isNull);
  });
}
