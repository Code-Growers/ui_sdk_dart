@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/part_styles.dart';
import 'package:ui_sdk_jaspr/testing.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

import 'focus_fixture.dart';

// Ports of upstream popups cases that sat under grouped parity rows:
// popup-presets, popup, popup-asleep, tooltip and create-popup.

@JS('Object.defineProperty')
external JSObject _define(JSObject obj, JSString key, JSObject descriptor);
@JS('Reflect.deleteProperty')
external bool _remove(JSObject obj, JSString key);

web.HTMLElement _el(String id) =>
    web.document.getElementById(id)! as web.HTMLElement;

Future<void> _settle() async {
  await pumpEventQueue();
  await Future<void>.delayed(const Duration(milliseconds: 20));
  await pumpEventQueue();
}

void _key(String key, {web.EventTarget? on, bool ctrl = false}) =>
    (on ?? web.document.activeElement ?? web.document.body!).dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(
          key: key,
          ctrlKey: ctrl,
          bubbles: true,
          cancelable: true,
        ),
      ),
    );

void _pointer(web.Element el, String type, [String pointerType = 'mouse']) =>
    el.dispatchEvent(
      web.PointerEvent(
        type,
        web.PointerEventInit(
          bubbles: type != 'pointerenter' && type != 'pointerleave',
          cancelable: true,
          pointerType: pointerType,
        ),
      ),
    );

/// Whether a popup part is in the page and shown.
bool _shown(String id) {
  final el = web.document.getElementById(id);
  if (el == null || !el.isConnected) return false;
  if (el.matches('[hidden],[data-closed]')) return false;
  return el.getBoundingClientRect().width > 0;
}

void main() {
  // popup-presets.test.ts
  testClient(
    "undoes the browser's popover styles, so an arrow outside it isn't clipped",
    (tester) async {
      final c = PopoverController<void, void>();
      tester.pumpComponent(
        SdkPopover<void, void>(
          id: 'own',
          label: 'Share',
          trigger: 'Share',
          controller: c,
          arrow: div(attributes: {'data-popup-arrow': ''}, []),
          content: (_) => button([.text('Copy link')]),
        ),
      );
      await pumpEventQueue();
      c.open();
      await _settle();
      final content = _el('own');
      expect(content.hasAttribute('popover'), isTrue);
      final css = web.window.getComputedStyle(content);
      expect(css.overflowX, 'visible');
      expect(css.overflowY, 'visible');
      expect(css.paddingTop, '0px');
      expect(css.borderTopWidth, '0px');
      final reset = web.document.head!.querySelector(
        'style[data-ui-sdk-popover-reset]',
      );
      expect(reset?.textContent, contains('[data-slot="popover-content"]'));
      expect(reset?.textContent, contains('overflow: visible'));
    },
  );

  // popup.test.ts: modal "pointer", a select's default
  testClient("pointer only consumes the outside press, like a menu's default", (
    tester,
  ) async {
    final c = SelectController(const [SelectOption('a', 'Alpha')]);
    var activations = 0;
    tester.pumpComponent(
      div([
        SdkSelect(
          id: 's',
          label: 'Letters',
          placeholder: 'Pick',
          controller: c,
          modality: PopupModality.pointer,
        ),
        button(id: 'background', onClick: () => activations++, [
          .text('Background'),
        ]),
      ]),
    );
    await pumpEventQueue();
    c.open();
    await _settle();
    final background = _el('background');
    // Not trapping focus, and not inert or scroll-locked: the page stays usable.
    expect(background.closest('[inert]'), isNull);
    expect(background.inert, isFalse);
    expect(
      web.window.getComputedStyle(web.document.documentElement!).overflowY,
      isNot('hidden'),
    );
    expect(web.document.querySelector(':modal'), isNull);
    // The outside press is consumed.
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
    expect(c.isOpen, isFalse);
    expect(activations, 0);
  });

  // popup.test.ts: touchOwner
  testClient(
    "on iOS, a one-finger drag that nothing under it can take is the page's, and stopped",
    (tester) async {
      final nav = web.window.navigator;
      _define(
        nav,
        'platform'.toJS,
        {'configurable': true, 'value': 'iPhone'}.jsify()! as JSObject,
      );
      addTearDown(() => _remove(nav, 'platform'.toJS));
      final c = DialogController<void, void>();
      tester.pumpComponent(
        SdkDialog<void, void>(
          id: 'd',
          title: 'Touch',
          controller: c,
          content: (_) => div([
            p(id: 'text', [.text('Some words to select')]),
            input(id: 'slider', type: InputType.range),
            div(
              id: 'scroller',
              attributes: {'style': 'height:40px;overflow:auto'},
              [
                div(id: 'long', attributes: {'style': 'height:160px'}, []),
              ],
            ),
          ]),
        ),
      );
      c.open();
      await _settle();
      // Whether a drag's move was stopped, so the page doesn't scroll.
      bool stopped(String id, {int fingers = 1}) {
        web.Event touch(String type, int y) {
          final e = web.Event(
            type,
            web.EventInit(bubbles: true, cancelable: true, composed: true),
          );
          final point = {'clientX': 0, 'clientY': y}.jsify();
          e.setProperty(
            'touches'.toJS,
            JSObject()
              ..setProperty('length'.toJS, fingers.toJS)
              ..setProperty('item'.toJS, ((int i) => point).toJS),
          );
          return e;
        }

        _el(id).dispatchEvent(touch('touchstart', 0));
        final move = touch('touchmove', 30);
        _el(id).dispatchEvent(move);
        return move.defaultPrevented;
      }

      // One finger on nothing that scrolls: the page's, and stopped.
      expect(stopped('text'), isTrue);
      // Two fingers: the browser's pinch.
      expect(stopped('text', fingers: 2), isFalse);
      // A slider, a scroller: the element's.
      expect(stopped('slider'), isFalse);
      expect(stopped('long'), isFalse);
      // Selecting text: the element's.
      web.document.getSelection()!.selectAllChildren(_el('text'));
      expect(stopped('text'), isFalse);
      web.document.getSelection()!.removeAllRanges();
      expect(stopped('text'), isTrue);
      // Zoomed in: the browser's, to pan.
      final viewport = web.window.visualViewport;
      if (viewport != null) {
        _define(
          viewport as JSObject,
          'scale'.toJS,
          {'configurable': true, 'value': 2}.jsify()! as JSObject,
        );
        addTearDown(() => _remove(viewport as JSObject, 'scale'.toJS));
        expect(stopped('text'), isFalse);
      }
      c.close();
    },
  );

  // popup-asleep.test.ts: what a closed popup renders, and what opens it.
  group('popup-asleep', () {
    testClient('popover renders its trigger and wakes on press or shortcut', (
      tester,
    ) async {
      final c = PopoverController<void, void>();
      tester.pumpComponent(
        SdkPopover<void, void>(
          id: 'pop',
          label: 'Info',
          trigger: 'Info',
          // `ctrl` so the press is the same on every platform.
          triggerShortcut: 'ctrl+i',
          controller: c,
          content: (_) => .text('Details'),
        ),
      );
      await pumpEventQueue();
      final trigger = _el('pop-trigger');
      expect(trigger.getAttribute('aria-haspopup'), 'dialog');
      expect(trigger.getAttribute('aria-expanded'), 'false');
      expect(_shown('pop'), isFalse);
      _key('i', on: web.document, ctrl: true);
      await _settle();
      expect(c.isOpen, isTrue);
      c.close();
      await _settle();
      trigger.click();
      await _settle();
      expect(c.isOpen, isTrue);
    });

    testClient('hover-card renders its trigger and wakes on pointer enter', (
      tester,
    ) async {
      final c = HoverCardController<void>(delay: Duration.zero);
      tester.pumpComponent(
        SdkHoverCard<void>(
          id: 'card',
          trigger: 'Profile',
          href: '/profile',
          controller: c,
          content: (_) => .text('Ada'),
        ),
      );
      await pumpEventQueue();
      final trigger = _el('card-trigger');
      expect(trigger.hasAttribute('data-closed'), isTrue);
      expect(_shown('card'), isFalse);
      _pointer(trigger, 'pointerenter');
      await _settle();
      expect(c.isOpen, isTrue);
    });

    for (final kind in ['dialog', 'alert-dialog', 'drawer']) {
      final name = switch (kind) {
        'drawer' =>
          'drawer stays asleep across trigger, backdrop, viewport and content',
        _ => '$kind stays asleep across trigger, backdrop and content',
      };
      testClient(name, (tester) async {
        final dialog = DialogController<void, void>(
          alert: kind == 'alert-dialog',
        );
        final drawer = DrawerController<void, void>();
        tester.pumpComponent(
          kind == 'drawer'
              ? SdkDrawer<void, void>(
                  id: 'p',
                  title: 'Sheet',
                  trigger: 'Sheet',
                  controller: drawer,
                  content: (_) => .text('Body'),
                )
              : SdkDialog<void, void>(
                  id: 'p',
                  title: 'Open',
                  trigger: 'Open',
                  controller: dialog,
                  content: (_) => .text('Body'),
                ),
        );
        await pumpEventQueue();
        final trigger = _el('p-trigger');
        expect(trigger.getAttribute('aria-haspopup'), 'dialog');
        expect(_shown('p'), isFalse);
        for (final slot in ['backdrop', 'viewport']) {
          final part = web.document.querySelector('[data-slot\$="-$slot"]');
          expect(
            part == null || part.getBoundingClientRect().width == 0,
            isTrue,
            reason: slot,
          );
        }
        trigger.click();
        await _settle();
        expect(kind == 'drawer' ? drawer.isOpen : dialog.isOpen, isTrue);
      });
    }

    testClient(
      'hovering or focusing a closed dialog, alert-dialog, drawer, click popover or standalone menu keeps it asleep',
      (tester) async {
        final dialog = DialogController<void, void>(),
            alert = DialogController<void, void>(alert: true),
            drawer = DrawerController<void, void>(),
            pop = PopoverController<void, void>(),
            menu = SdkMenuController(const [MenuEntry('copy', 'Copy')]);
        tester.pumpComponent(
          div([
            SdkDialog<void, void>(
              id: 'dlg',
              title: 'Open',
              trigger: 'Open',
              controller: dialog,
              content: (_) => .text('Body'),
            ),
            SdkDialog<void, void>(
              id: 'alert',
              title: 'Delete',
              trigger: 'Delete',
              controller: alert,
              content: (_) => .text('Body'),
            ),
            SdkDrawer<void, void>(
              id: 'drw',
              title: 'Sheet',
              trigger: 'Sheet',
              controller: drawer,
              content: (_) => .text('Body'),
            ),
            SdkPopover<void, void>(
              id: 'pop',
              label: 'Info',
              trigger: 'Info',
              controller: pop,
              content: (_) => .text('Body'),
            ),
            SdkMenu(id: 'menu', label: 'Actions', controller: menu),
          ]),
        );
        await pumpEventQueue();
        for (final id in ['dlg', 'alert', 'drw', 'pop', 'menu']) {
          final trigger = _el('$id-trigger');
          _pointer(trigger, 'pointerenter');
          _pointer(trigger, 'pointermove');
          _pointer(trigger, 'pointerleave');
          focusOn(trigger);
          blurFrom(trigger);
        }
        await Future<void>.delayed(const Duration(milliseconds: 700));
        await pumpEventQueue();
        expect(dialog.isOpen, isFalse);
        expect(alert.isOpen, isFalse);
        expect(drawer.isOpen, isFalse);
        expect(pop.isOpen, isFalse);
        expect(menu.open, isFalse);
      },
    );

    testClient(
      'closed collapsible stays asleep until pressed or its panel mounts',
      (tester) async {
        final c = CollapsibleController(), kept = CollapsibleController();
        tester.pumpComponent(
          div([
            SdkCollapsible(
              id: 'col',
              controller: c,
              trigger: .text('Toggle'),
              content: .text('Panel'),
            ),
            SdkCollapsible(
              id: 'kept',
              controller: kept,
              keepMounted: true,
              trigger: .text('Toggle kept'),
              content: .text('Kept panel'),
            ),
          ]),
        );
        await pumpEventQueue();
        final triggers = web.document.querySelectorAll('[aria-expanded]');
        final trigger = triggers.item(0)! as web.HTMLElement;
        expect(trigger.getAttribute('aria-expanded'), 'false');
        expect(web.document.body!.textContent, isNot(contains('Panel ')));
        expect(
          web.document.body!.textContent!.contains('Kept panel'),
          isTrue,
          reason: 'a kept panel is in the page while closed',
        );
        expect(kept.isOpen, isFalse);
        trigger.click();
        await _settle();
        expect(c.isOpen, isTrue);
        expect(trigger.getAttribute('aria-expanded'), 'true');
      },
    );
  });

  // tooltip.test.ts
  testClient(
    'leaving before the delay drops the open, and touch never counts',
    (tester) async {
      final tip = TooltipController<void>(
        delay: const Duration(milliseconds: 100),
      );
      tester.pumpComponent(
        SdkTooltip<void>(
          id: 'tip',
          trigger: 'Save',
          message: 'Save the file',
          controller: tip,
        ),
      );
      await pumpEventQueue();
      final trigger = _el('tip-trigger');
      _pointer(trigger, 'pointerenter');
      _pointer(trigger, 'pointerleave');
      _pointer(trigger, 'pointerenter', 'touch');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await pumpEventQueue();
      expect(tip.isOpen, isFalse);
    },
  );

  testClient(
    "the trigger carries open attributes and no popup ARIA, since it's a link",
    (tester) async {
      tester.pumpComponent(
        SdkHoverCard<void>(
          id: 'h',
          trigger: 'Ada',
          href: '/ada',
          controller: HoverCardController<void>(initialOpen: true),
          content: (_) => .text('Wrote the first program.'),
        ),
      );
      await _settle();
      final trigger = _el('h-trigger');
      expect(trigger.tagName, 'A');
      expect(trigger.hasAttribute('data-open'), isTrue);
      expect(trigger.hasAttribute('aria-haspopup'), isFalse);
      expect(trigger.hasAttribute('aria-expanded'), isFalse);
    },
  );

  // create-popup.test.ts: a link preview on the hoverCard preset
  group('a link preview on the hoverCard preset', () {
    late HoverCardController<void> c;
    late List<PopupReason> reasons;
    Future<void> preview(ClientTester tester) async {
      reasons = [];
      c = HoverCardController<void>(
        delay: Duration.zero,
        onOpenChange: (change) => reasons.add(change.reason),
      );
      tester.pumpComponent(
        div([
          button(id: 'before', [.text('Before')]),
          SdkHoverCard<void>(
            id: 'p',
            trigger: 'Popups',
            href: '/popups',
            controller: c,
            content: (_) => a(href: '/popups', [.text('Read more')]),
          ),
          button(id: 'after', [.text('After')]),
        ]),
      );
      await pumpEventQueue();
    }

    // The card opens only on a visible focus, which a page without focus,
    // like Firefox's headless runner, never shows.
    bool skipWithoutFocus() {
      if (web.document.hasFocus()) return false;
      markTestSkipped('The page has no focus, so no focus is visible.');
      return true;
    }

    testClient(
      'opens when keyboard focus reaches a link, without taking focus',
      (tester) async {
        await preview(tester);
        final trigger = _el('p-trigger');
        focusOn(trigger);
        await _settle();
        if (skipWithoutFocus()) return;
        expect(c.isOpen, isTrue);
        expect(web.document.activeElement, trigger);
        expect(reasons, [PopupReason.triggerFocus]);
      },
    );

    testClient('Escape on one the pointer opened leaves focus on what had it', (
      tester,
    ) async {
      await preview(tester);
      final before = _el('before');
      focusOn(before);
      _pointer(_el('p-trigger'), 'pointerenter');
      await _settle();
      expect(c.isOpen, isTrue);
      _key('Escape');
      await _settle();
      expect(c.isOpen, isFalse);
      expect(web.document.activeElement, before);
    });

    testClient(
      'Tab from the link moves into the preview, and leaving it closes it',
      (tester) async {
        await preview(tester);
        final trigger = _el('p-trigger');
        focusOn(trigger);
        await _settle();
        if (skipWithoutFocus()) return;
        expect(c.isOpen, isTrue);
        _key('Tab', on: trigger);
        await _settle();
        expect(_el('p').contains(web.document.activeElement), isTrue);
        focusOn(_el('after'));
        await _settle();
        expect(c.isOpen, isFalse);
        expect(reasons, [PopupReason.triggerFocus, PopupReason.focusOut]);
      },
    );
  });

  // create-popup.test.ts: a popover on the popover preset
  testClient('a modal one passes the dialog pattern', (tester) async {
    tester.pumpComponent(
      div(id: 'root', [
        SdkPopover<void, void>(
          id: 'share',
          label: 'Share',
          title: 'Share',
          trigger: 'Share',
          showClose: true,
          modal: true,
          controller: PopoverController<void, void>(),
          content: (_) => button([.text('Copy link')]),
        ),
        button([.text('After')]),
      ]),
    );
    await pumpEventQueue();
    await clickElement(_el('share-trigger'));
    await _settle();
    expect(_el('share').getAttribute('aria-modal'), 'true');
    await checkPattern(_el('root'), 'dialog');
  });

  // tooltip-escape-handled.test.ts, for each way to write a trigger
  for (final kind in ['built-in', 'separate', 'external']) {
    testClient(
      "a $kind trigger's ancestors hear the Escape that closes a tooltip as handled",
      (tester) async {
        final c = TooltipController<void>();
        tester.pumpComponent(
          div(id: 'around', [
            if (kind == 'external') button(id: 'save', [.text('Save')]),
            if (kind == 'separate')
              SdkPopoverTrigger<void, String>(
                id: 'save',
                popoverId: 'tip',
                controller: c,
                child: .text('Save'),
              ),
            SdkTooltip<void>(
              id: 'tip',
              trigger: 'Save',
              externalTrigger: kind == 'external' ? 'save' : null,
              message: 'Saves the draft',
              controller: c,
            ),
          ]),
        );
        await pumpEventQueue();
        final trigger = _el(kind == 'built-in' ? 'tip-trigger' : 'save');
        final seen = <bool>[];
        _el('around').addEventListener(
          'keydown',
          ((web.Event event) => seen.add(event.defaultPrevented)).toJS,
        );
        _key('Escape', on: trigger);
        expect(seen, [false]);
        c.focusFrom(trigger.id);
        await _settle();
        _key('Escape', on: trigger);
        expect(seen, [false, true]);
        expect(c.isOpen, isFalse);
        await _settle();
        _key('Escape', on: trigger);
        expect(seen, [false, true, false]);
      },
    );
  }

  testClient(
    'Escape on a date picker trigger closes its tooltip, then the calendar',
    (tester) async {
      final tip = TooltipController<void>();
      final date = DatePickerController();
      tester.pumpComponent(
        div([
          SdkDatePicker(id: 'day', label: 'Day', controller: date),
          SdkTooltip<void>(
            id: 'tip',
            trigger: '',
            externalTrigger: 'day-trigger',
            message: 'Pick a day',
            controller: tip,
          ),
        ]),
      );
      await pumpEventQueue();
      date.setOpen(true);
      await _settle();
      tip.focusFrom('day-trigger');
      await _settle();
      _key('Escape', on: _el('day-trigger'));
      expect((tip.isOpen, date.isOpen), (false, true));
      await _settle();
      _key('Escape', on: _el('day-trigger'));
      expect(date.isOpen, isFalse);
    },
  );

  // shadow-root-styles.test.ts
  test(
    'a popup in a shadow root gets the hidden rule and the popover reset there',
    () {
      final host = web.document.createElement('div') as web.HTMLElement;
      web.document.body!.append(host);
      addTearDown(() => host.remove());
      final shadow = host.attachShadow(web.ShadowRootInit(mode: 'open'));
      final content = web.document.createElement('div') as web.HTMLElement
        ..setAttribute('data-slot', 'popover-content')
        ..setAttribute('popover', 'manual')
        ..setAttribute('hidden', '')
        ..style.display = 'block';
      shadow.append(content);
      ensureHiddenPartsStyle(content);
      ensurePopoverResetStyle(content);
      expect(web.window.getComputedStyle(content).display, 'none');
      content.removeAttribute('hidden');
      content.showPopover();
      final css = web.window.getComputedStyle(content);
      expect(css.overflowX, 'visible');
      expect(css.paddingTop, '0px');
      expect(css.borderTopWidth, '0px');
    },
  );
}
