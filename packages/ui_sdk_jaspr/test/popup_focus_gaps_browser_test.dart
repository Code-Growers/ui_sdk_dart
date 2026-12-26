@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

Future<void> settle([int frames = 6]) async {
  for (var i = 0; i < frames; i++) {
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }
}

web.HTMLElement el(String id) =>
    web.document.getElementById(id) as web.HTMLElement;

void pointer(
  web.EventTarget target,
  String type, {
  String kind = 'mouse',
  bool bubbles = true,
}) => target.dispatchEvent(
  web.PointerEvent(
    type,
    web.PointerEventInit(bubbles: bubbles, pointerType: kind, button: 0),
  ),
);

void escape(web.EventTarget target) => target.dispatchEvent(
  web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
  ),
);

void main() {
  group('sheet focus', () {
    // Port of upstream's sheet-press-focus and focused scroll area fixes.
    Future<web.HTMLElement> open(WidgetTesterLike tester) async {
      final c = DrawerController<void, void>(
        points: const [DrawerSnap.pixels(300)],
      );
      tester(
        SdkDrawer<void, void>(
          id: 'sheet',
          title: 'Files',
          controller: c,
          driver: DrawerDriver.scrollSnap,
          handle: false,
          defaultParts: false,
          content: (_) => div(
            id: 'outer',
            attributes: {'style': 'height:280px;overflow-y:auto'},
            [
              button(id: 'first', [.text('First')]),
              div(attributes: {'style': 'height:240px'}, []),
              button(
                id: 'low',
                attributes: {'style': 'display:block;height:40px'},
                [.text('Low')],
              ),
              div(
                id: 'inner',
                attributes: {
                  'tabindex': '0',
                  'style': 'height:100px;overflow-y:auto',
                },
                [
                  div(attributes: {'style': 'height:600px'}, []),
                ],
              ),
              div(attributes: {'style': 'height:600px'}, []),
            ],
          ),
        ),
      );
      c.open();
      await settle();
      el('outer').scrollTop = 0;
      await settle();
      return el('outer');
    }

    testClient('a mouse press that focuses a control leaves the sheet still', (
      tester,
    ) async {
      final area = await open(tester.pumpComponent);
      pointer(el('low'), 'pointerdown');
      el('low').focus(web.FocusOptions(preventScroll: true));
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(area.scrollTop, 0);
      // Focus from the keyboard still reveals the control.
      el('first').focus(web.FocusOptions(preventScroll: true));
      await settle();
      el('low').focus(web.FocusOptions(preventScroll: true));
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(area.scrollTop, greaterThan(0));
    });

    // Port of upstream's drawer spec for a tap on a focusable block.
    testClient('a tap that focuses what it lands on leaves the sheet still', (
      tester,
    ) async {
      final area = await open(tester.pumpComponent);
      pointer(el('low'), 'pointerdown', kind: 'touch');
      pointer(el('low'), 'pointerup', kind: 'touch');
      // A touch moves focus some time after the finger lifts.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      el('low').focus(web.FocusOptions(preventScroll: true));
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(area.scrollTop, 0);
      // A key press ends that, so focus reveals the control again.
      el('low').blur();
      el('low').dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Tab', bubbles: true),
        ),
      );
      el('low').focus(web.FocusOptions(preventScroll: true));
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(area.scrollTop, greaterThan(0));
    });

    testClient('a focused scroll area is revealed without scrolling itself', (
      tester,
    ) async {
      final area = await open(tester.pumpComponent);
      el('inner').scrollTop = 200;
      await settle();
      el('inner').focus(web.FocusOptions(preventScroll: true));
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(el('inner').scrollTop, 200);
      expect(area.scrollTop, greaterThan(0));
    });
  });

  group('scroll-snap sheet', () {
    late DrawerController<void, void> c;
    late int attempts;
    Future<web.HTMLElement> open(
      void Function(Component) pump, {
      required bool dismissible,
    }) async {
      attempts = 0;
      c = DrawerController<void, void>(
        dismissible: dismissible,
        points: const [DrawerSnap.pixels(150), DrawerSnap.pixels(300)],
        onDismissAttempt: (_) => attempts++,
      );
      pump(
        SdkDrawer<void, void>(
          id: 'sheet',
          title: 'Files',
          controller: c,
          driver: DrawerDriver.scrollSnap,
          handle: false,
          defaultParts: false,
          content: (_) => div([.text('Body')]),
        ),
      );
      c.open();
      await settle();
      return web.document.querySelector('[data-slot=drawer-viewport]')!
          as web.HTMLElement;
    }

    // A finger holds the scroll where it is, unlike a scripted scroll.
    void holdSnapping() {
      final style = web.document.createElement('style');
      style.textContent =
          '[data-slot=drawer-viewport]{scroll-snap-type:none!important}';
      web.document.head!.appendChild(style);
      addTearDown(() => style.remove());
    }

    void touch(web.HTMLElement host, String type) =>
        host.dispatchEvent(web.TouchEvent(type));

    // Upstream's sheet-refused-swipe-room.test.ts.
    testClient("a sheet that can't be dismissed gives below its snap point", (
      tester,
    ) async {
      final host = await open(tester.pumpComponent, dismissible: false);
      expect(host.scrollTop, closeTo(24, 1));
      touch(host, 'touchstart');
      touch(host, 'touchend');
      expect(attempts, 0, reason: 'It rests where it was.');
      holdSnapping();
      touch(host, 'touchstart');
      touch(host, 'touchmove');
      host.scrollTop = 0;
      await settle(2);
      touch(host, 'touchend');
      expect(attempts, 1);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(c.isOpen, isTrue);
      expect(host.scrollTop, closeTo(24, 1));
    });

    // Port of a sheet-programmatic-scroll.test.ts case.
    testClient(
      'a scroll from code while the sheet opens, like iOS Safari\'s when the keyboard leaves, is put back',
      (tester) async {
        final host = await open(tester.pumpComponent, dismissible: true);
        final rest = host.scrollTop;
        expect(rest, greaterThan(100));
        c.close();
        await settle();
        c.open();
        await settle(1);
        host.scrollTop = 0;
        await Future<void>.delayed(const Duration(milliseconds: 400));
        expect(c.isOpen, isTrue);
        expect(host.scrollTop, closeTo(rest, 1));
      },
    );

    // Upstream's sheet-overscroll-rest.test.ts.
    testClient('a sheet left past its largest snap point goes back to it', (
      tester,
    ) async {
      final host = await open(tester.pumpComponent, dismissible: true);
      // iOS Safari doesn't snap back out of that room by itself.
      holdSnapping();
      touch(host, 'touchstart');
      touch(host, 'touchmove');
      host.scrollTop = 324;
      await settle(2);
      expect(host.scrollTop, closeTo(324, 1));
      touch(host, 'touchend');
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(host.scrollTop, closeTo(300, 1));
      expect(c.extent, 300);
    });
  });

  // Upstream's dialog-covered-close-focus.test.tsx.
  for (final modal in [true, false]) {
    testClient(
      'a dialog the owner closes keeps focus in one opened over it (modal: $modal)',
      (tester) async {
        final form = DialogController<void, void>(controlledOpen: false);
        final confirm = DialogController<void, void>(controlledOpen: false);
        tester.pumpComponent(
          div([
            button(id: 'page', [.text('Page')]),
            SdkDialog<void, void>(
              id: 'form',
              title: 'Form',
              controller: form,
              persistentElements: modal ? const [] : const ['#confirm'],
              content: (_) => button(id: 'send', [.text('Send')]),
            ),
            SdkDialog<void, void>(
              id: 'confirm',
              title: 'Confirm',
              modal: modal,
              controller: confirm,
              content: (_) => input(id: 'code'),
            ),
          ]),
        );
        await settle();
        el('page').focus();
        form.syncOpen(true);
        await settle();
        el('send').focus();
        confirm.syncOpen(true);
        await settle();
        el('code').focus();
        expect(web.document.activeElement?.id, 'code');
        form.syncOpen(false);
        await settle();
        expect(web.document.activeElement?.id, 'code');
        confirm.syncOpen(false);
        await settle();
      },
    );
  }

  testClient(
    'a dialog the owner closes leaves focus in a menu opened over it',
    (tester) async {
      final form = DialogController<void, void>(controlledOpen: false);
      final menu = SdkMenuController(const [
        MenuEntry('one', 'One'),
        MenuEntry('two', 'Two'),
      ]);
      tester.pumpComponent(
        div([
          button(id: 'page', [.text('Page')]),
          SdkDialog<void, void>(
            id: 'form',
            title: 'Form',
            controller: form,
            persistentElements: const ['[data-slot=menu-content]'],
            content: (_) => button(id: 'send', [.text('Send')]),
          ),
          SdkMenu(
            id: 'more',
            label: 'More',
            controller: menu,
            keepMounted: true,
          ),
        ]),
      );
      await settle();
      el('page').focus();
      form.syncOpen(true);
      await settle();
      el('send').focus();
      menu.setOpen(true);
      await settle();
      bool inMenu() =>
          web.document.activeElement?.closest('[data-slot=menu-content]') !=
          null;
      expect(inMenu(), isTrue);
      form.syncOpen(false);
      await settle();
      expect(menu.open, isTrue);
      expect(inMenu(), isTrue);
      menu.setOpen(false);
      await settle();
    },
  );

  // Upstream's fix for open-on-hover popovers (#81e9b5f3): the tap's press
  // moves the popover, and its pointerenter doesn't first.
  testClient('a tap moves an open-on-hover popover to another trigger', (
    tester,
  ) async {
    final c = PopoverController<String, void>(
      openOnHover: true,
      delay: Duration.zero,
    );
    tester.pumpComponent(
      div([
        SdkPopover<String, void>(
          id: 'p',
          label: 'Preview',
          trigger: 'One',
          payload: 'one',
          controller: c,
          content: (value) => span([.text(value ?? '')]),
        ),
        SdkPopoverTrigger<String, void>(
          id: 'two',
          popoverId: 'p',
          controller: c,
          payload: 'two',
          child: .text('Two'),
        ),
      ]),
    );
    await settle();
    c.open(payload: 'one', reason: PopupReason.triggerHover);
    await settle();
    pointer(el('two'), 'pointerenter', kind: 'touch', bubbles: false);
    pointer(el('two'), 'pointerdown', kind: 'touch');
    pointer(el('two'), 'pointerup', kind: 'touch');
    el('two').click();
    await settle();
    expect(c.isOpen, isTrue);
    expect(c.payload, 'two');
    c.close();
  });

  testClient('an open popover follows a new anchor element at once', (
    tester,
  ) async {
    final c = PopoverController<void, void>();
    var anchor = 'left';
    late void Function(void Function()) update;
    tester.pumpComponent(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          Component at(String id, int x) => div(
            id: id,
            attributes: {
              'style':
                  'position:fixed;top:40px;left:${x}px;width:20px;height:20px',
            },
            [],
          );
          return div([
            at('left', 100),
            at('right', 400),
            SdkPopover<void, void>(
              id: 'p',
              label: 'Preview',
              trigger: 'Open',
              controller: c,
              anchorElement: () => el(anchor),
              content: (_) => span([.text('Hi')]),
            ),
          ]);
        },
      ),
    );
    c.open();
    await settle();
    final before = el('p').getBoundingClientRect().left;
    update(() => anchor = 'right');
    await settle(1);
    expect(el('p').getBoundingClientRect().left, closeTo(before + 300, 1));
    c.close();
  });

  testClient('a focused toast keeps its Escape from a page shortcut', (
    tester,
  ) async {
    var calls = 0;
    final registry = SdkShortcutRegistry()
      ..register(ShortcutBinding('Escape', () => calls++));
    final toaster = Toaster();
    final kept = toaster.show('Kept', persistent: true, dismissible: false);
    final gone = toaster.show('Gone', persistent: true);
    tester.pumpComponent(
      SdkShortcutHost(
        registry: registry,
        child: SdkToastRegion(id: 'toasts', toaster: toaster),
      ),
    );
    await settle();
    web.HTMLElement toast(String id) =>
        web.document.querySelector('[data-toast="$id"]') as web.HTMLElement;
    escape(toast(gone));
    expect(calls, 0);
    expect(toaster.entries.any((t) => t.id == gone), isFalse);
    await settle();
    escape(toast(kept));
    expect(calls, 1);
  });

  for (final kind in ['popover', 'dialog']) {
    testClient("a field doesn't take a control inside a $kind", (tester) async {
      final popover = PopoverController<void, void>();
      final dialog = DialogController<void, void>();
      final value = InputController();
      tester.pumpComponent(
        SdkField(
          id: 'message',
          label: 'Message',
          builder: (control) => div([
            control.input(value),
            if (kind == 'popover')
              SdkPopover<void, void>(
                id: 'p',
                label: 'Emoji',
                trigger: 'Add emoji',
                controller: popover,
                content: (_) => input(id: 'search'),
              )
            else
              SdkDialog<void, void>(
                id: 'p',
                title: 'Emoji',
                controller: dialog,
                content: (_) => input(id: 'search'),
              ),
          ]),
        ),
      );
      await settle();
      kind == 'popover' ? popover.open() : dialog.open();
      await settle();
      (el('message') as web.HTMLInputElement).dispatchEvent(
        web.Event('invalid', web.EventInit(cancelable: true)),
      );
      await settle();
      setComponentValidity(el('search') as web.HTMLInputElement, 'No emoji');
      await settle();
      expect(
        web.document.querySelector('[data-field]')!.textContent,
        isNot(contains('No emoji')),
      );
      kind == 'popover' ? popover.close() : dialog.close();
      await settle();
    });
  }
}

typedef WidgetTesterLike = void Function(Component);
