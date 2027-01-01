@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream focus-return-disabled-trigger, focus-return-everywhere,
// initial-focus-fallback and mounted-open-focus.

const _kinds = [
  'popover',
  'dialog',
  'alert dialog',
  'drawer',
  'menu',
  'select',
  'date picker',
];

/// One popup of a kind, mounted between a Before and an After button.
class _Popup {
  _Popup(this.kind, {bool initialOpen = false, this.container})
    : dialog = DialogController<void, void>(
        alert: kind == 'alert dialog',
        initialOpen: initialOpen,
      ),
      drawer = DrawerController<void, void>(initialOpen: initialOpen),
      popover = PopoverController<void, void>(initialOpen: initialOpen),
      menu = SdkMenuController(const [
        MenuEntry('copy', 'Copy'),
      ], initialOpen: initialOpen),
      select = SelectController(const [
        SelectOption('apple', 'Apple'),
      ], initialOpen: initialOpen),
      date = DatePickerController(
        today: DateTime.utc(2026, 1, 1),
        initialOpen: initialOpen,
      );

  final String kind;
  final String? container;
  final DialogController<void, void> dialog;
  final DrawerController<void, void> drawer;
  final PopoverController<void, void> popover;
  final SdkMenuController menu;
  final SelectController select;
  final DatePickerController date;

  Component get component => switch (kind) {
    'popover' => SdkPopover<void, void>(
      id: 'p',
      container: container,
      label: 'Share',
      trigger: 'Share',
      controller: popover,
      initialFocusSelector: '#inside',
      content: (_) => button(id: 'inside', [.text('Copy link')]),
    ),
    'dialog' || 'alert dialog' => SdkDialog<void, void>(
      id: 'p',
      container: container,
      title: 'Rename',
      trigger: 'Rename',
      controller: dialog,
      content: (_) => button(id: 'inside', [.text('Save')]),
    ),
    'drawer' => SdkDrawer<void, void>(
      id: 'p',
      container: container,
      title: 'Filters',
      trigger: 'Filters',
      controller: drawer,
      content: (_) => button(id: 'inside', [.text('Apply')]),
    ),
    'menu' => SdkMenu(
      id: 'p',
      container: container,
      label: 'Actions',
      controller: menu,
    ),
    'select' => SdkSelect(
      id: 'p',
      label: 'Fruit',
      placeholder: 'Fruit',
      virtualFocus: false,
      controller: select,
    ),
    _ => SdkDatePicker(id: 'p', label: 'Pick a date', controller: date),
  };

  bool get isOpen => switch (kind) {
    'popover' => popover.isOpen,
    'dialog' || 'alert dialog' => dialog.isOpen,
    'drawer' => drawer.isOpen,
    'menu' => menu.open,
    'select' => select.isOpen,
    _ => date.isOpen,
  };

  void setOpen(bool open) {
    switch (kind) {
      case 'popover':
        open ? popover.open() : popover.close();
      case 'dialog' || 'alert dialog':
        open ? dialog.open() : dialog.close();
      case 'drawer':
        open ? drawer.open() : drawer.close();
      case 'menu':
        menu.setOpen(open);
      case 'select':
        open ? select.open() : select.dismiss();
      default:
        date.setOpen(open);
    }
  }
}

web.HTMLElement _el(String id) =>
    web.document.getElementById(id)! as web.HTMLElement;

web.HTMLElement get _trigger => _el('p-trigger');

void _escape() {
  final target = web.document.activeElement ?? web.document.body!;
  target.dispatchEvent(
    web.KeyboardEvent(
      'keydown',
      web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
    ),
  );
}

Future<void> _settle() async {
  await pumpEventQueue();
  await Future<void>.delayed(const Duration(milliseconds: 20));
  await pumpEventQueue();
}

/// Mounts [popup] between Before and After, plus an optional Elsewhere button
/// outside. With [later], the popup mounts when the returned callback runs.
void Function() _mount(
  ClientTester tester,
  _Popup popup, {
  bool later = false,
  List<Component> also = const [],
}) {
  var shown = !later;
  late void Function(void Function()) update;
  tester.pumpComponent(
    StatefulBuilder(
      builder: (_, setState) {
        update = setState;
        return div([
          button(id: 'elsewhere', [.text('Elsewhere')]),
          div(id: 'holder', attributes: {'tabindex': '0'}, []),
          div([
            button(id: 'before', [.text('Before')]),
            if (shown) popup.component,
            button(id: 'after', [.text('After')]),
          ]),
          ...also,
        ]);
      },
    ),
  );
  return () => update(() => shown = true);
}

Component _next(String id, DialogController<void, void> controller) =>
    SdkDialog<void, void>(
      id: id,
      title: id,
      controller: controller,
      content: (_) => button(id: '$id-inside', [.text('Close $id')]),
    );

void main() {
  // focus-return-disabled-trigger
  for (final kind in ['menu', 'popover', 'dialog']) {
    testClient(
      'closed by Escape after its trigger was disabled, focus goes to what follows the trigger ($kind)',
      (tester) async {
        final popup = _Popup(kind, container: '#portal');
        tester.pumpComponent(
          div([
            div(id: 'portal', []),
            button(id: 'before', [.text('Before')]),
            fieldset(id: 'group', [popup.component]),
            button(id: 'after', [.text('After')]),
          ]),
        );
        await pumpEventQueue();
        _trigger.focus();
        _trigger.click();
        await _settle();
        expect(popup.isOpen, isTrue);
        if (kind == 'popover') _el('inside').focus();
        (_el('group') as web.HTMLFieldSetElement).disabled = true;
        _escape();
        await _settle();
        expect(popup.isOpen, isFalse);
        expect(web.document.activeElement?.id, 'after');
      },
    );
  }

  // focus-return-everywhere
  for (final kind in _kinds) {
    testClient(
      'opened from code, closing gives focus back to what had it ($kind)',
      (tester) async {
        final popup = _Popup(kind);
        _mount(tester, popup);
        await pumpEventQueue();
        _el('before').focus();
        popup.setOpen(true);
        await _settle();
        expect(popup.isOpen, isTrue);
        if (web.document.activeElement?.id == 'before') {
          // A popup that leaves focus where it was still closes on Escape inside.
          (web.document.querySelector('#inside') as web.HTMLElement?)?.focus();
        }
        _escape();
        await _settle();
        expect(popup.isOpen, isFalse);
        expect(web.document.activeElement?.id, 'before');
      },
    );

    testClient(
      'open from the start, closing gives focus back to what had it ($kind)',
      (tester) async {
        final popup = _Popup(kind, initialOpen: true);
        final show = _mount(tester, popup, later: true);
        await pumpEventQueue();
        _el('elsewhere').focus();
        show();
        await _settle();
        expect(popup.isOpen, isTrue);
        popup.setOpen(false);
        await _settle();
        expect(web.document.activeElement?.id, 'elsewhere');
      },
    );

    for (final first in [false, true]) {
      testClient(
        'opened by a press that leaves focus elsewhere: gives focus to its trigger, after an open from the start: $first ($kind)',
        (tester) async {
          final popup = _Popup(kind, initialOpen: first);
          _mount(tester, popup);
          await _settle();
          if (first) {
            popup.setOpen(false);
            await _settle();
          }
          _el('before').focus();
          // Safari doesn't focus a button a mouse presses.
          _trigger.addEventListener(
            'mousedown',
            ((web.Event e) => e.preventDefault()).toJS,
          );
          _trigger.dispatchEvent(
            web.PointerEvent(
              'pointerdown',
              web.PointerEventInit(bubbles: true, pointerType: 'mouse'),
            ),
          );
          _trigger.dispatchEvent(
            web.MouseEvent(
              'mousedown',
              web.MouseEventInit(bubbles: true, cancelable: true),
            ),
          );
          _trigger.click();
          await _settle();
          expect(popup.isOpen, isTrue);
          if (web.document.activeElement?.id == 'before') {
            (web.document.querySelector('#inside') as web.HTMLElement?)
                ?.focus();
          }
          _escape();
          await _settle();
          expect(popup.isOpen, isFalse);
          expect(web.document.activeElement, _trigger);
        },
      );
    }

    testClient(
      'opened from code, its trigger takes focus when what had it loses its tabindex ($kind)',
      (tester) async {
        final popup = _Popup(kind);
        final next = DialogController<void, void>();
        _mount(tester, popup, also: [_next('next', next)]);
        await pumpEventQueue();
        final holder = _el('holder')..focus();
        expect(web.document.activeElement, holder);
        popup.setOpen(true);
        await _settle();
        final content = web.document.querySelector('#p[data-open], #p-content');
        final inside =
            web.document.querySelector('#inside') as web.HTMLElement?;
        if (inside != null &&
            content?.contains(web.document.activeElement) != true) {
          inside.focus();
        }
        holder.removeAttribute('tabindex');
        next.open();
        await _settle();
        popup.setOpen(false);
        await _settle();
        _escape();
        await _settle();
        expect(next.isOpen, isFalse);
        expect(web.document.activeElement, _trigger);
      },
    );
  }

  testClient(
    'a popup its trigger opened still gives focus back to the trigger after an earlier open from the start',
    (tester) async {
      final popup = _Popup('dialog', initialOpen: true);
      final show = _mount(tester, popup, later: true);
      await pumpEventQueue();
      _el('elsewhere').focus();
      show();
      await _settle();
      popup.setOpen(false);
      await _settle();
      _trigger.click();
      await _settle();
      _escape();
      await _settle();
      expect(web.document.activeElement, _trigger);
    },
  );

  for (final how in ['from the start', 'from code']) {
    testClient(
      'a dialog opened $how and reopened from the dialog it opened still closes',
      (tester) async {
        final popup = _Popup('dialog', initialOpen: how == 'from the start');
        final next = DialogController<void, void>();
        final show = _mount(
          tester,
          popup,
          later: true,
          also: [_next('next', next)],
        );
        await pumpEventQueue();
        _el('elsewhere').focus();
        show();
        if (how == 'from code') popup.setOpen(true);
        await _settle();
        next.open();
        await _settle();
        popup.setOpen(false);
        await _settle();
        popup.setOpen(true);
        await _settle();
        popup.setOpen(false);
        await _settle();
        _escape();
        await _settle();
        expect(next.isOpen, isFalse);
        expect(popup.isOpen, isFalse);
        expect(web.document.activeElement, isNot(web.document.body));
      },
    );
  }

  testClient(
    'the middle of three dialogs reopened from the last still closes',
    (tester) async {
      final popup = _Popup('dialog', initialOpen: true);
      final second = DialogController<void, void>();
      final third = DialogController<void, void>();
      final show = _mount(
        tester,
        popup,
        later: true,
        also: [_next('second', second), _next('third', third)],
      );
      await pumpEventQueue();
      _el('elsewhere').focus();
      show();
      await _settle();
      second.open();
      await _settle();
      third.open();
      await _settle();
      second.close();
      await _settle();
      second.open();
      await _settle();
      second.close();
      await _settle();
      third.close();
      await _settle();
      popup.setOpen(false);
      await _settle();
      expect(second.isOpen, isFalse);
      expect(_el('second').hasAttribute('open'), isFalse);
      expect(web.document.activeElement, _el('elsewhere'));
    },
  );

  // initial-focus-fallback
  for (final kind in ['dialog', 'popover']) {
    for (final (name, target) in [
      (
        'a disabled button',
        button(id: 'save', disabled: true, [.text('Save')]),
      ),
      ("an element that can't take focus", p(id: 'save', [.text('Saved')])),
    ]) {
      testClient(
        'an initialFocus that lands on $name focuses the content ($kind)',
        (tester) async {
          final dialog = DialogController<void, void>();
          final popover = PopoverController<void, void>();
          Component content(void _) => div([
            target,
            button([.text('Cancel')]),
          ]);
          tester.pumpComponent(
            kind == 'dialog'
                ? SdkDialog<void, void>(
                    id: 'p',
                    title: 'Rename',
                    trigger: 'Open',
                    controller: dialog,
                    initialFocusSelector: '#save',
                    content: content,
                  )
                : SdkPopover<void, void>(
                    id: 'p',
                    label: 'Rename',
                    trigger: 'Open',
                    controller: popover,
                    initialFocusSelector: '#save',
                    content: content,
                  ),
          );
          await pumpEventQueue();
          _trigger.focus();
          _trigger.dispatchEvent(
            web.KeyboardEvent(
              'keydown',
              web.KeyboardEventInit(
                key: 'Enter',
                bubbles: true,
                cancelable: true,
              ),
            ),
          );
          _trigger.click();
          await _settle();
          expect(kind == 'dialog' ? dialog.isOpen : popover.isOpen, isTrue);
          expect(web.document.activeElement, _el('p'));
        },
      );
    }
  }

  // mounted-open-focus
  testClient(
    'Escape returns focus to what had it when the dialog mounted open',
    (tester) async {
      final dialog = DialogController<void, void>(initialOpen: true);
      var shown = false;
      late void Function() show;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            show = () => setState(() => shown = true);
            return div([
              button(id: 'opener', [.text('Open')]),
              if (shown)
                SdkDialog<void, void>(
                  id: 'p',
                  title: 'Profile',
                  controller: dialog,
                  content: (_) => button(id: 'inside', [.text('Edit')]),
                ),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      _el('opener').focus();
      show();
      await _settle();
      expect(_el('p').contains(web.document.activeElement), isTrue);
      _escape();
      await _settle();
      expect(dialog.isOpen, isFalse);
      expect(web.document.activeElement?.id, 'opener');
    },
  );

  testClient(
    'focus on the page body when it mounted gives it nowhere to return to',
    (tester) async {
      final dialog = DialogController<void, void>(initialOpen: true);
      tester.pumpComponent(
        div([
          button(id: 'other', [.text('Other')]),
          SdkDialog<void, void>(
            id: 'p',
            title: 'Profile',
            controller: dialog,
            content: (_) => button(id: 'inside', [.text('Edit')]),
          ),
        ]),
      );
      await _settle();
      _escape();
      await _settle();
      expect(dialog.isOpen, isFalse);
      expect(web.document.activeElement, web.document.body);
    },
  );

  for (final order in [
    'with its focus inside',
    'after a framework removed its element',
  ]) {
    testClient(
      'a dialog removed from the page while open returns focus to what had it, $order',
      (tester) async {
        final dialog = DialogController<void, void>(initialOpen: true);
        var shown = false;
        late void Function(bool) setShown;
        tester.pumpComponent(
          StatefulBuilder(
            builder: (_, setState) {
              setShown = (value) => setState(() => shown = value);
              return div([
                button(id: 'opener', [.text('Open')]),
                if (shown)
                  SdkDialog<void, void>(
                    id: 'p',
                    title: 'Profile',
                    controller: dialog,
                    content: (_) => button(id: 'inside', [.text('Edit')]),
                  ),
              ]);
            },
          ),
        );
        await pumpEventQueue();
        _el('opener').focus();
        setShown(true);
        await _settle();
        expect(_el('p').contains(web.document.activeElement), isTrue);
        if (order != 'with its focus inside') _el('p').remove();
        setShown(false);
        await _settle();
        expect(web.document.activeElement?.id, 'opener');
      },
    );
  }

  testClient(
    'a dialog removed along with the menu that opened it leaves focus alone on the new page',
    (tester) async {
      final menu = SdkMenuController(const [MenuEntry('edit', 'Edit')]);
      final dialog = DialogController<void, void>(initialOpen: true);
      var page = true, shown = false;
      late void Function(void Function()) update;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return div([
              if (page)
                div([
                  SdkMenu(id: 'm', label: 'Actions', controller: menu),
                  if (shown)
                    SdkDialog<void, void>(
                      id: 'p',
                      title: 'Edit',
                      controller: dialog,
                      content: (_) => button(id: 'inside', [.text('Save')]),
                    ),
                ])
              else
                input(id: 'replacement'),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      _el('m-trigger').focus();
      _el('m-trigger').click();
      await _settle();
      expect(menu.open, isTrue);
      menu.setOpen(false, reason: MenuReason.item);
      update(() => shown = true);
      await _settle();
      expect(_el('p').contains(web.document.activeElement), isTrue);
      update(() => page = false);
      await _settle();
      expect(web.document.activeElement, web.document.body);
    },
  );

  // focus-return-everywhere: "$name opened without its trigger"
  for (final kind in _kinds) {
    for (final how in ['from the start', 'from code']) {
      testClient(
        'opened $how, it hands what had focus to the next dialog ($kind)',
        (tester) async {
          final popup = _Popup(kind, initialOpen: how == 'from the start');
          final next = DialogController<void, void>();
          final show = _mount(
            tester,
            popup,
            later: true,
            also: [_next('next', next)],
          );
          await pumpEventQueue();
          _el('elsewhere').focus();
          show();
          if (how == 'from code') popup.setOpen(true);
          await _settle();
          expect(popup.isOpen, isTrue);
          next.open();
          await _settle();
          popup.setOpen(false);
          await _settle();
          _escape();
          await _settle();
          expect(next.isOpen, isFalse);
          expect(web.document.activeElement, _el('elsewhere'));
        },
      );
    }
  }

  // drawer.spec.ts
  for (final kind in _kinds) {
    testClient(
      'closing returns focus to the button that opened it from code, though pressing it left focus on the page, as in Safari ($kind)',
      (tester) async {
        final popup = _Popup(kind);
        _mount(
          tester,
          popup,
          also: [
            button(
              id: 'open',
              events: {'click': (_) => popup.setOpen(true)},
              [
                span(id: 'label', [.text('Open')]),
              ],
            ),
          ],
        );
        await pumpEventQueue();
        void press() {
          (web.document.activeElement as web.HTMLElement?)?.blur();
          _el('label')
            ..dispatchEvent(
              web.PointerEvent(
                'pointerdown',
                web.PointerEventInit(bubbles: true, pointerType: 'mouse'),
              ),
            )
            ..click();
        }

        press();
        await _settle();
        expect(popup.isOpen, isTrue);
        popup.setOpen(false);
        await _settle();
        expect(web.document.activeElement?.id, 'open');

        // A key ends the press, so focus on the page has nowhere to go back to.
        press();
        await _settle();
        popup.setOpen(false);
        await _settle();
        _el('open').blur();
        web.document.body!.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: 'k', bubbles: true),
          ),
        );
        popup.setOpen(true);
        await _settle();
        popup.setOpen(false);
        await _settle();
        expect(web.document.activeElement?.id, isNot('open'));
      },
    );
  }
}
