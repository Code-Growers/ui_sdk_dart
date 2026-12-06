@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream dialog.test.ts, dialog-custom-slot.test.ts,
// dialog-escape-outside.test.ts, dialog-select-initial-text.test.ts and
// focus-trap.test.ts cases that need a browser.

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

void _press(web.EventTarget target, num x, num y, {String kind = 'mouse'}) {
  for (final type in ['pointerdown', 'pointerup']) {
    target.dispatchEvent(
      web.PointerEvent(
        type,
        web.PointerEventInit(
          bubbles: true,
          cancelable: true,
          pointerType: kind,
          isPrimary: true,
          button: 0,
          buttons: type == 'pointerdown' ? 1 : 0,
          clientX: x.round(),
          clientY: y.round(),
        ),
      ),
    );
  }
  target.dispatchEvent(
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
}

Component _plain(
  DialogController<void, void> c, {
  bool modal = true,
  String id = 'd',
}) => div([
  button(id: 'outside', [Component.text('Outside')]),
  SdkDialog<void, void>(
    id: id,
    title: 'Settings',
    modal: modal,
    controller: c,
    content: (_) => button(id: 'inside', [Component.text('Inside')]),
  ),
]);

void main() {
  // Ports of the upstream dialog.nested-popups spec: a backdrop press that
  // closes a menu, or a modal popover, open inside the dialog closes only it.
  group('nested popups take the backdrop press', () {
    for (final (name, menu) in [('a menu', true), ('a modal popover', false)]) {
      testClient(
        'pressing the backdrop with $name open in the dialog closes only it',
        (tester) async {
          final c = DialogController<void, void>(initialOpen: true);
          final options = SdkMenuController(const [MenuEntry('one', 'One')]);
          final details = PopoverController<void, void>();
          tester.pumpComponent(
            SdkDialog<void, void>(
              id: 'd',
              title: 'Profile settings',
              controller: c,
              content: (_) => div([
                if (menu)
                  SdkMenu(id: 'options', label: 'Options', controller: options)
                else
                  SdkPopover<void, void>(
                    id: 'details',
                    label: 'Profile details',
                    trigger: 'Details',
                    modal: true,
                    controller: details,
                    content: (_) => button([.text('Fine')]),
                  ),
              ]),
            ),
          );
          await pumpEventQueue();
          if (menu) {
            options.show();
          } else {
            details.open();
          }
          await pumpEventQueue();
          await Future<void>.delayed(const Duration(milliseconds: 16));
          bool popupOpen() => menu ? options.open : details.isOpen;
          expect(popupOpen(), isTrue);
          void backdrop() {
            final hit = web.document.elementFromPoint(5, 5)!;
            _press(hit, 5, 5);
          }

          backdrop();
          await pumpEventQueue();
          await Future<void>.delayed(const Duration(milliseconds: 16));
          expect(popupOpen(), isFalse);
          expect(c.isOpen, isTrue);
          if (menu) {
            backdrop();
            await pumpEventQueue();
            expect(c.isOpen, isFalse);
          }
        },
      );
    }
  });

  group('::backdrop presses', () {
    testClient('a press outside the box landed on the backdrop', (
      tester,
    ) async {
      final c = DialogController<void, void>(initialOpen: true);
      tester.pumpComponent(_plain(c));
      await pumpEventQueue();
      final panel = _el('d');
      final box = panel.getBoundingClientRect();
      expect(c.isOpen, isTrue);
      _press(panel, 2, 2);
      await pumpEventQueue();
      expect(c.isOpen, isFalse, reason: 'Above and left of the box.');
      c.open();
      await pumpEventQueue();
      _press(panel, (box.left + box.right) / 2, box.bottom + 10);
      await pumpEventQueue();
      expect(c.isOpen, isFalse, reason: 'Below the box.');
    });

    testClient('a press inside the box or on its edge landed on the dialog', (
      tester,
    ) async {
      final c = DialogController<void, void>(initialOpen: true);
      tester.pumpComponent(_plain(c));
      await pumpEventQueue();
      final panel = _el('d');
      final box = panel.getBoundingClientRect();
      _press(panel, (box.left + box.right) / 2, box.top + 4);
      await pumpEventQueue();
      expect(c.isOpen, isTrue);
      _press(panel, box.left.ceil(), box.top.ceil());
      await pumpEventQueue();
      expect(c.isOpen, isTrue, reason: 'The edge is the dialog.');
    });
  });

  group('dismissal policy', () {
    testClient(
      "a refused press beside a non-modal dialog is the page's, not an attempt",
      (tester) async {
        final attempts = <PopupReason>[];
        final c = DialogController<void, void>(
          initialOpen: true,
          dismissible: false,
          onDismissAttempt: attempts.add,
        );
        tester.pumpComponent(_plain(c, modal: false));
        await pumpEventQueue();
        final outside = _el('outside');
        final box = outside.getBoundingClientRect();
        _press(outside, box.left + 2, box.top + 2);
        await pumpEventQueue();
        expect(attempts, isEmpty);
        expect(c.isOpen, isTrue);
        _el('inside').focus();
        expect(_key(_el('inside'), 'Escape').defaultPrevented, isTrue);
        await pumpEventQueue();
        expect(attempts, [PopupReason.escapeKey]);
        expect(c.isOpen, isTrue);
      },
    );

    testClient("a press beside a non-modal dialog isn't an attempt", (
      tester,
    ) async {
      final attempts = <PopupReason>[];
      final c = DialogController<void, void>(
        initialOpen: true,
        onDismissAttempt: attempts.add,
      );
      tester.pumpComponent(_plain(c, modal: false));
      await pumpEventQueue();
      final outside = _el('outside');
      final box = outside.getBoundingClientRect();
      _press(outside, box.left + 2, box.top + 2);
      await pumpEventQueue();
      expect(attempts, isEmpty);
      expect(c.isOpen, isTrue);
    });
  });

  for (final kind in ['dialog', 'drawer']) {
    testClient(
      'a $kind whose content has its own data-slot handles Escape before the page',
      (tester) async {
        Component content(void _) => div([
          input(attributes: {'aria-label': 'First'}),
          button(id: 'last', [Component.text('Last')]),
        ]);
        late final DialogController<void, void> c;
        if (kind == 'dialog') {
          c = DialogController<void, void>(initialOpen: true);
          tester.pumpComponent(
            SdkDialog<void, void>(
              id: 'd',
              title: 'Settings',
              trigger: 'Open',
              controller: c,
              content: content,
            ),
          );
        } else {
          c = DrawerController<void, void>(initialOpen: true);
          tester.pumpComponent(
            SdkDrawer<void, void>(
              id: 'd',
              title: 'Settings',
              trigger: 'Open',
              controller: c as DrawerController<void, void>,
              content: content,
            ),
          );
        }
        await pumpEventQueue();
        _el('d').setAttribute('data-slot', 'sheet-content');
        final seen = <bool>[];
        final listener = ((web.Event event) {
          seen.add(event.defaultPrevented);
        }).toJS;
        web.document.body!.addEventListener('keydown', listener);
        addTearDown(
          () => web.document.body!.removeEventListener('keydown', listener),
        );
        _el('last').focus();
        _key(_el('last'), 'Escape');
        expect(seen, [true]);
        await pumpEventQueue();
        expect(c.isOpen, isFalse);
      },
    );
  }

  group('dialog-escape-outside', () {
    testClient(
      "Escape with focus outside a non-modal dialog stays the page's",
      (tester) async {
        final c = DialogController<void, void>(initialOpen: true);
        tester.pumpComponent(_plain(c, modal: false));
        await pumpEventQueue();
        final outside = _el('outside')..focus();
        expect(_key(outside, 'Escape').defaultPrevented, isFalse);
        await pumpEventQueue();
        expect(c.isOpen, isTrue);
      },
    );

    testClient(
      'a page Escape shortcut runs while focus is outside a non-modal dialog',
      (tester) async {
        var calls = 0;
        final registry = SdkShortcutRegistry()
          ..register(ShortcutBinding('escape', () => calls++));
        final c = DialogController<void, void>(initialOpen: true);
        tester.pumpComponent(
          SdkShortcutHost(registry: registry, child: _plain(c, modal: false)),
        );
        await pumpEventQueue();
        final outside = _el('outside')..focus();
        _key(outside, 'Escape');
        await pumpEventQueue();
        expect(calls, 1);
        expect(c.isOpen, isTrue);
      },
    );

    testClient('Escape inside a non-modal dialog closes it and is handled', (
      tester,
    ) async {
      final c = DialogController<void, void>(initialOpen: true);
      tester.pumpComponent(_plain(c, modal: false));
      await pumpEventQueue();
      final inside = _el('inside')..focus();
      expect(_key(inside, 'Escape').defaultPrevented, isTrue);
      await pumpEventQueue();
      expect(c.isOpen, isFalse);
    });

    testClient('Escape outside a modal dialog still closes it', (tester) async {
      final c = DialogController<void, void>(initialOpen: true);
      tester.pumpComponent(_plain(c));
      await pumpEventQueue();
      expect(_key(web.document.body!, 'Escape').defaultPrevented, isTrue);
      await pumpEventQueue();
      expect(c.isOpen, isFalse);
    });
  });

  group('dialog-select-initial-text', () {
    testClient('opening on a filled text field selects its text', (
      tester,
    ) async {
      final c = DialogController<void, void>(initialOpen: true);
      tester.pumpComponent(
        SdkDialog<void, void>(
          id: 'd',
          title: 'Rename',
          controller: c,
          content: (_) => input(
            id: 'name',
            attributes: {'aria-label': 'Name', 'value': 'Spam filter'},
          ),
        ),
      );
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final field = _el('name') as web.HTMLInputElement;
      expect(web.document.activeElement, field);
      expect([field.selectionStart, field.selectionEnd], [0, 11]);
    });

    testClient('a filled field whose popup is open keeps what was typed', (
      tester,
    ) async {
      final c = DialogController<void, void>(initialOpen: true);
      tester.pumpComponent(
        SdkDialog<void, void>(
          id: 'd',
          title: 'Find',
          controller: c,
          content: (_) => input(
            id: 'country',
            attributes: {
              'role': 'combobox',
              'aria-expanded': 'true',
              'aria-label': 'Country',
              'value': 'den',
            },
          ),
        ),
      );
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final field = _el('country') as web.HTMLInputElement;
      expect(web.document.activeElement, field);
      expect(field.selectionStart, field.selectionEnd);
    });
  });

  group('focus-trap', () {
    Component radio(String label, {String name = 'speed'}) =>
        input(attributes: {'type': 'radio', 'name': name, 'aria-label': label});
    Component rename(DialogController<void, void> c, List<Component> body) =>
        div([
          input(
            attributes: {
              'type': 'radio',
              'name': 'speed',
              'aria-label': 'Page speed',
              'inert': '',
            },
          ),
          SdkDialog<void, void>(
            id: 'rename',
            title: 'Rename',
            trigger: 'Rename',
            defaultParts: false,
            controller: c,
            content: (_) => div([
              h2(id: 'rename-title', [Component.text('Rename')]),
              button(id: 'close', [Component.text('Close')]),
              ...body,
            ]),
          ),
        ]);
    web.HTMLInputElement pageSpeed() =>
        web.document.querySelector('[aria-label="Page speed"]')!
            as web.HTMLInputElement;
    web.HTMLElement labelled(String label) =>
        web.document.querySelector('[aria-label="$label"]')! as web.HTMLElement;

    testClient(
      'Tab steps onto a radio group in a dialog whose checked radio is behind it, in every engine',
      (tester) async {
        final c = DialogController<void, void>();
        tester.pumpComponent(rename(c, [radio('Standard'), radio('Express')]));
        await pumpEventQueue();
        pageSpeed().checked = true;
        _el('rename-trigger').click();
        await pumpEventQueue();
        final close = _el('close')..focus();
        expect(_key(close, 'Tab').defaultPrevented, isTrue);
        expect(
          web.document.activeElement?.getAttribute('aria-label'),
          'Standard',
        );
      },
    );

    testClient(
      'Tab leaves a radio group in a dialog the way the browser does',
      (tester) async {
        final c = DialogController<void, void>();
        tester.pumpComponent(
          rename(c, [
            radio('Standard'),
            radio('Express'),
            radio('Small', name: 'size'),
            radio('Large', name: 'size'),
            button([Component.text('Save')]),
          ]),
        );
        await pumpEventQueue();
        pageSpeed().checked = true;
        _el('rename-trigger').click();
        await pumpEventQueue();
        for (final label in ['Standard', 'Small']) {
          final field = labelled(label)..focus();
          expect(_key(field, 'Tab').defaultPrevented, isFalse, reason: label);
        }
      },
    );
  });
}
