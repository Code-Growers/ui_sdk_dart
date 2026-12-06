@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

web.HTMLElement _el(String id) =>
    web.document.getElementById(id) as web.HTMLElement;

web.PointerEvent _touch(
  String type, {
  String pointerType = 'touch',
  int clientY = 20,
}) => web.PointerEvent(
  type,
  web.PointerEventInit(
    pointerId: 1,
    pointerType: pointerType,
    isPrimary: true,
    button: 0,
    buttons: 1,
    clientX: 40,
    clientY: clientY,
    bubbles: true,
    cancelable: true,
  ),
);

void _key(web.EventTarget target, String key, {bool up = false}) =>
    target.dispatchEvent(
      web.KeyboardEvent(
        up ? 'keyup' : 'keydown',
        web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
      ),
    );

const _hold = Duration(milliseconds: 600);

void main() {
  // menu-long-press.test.ts
  group('menu-long-press', () {
    SdkMenuController view(ClientTester tester) {
      final c = SdkMenuController(const [MenuEntry('copy', 'Copy')]);
      tester.pumpComponent(
        SdkMenu(
          id: 'area',
          label: 'Actions',
          controller: c,
          contextTrigger: true,
        ),
      );
      return c;
    }

    testClient('a long press on a context area opens the menu by touch', (
      tester,
    ) async {
      final c = view(tester);
      await pumpEventQueue();
      _el('area-trigger').dispatchEvent(_touch('pointerdown'));
      await Future<void>.delayed(_hold);
      expect(c.open, isTrue);
      web.document.dispatchEvent(_touch('pointerup'));
      await pumpEventQueue();
      expect(c.open, isTrue);
    });

    testClient("a finger that moves off to scroll doesn't open the menu", (
      tester,
    ) async {
      final c = view(tester);
      await pumpEventQueue();
      _el('area-trigger').dispatchEvent(_touch('pointerdown'));
      web.document.dispatchEvent(_touch('pointermove', clientY: 60));
      await Future<void>.delayed(_hold);
      expect(c.open, isFalse);
    });

    testClient(
      'a mouse press held on a context area leaves it to right-click',
      (tester) async {
        final c = view(tester);
        await pumpEventQueue();
        _el('area-trigger')
            .dispatchEvent(_touch('pointerdown', pointerType: 'mouse'));
        await Future<void>.delayed(_hold);
        expect(c.open, isFalse);
        web.document.dispatchEvent(_touch('pointerup', pointerType: 'mouse'));
      },
    );
  });

  // menu-lifecycle.test.ts: closing a menu with focus in its submenu.
  group('menu-lifecycle', () {
    SdkMenuController tree(ClientTester tester) {
      final c = SdkMenuController(const [
        MenuEntry(
          'share',
          'Share',
          kind: MenuEntryKind.submenu,
          children: [MenuEntry('email', 'Email')],
        ),
      ]);
      tester.pumpComponent(
        div([
          SdkMenu(
            id: 'file',
            label: 'File',
            controller: c,
            container: '#elsewhere',
          ),
          div(id: 'elsewhere', []),
        ]),
      );
      return c;
    }

    testClient(
      'returns focus to its trigger when the submenu renders elsewhere',
      (tester) async {
        final c = tree(tester);
        await pumpEventQueue();
        c.setOpen(true);
        await pumpEventQueue();
        expect(c.enter('share'), isTrue);
        await pumpEventQueue();
        final email = _el('file-entry-email');
        // The submenu panel is portalled out of the menu's root.
        expect(_el('file').contains(email), isFalse);
        email.focus();
        expect(web.document.activeElement, email);
        c.setOpen(false);
        await pumpEventQueue();
        expect(c.path, isEmpty);
        expect(web.document.activeElement, _el('file-trigger'));
      },
    );

    testClient('returns focus to its trigger', (tester) async {
      final c = tree(tester);
      await pumpEventQueue();
      final trigger = _el('file-trigger')..focus();
      trigger.click();
      await pumpEventQueue();
      _el('file-entry-share').click();
      await pumpEventQueue();
      _el('file-entry-email').focus();
      expect(web.document.activeElement?.id, 'file-entry-email');
      c.setOpen(false);
      await pumpEventQueue();
      expect(c.path, isEmpty);
      expect(web.document.activeElement, trigger);
    });
  });

  // menu-trigger-element.test.ts
  group('menu-trigger-element', () {
    void render(ClientTester tester, SdkMenuController c, List<Component> t) {
      tester.pumpComponent(
        div([...t, SdkMenu(id: 'plan', label: 'Plan', controller: c)]),
      );
    }

    testClient('a trigger rendered as a span is a button people can tab to', (
      tester,
    ) async {
      final c = SdkMenuController(const [MenuEntry('upgrade', 'Upgrade')]);
      render(tester, c, [
        SdkMenuTrigger(
          id: 'pro',
          menuId: 'plan',
          controller: c,
          tag: 'span',
          child: const Component.text('Plan: Pro'),
        ),
      ]);
      await pumpEventQueue();
      final trigger = _el('pro');
      expect(trigger.tagName, 'SPAN');
      expect(trigger.getAttribute('role'), 'button');
      expect(trigger.getAttribute('tabindex'), '0');
      expect(trigger.hasAttribute('type'), isFalse);
      trigger.focus();
      _key(trigger, 'Enter');
      await pumpEventQueue();
      expect(c.open, isTrue);
      expect(c.activeTrigger, 'pro');
    });

    testClient('a disabled trigger rendered as a span leaves the tab order', (
      tester,
    ) async {
      final c = SdkMenuController(const [MenuEntry('upgrade', 'Upgrade')]);
      render(tester, c, [
        SdkMenuTrigger(
          id: 'pro',
          menuId: 'plan',
          controller: c,
          tag: 'span',
          disabled: true,
          child: const Component.text('Plan: Pro'),
        ),
      ]);
      await pumpEventQueue();
      final trigger = _el('pro');
      expect(trigger.getAttribute('aria-disabled'), 'true');
      expect(trigger.getAttribute('tabindex'), '-1');
      expect(trigger.hasAttribute('disabled'), isFalse);
      _key(trigger, 'Enter');
      await pumpEventQueue();
      expect(c.open, isFalse);
    });

    testClient('a native button and a link keep their own role and tab stop', (
      tester,
    ) async {
      final c = SdkMenuController(const [MenuEntry('upgrade', 'Upgrade')]);
      render(tester, c, [
        SdkMenuTrigger(
          id: 'actions',
          menuId: 'plan',
          controller: c,
          child: const Component.text('Actions'),
        ),
        SdkMenuTrigger(
          id: 'plans',
          menuId: 'plan',
          controller: c,
          tag: 'a',
          href: '/plans',
          child: const Component.text('Plans'),
        ),
      ]);
      await pumpEventQueue();
      final button = _el('actions'), link = _el('plans');
      expect(button.getAttribute('type'), 'button');
      expect(link.tagName, 'A');
      for (final trigger in [button, link, _el('plan-trigger')]) {
        expect(trigger.hasAttribute('role'), isFalse, reason: trigger.id);
        expect(trigger.hasAttribute('tabindex'), isFalse, reason: trigger.id);
      }
      expect(link.hasAttribute('type'), isFalse);
    });
  });

  // menubar.test.ts
  group('menubar', () {
    testClient('the root is a horizontal menubar by default', (tester) async {
      final file = SdkMenuController(const [MenuEntry('new', 'New')]);
      final edit = SdkMenuController(const [MenuEntry('copy', 'Copy')]);
      final view = SdkMenuController(const [MenuEntry('zoom', 'Zoom')]);
      final copy = SdkMenuController(const [MenuEntry('paste', 'Paste')]);
      tester.pumpComponent(
        div([
          SdkMenubar(
            id: 'h',
            label: 'Main',
            controller: MenubarController([
              MenubarEntry('file', 'File', file),
              MenubarEntry('edit', 'Edit', edit, disabled: true),
            ]),
          ),
          SdkMenubar(
            id: 'v',
            label: 'Side',
            controller: MenubarController(
              [
                MenubarEntry('view', 'View', view),
                MenubarEntry('copy', 'Copy', copy),
              ],
              vertical: true,
              disabled: true,
            ),
          ),
        ]),
      );
      await pumpEventQueue();
      final h = _el('h'), v = _el('v');
      expect(h.getAttribute('role'), 'menubar');
      expect(h.getAttribute('aria-orientation'), 'horizontal');
      expect(h.getAttribute('data-orientation'), 'horizontal');
      expect(h.hasAttribute('data-disabled'), isFalse);
      expect(h.hasAttribute('data-open'), isFalse);
      expect(_el('h-edit-trigger').hasAttribute('data-disabled'), isTrue);
      expect(v.getAttribute('aria-orientation'), 'vertical');
      expect(v.getAttribute('data-orientation'), 'vertical');
      expect(v.getAttribute('data-disabled'), '');
      file.setOpen(true);
      await pumpEventQueue();
      expect(h.getAttribute('data-open'), '');
      file.setOpen(false);
      await pumpEventQueue();
      expect(h.hasAttribute('data-open'), isFalse);
    });

    testClient(
      'in a vertical menubar, the arrow back toward it closes the menu and the other does nothing',
      (tester) async {
        final file = SdkMenuController(const [MenuEntry('new', 'New')]);
        final edit = SdkMenuController(const [MenuEntry('copy', 'Copy')]);
        tester.pumpComponent(
          SdkMenubar(
            id: 'bar',
            label: 'Main',
            controller: MenubarController([
              MenubarEntry('file', 'File', file),
              MenubarEntry('edit', 'Edit', edit),
            ], vertical: true),
          ),
        );
        await pumpEventQueue();
        final trigger = _el('bar-file-trigger')..focus();
        _key(trigger, 'ArrowRight');
        await pumpEventQueue();
        expect(file.open, isTrue);
        final item = web.document.activeElement!;
        expect(item.id, 'bar-file-entry-new');
        _key(item, 'ArrowRight');
        await pumpEventQueue();
        expect(file.open, isTrue);
        expect(edit.open, isFalse);
        _key(web.document.activeElement!, 'ArrowLeft');
        await pumpEventQueue();
        expect(file.open, isFalse);
        expect(edit.open, isFalse);
        expect(file.closeReason, MenuReason.escape);
        expect(web.document.activeElement, trigger);
      },
    );
  });

  // tab-stop.test.ts
  testClient('a region inside inert content keeps counting its controls', (
    tester,
  ) async {
    tester.pumpComponent(
      div(
        attributes: {'inert': ''},
        [
          SdkScrollArea(
            id: 'region',
            label: 'Region',
            controller: ScrollAreaController(),
            height: 100,
            content: div(
              attributes: {'style': 'height:300px'},
              [
                button([.text('Play')]),
              ],
            ),
          ),
        ],
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(_el('region-viewport').hasAttribute('tabindex'), isFalse);
  });

  // shortcuts.test.ts
  testClient(
    "a shortcut that belongs to a closed popup still in the page doesn't run",
    (tester) async {
      final ran = <String>[];
      final registry = SdkShortcutRegistry()
        ..register(ShortcutBinding('ctrl+k', () => ran.add('k')));
      late void Function(void Function()) update;
      var open = false;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return Component.element(
              tag: 'dialog',
              id: 'kept',
              attributes: {if (open) 'open': ''},
              children: [SdkShortcutHost(registry: registry)],
            );
          },
        ),
      );
      await pumpEventQueue();
      void press() => web.document.body!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 'k',
            ctrlKey: true,
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      expect(_el('kept').isConnected, isTrue);
      press();
      expect(ran, isEmpty);
      update(() => open = true);
      await pumpEventQueue();
      press();
      expect(ran, ['k']);
    },
  );

  // shortcut-escape-layer.test.ts
  testClient(
    'Escape goes to an open layer before a page shortcut that listened first',
    (tester) async {
      final ran = <String>[];
      final registry = SdkShortcutRegistry()
        ..register(ShortcutBinding('escape', () => ran.add('page')));
      final popover = PopoverController<void, void>();
      tester.pumpComponent(
        div([
          SdkShortcutHost(registry: registry),
          SdkPopover<void, void>(
            id: 'layer',
            label: 'Layer',
            trigger: 'Open',
            controller: popover,
            content: (_) => button(id: 'inside', [.text('Inside')]),
          ),
        ]),
      );
      await pumpEventQueue();
      popover.open();
      await pumpEventQueue();
      expect(popover.isOpen, isTrue);
      _key(web.document.activeElement ?? web.document.body!, 'Escape');
      await pumpEventQueue();
      expect(popover.isOpen, isFalse);
      expect(ran, isEmpty);
      _key(web.document.body!, 'Escape');
      await pumpEventQueue();
      expect(ran, ['page']);
    },
  );

  // shortcut-slot.test.ts: the client's platform.
  group('shortcut-slot', () {
    void setApple(bool apple) {
      final navigator = web.window.navigator as JSObject;
      if (apple) {
        _defineProperty(
          navigator,
          'platform',
          {'get': (() => 'MacIntel').toJS, 'configurable': true}.jsify()
              as JSObject,
        );
      } else {
        _deleteProperty(navigator, 'platform');
      }
    }

    tearDown(() => setApple(false));

    testClient("switches to the client's platform a microtask after it binds", (
      tester,
    ) async {
      setApple(true);
      final c = SdkMenuController(const [
        MenuEntry('search', 'Search', shortcut: 'mod+k'),
      ], controlledOpen: true);
      tester.pumpComponent(SdkMenu(id: 'm', label: 'Menu', controller: c));
      await pumpEventQueue();
      final keys = web.document.querySelector('[data-slot=menu-shortcut]')!;
      expect(keys.textContent, formatShortcut('mod+k', apple: true));
      expect(keys.getAttribute('aria-hidden'), 'true');
      expect(
        formatShortcut('mod+k', apple: true),
        isNot(formatShortcut('mod+k', apple: false)),
      );
    });

    testClient(
      'an empty element shows the keys itself, follows the platform, and clears them when it unbinds',
      (tester) async {
        setApple(true);
        late void Function(void Function()) update;
        var shown = true;
        tester.pumpComponent(
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return div(id: 'host', [
                if (shown) const SdkShortcutKeys('mod+k'),
              ]);
            },
          ),
        );
        await pumpEventQueue();
        final host = _el('host');
        final keys = host.querySelector('[data-slot=shortcut]')!;
        expect(keys.textContent, formatShortcut('mod+k', apple: true));
        expect(keys.getAttribute('aria-hidden'), 'true');
        update(() => shown = false);
        await pumpEventQueue();
        expect(host.textContent, '');
      },
    );

    for (final name in ['dialog', 'drawer', 'popover', 'tooltip']) {
      testClient("a $name's Shortcut part switches to the client's platform", (
        tester,
      ) async {
        setApple(true);
        const keys = SdkShortcutKeys('mod+s');
        final Component popup;
        void Function() open;
        switch (name) {
          case 'dialog':
            final c = DialogController<void, void>();
            popup = SdkDialog<void, void>(
              id: 'p',
              title: 'Dialog',
              controller: c,
              content: (_) => keys,
            );
            open = () => c.open();
          case 'drawer':
            final c = DrawerController<void, void>();
            popup = SdkDrawer<void, void>(
              id: 'p',
              title: 'Drawer',
              controller: c,
              content: (_) => keys,
            );
            open = () => c.open();
          case 'popover':
            final c = PopoverController<void, void>();
            popup = SdkPopover<void, void>(
              id: 'p',
              label: 'Popover',
              trigger: 'Open',
              controller: c,
              content: (_) => keys,
            );
            open = () => c.open();
          default:
            final c = TooltipController<void>();
            popup = SdkTooltip<void>(
              id: 'p',
              trigger: 'Save',
              message: 'Save',
              controller: c,
              shortcut: 'mod+s',
              showShortcut: true,
            );
            open = () => c.open();
        }
        tester.pumpComponent(div([popup]));
        await pumpEventQueue();
        open();
        await pumpEventQueue();
        final part = web.document.querySelector(
          name == 'tooltip'
              ? '[data-slot=tooltip-shortcut]'
              : '[data-slot=shortcut]',
        )!;
        expect(part.textContent, formatShortcut('mod+s', apple: true));
      });
    }
  });

  // menu-item-key-click.test.ts
  group('menu-item-key-click', () {
    Future<
      ({
        SdkMenuController menu,
        List<String> actions,
        List<ChangeSource> sources,
      })
    >
    open(ClientTester tester, List<MenuEntry> entries) async {
      final actions = <String>[];
      final sources = <ChangeSource>[];
      final c = SdkMenuController(
        entries,
        onActionWithDetails: (id, details) {
          actions.add(id);
          sources.add(details.source);
        },
      );
      tester.pumpComponent(SdkMenu(id: 'edit', label: 'Edit', controller: c));
      await pumpEventQueue();
      _el('edit-trigger').click();
      await pumpEventQueue();
      return (menu: c, actions: actions, sources: sources);
    }

    web.Element panel() => web.document.activeElement!;

    List<String> clicksOn(String id) {
      final clicks = <String>[];
      _el(
        'edit-entry-$id',
      ).addEventListener('click', ((web.Event e) => clicks.add(e.type)).toJS);
      return clicks;
    }

    for (final key in ['Enter', ' ']) {
      testClient(
        '${key == ' ' ? 'Space' : key} clicks the item, which runs its click handler and onSelect once each',
        (tester) async {
          final selections = <ActionSelection<MenuReason>>[];
          final m = await open(tester, [
            MenuEntry('copy', 'Copy', onSelect: selections.add),
            const MenuEntry('paste', 'Paste'),
          ]);
          final clicks = clicksOn('copy');
          await pumpEventQueue();
          expect(m.menu.active, 'copy');
          withChangeSource(ChangeSource.keyboard, () => _key(panel(), key));
          await pumpEventQueue();
          expect(clicks, ['click']);
          expect(selections, hasLength(1));
          expect(
            (selections.single.details.input.event as web.Event).type,
            'click',
          );
          expect(m.actions, ['copy']);
          expect(m.sources, [ChangeSource.keyboard]);
          expect(m.menu.open, isFalse);
        },
      );
    }

    testClient(
      "a click handler that prevents the default skips the item's action, as for a pointer",
      (tester) async {
        final m = await open(tester, [const MenuEntry('copy', 'Copy')]);
        _el('edit-entry-copy').addEventListener(
          'click',
          ((web.Event e) => e.preventDefault()).toJS,
          true.toJS,
        );
        _key(panel(), 'Enter');
        await pumpEventQueue();
        expect(m.actions, isEmpty);
      },
    );

    testClient(
      'onSelect that prevents the default keeps the menu open after Enter',
      (tester) async {
        final m = await open(tester, [
          MenuEntry(
            'copy',
            'Copy',
            onSelect: (selection) => selection.cancel(),
          ),
        ]);
        _key(panel(), 'Enter');
        await pumpEventQueue();
        expect(m.menu.open, isTrue);
      },
    );

    testClient('Enter on a disabled item clicks nothing', (tester) async {
      final m = await open(tester, [
        const MenuEntry('copy', 'Copy', disabled: true),
        const MenuEntry('paste', 'Paste'),
      ]);
      final clicks = clicksOn('copy');
      // A disabled item can hold the highlight, as the menu pattern asks.
      m.menu.highlight('copy');
      _key(panel(), 'Enter');
      await pumpEventQueue();
      expect(clicks, isEmpty);
      expect(m.menu.open, isTrue);
    });

    testClient('Space that continues a typeahead search clicks nothing', (
      tester,
    ) async {
      final m = await open(tester, [
        const MenuEntry('as', 'Save as'),
        const MenuEntry('all', 'Save all'),
      ]);
      for (final key in ['s', 'a', 'v', 'e', ' ']) {
        _key(panel(), key);
      }
      await pumpEventQueue();
      expect(m.actions, isEmpty);
      expect(m.menu.open, isTrue);
    });
  });

  // Port of the upstream dialog.patterns spec's "a menu item that asks first".
  testClient(
    'Escape closes the alert dialog a menu item opened before focus reaches '
    'it, and the menu waits for the answer',
    (tester) async {
      final changes = <String>[];
      final discard = DialogController<void, void>(
        alert: true,
        onOpenChange: (change) =>
            changes.add('discard:${change.value}:${change.reason.name}'),
      );
      final draft = SdkMenuController(
        const [MenuEntry('discard', 'Discard')],
        onAction: (_) async => discard.open(),
        onOpenChange: (change) =>
            changes.add('draft:${change.value}:${change.reason}'),
      );
      tester.pumpComponent(
        div([
          SdkMenu(id: 'draft', label: 'Draft', controller: draft),
          SdkDialog<void, void>(
            id: 'discard',
            title: 'Discard draft?',
            controller: discard,
            content: (_) => button([.text('Keep')]),
          ),
        ]),
      );
      await pumpEventQueue();
      draft.show();
      await pumpEventQueue();
      final item = web.document.querySelector('[role="menuitem"]')!;
      draft.highlight('discard');
      _key(item, 'Enter');
      await pumpEventQueue();
      expect(discard.isOpen, isTrue);
      expect(draft.open, isTrue);
      // Escape from the item, before focus has moved into the alert dialog.
      _key(item, 'Escape');
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(discard.isOpen, isFalse);
      expect(draft.open, isFalse);
      expect(changes, [
        'draft:true:${MenuReason.imperative}',
        'discard:true:imperative',
        'discard:false:escapeKey',
        'draft:false:${MenuReason.item}',
      ]);
    },
  );
}

@JS('Object.defineProperty')
external void _defineProperty(JSObject target, String name, JSObject options);

@JS('Reflect.deleteProperty')
external bool _deleteProperty(JSObject target, String name);
