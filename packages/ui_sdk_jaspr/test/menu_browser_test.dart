@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

import 'remount.dart';

void main() {
  testClient('a menu retains focus when its focused item disappears', (
    tester,
  ) async {
    final menu = SdkMenuController(const [
      MenuEntry('one', 'One'),
      MenuEntry('two', 'Two'),
    ]);
    tester.pumpComponent(
      SdkMenu(id: 'keep-menu-focus', label: 'Options', controller: menu),
    );
    await pumpEventQueue();
    menu.setOpen(true);
    await pumpEventQueue();
    final panel = web.document.getElementById('keep-menu-focus-popup')!;
    final first = panel.querySelector('[role=menuitem]') as web.HTMLElement;
    first.focus();
    first.remove();
    await pumpEventQueue();
    expect(panel.contains(web.document.activeElement), isTrue);
    expect(menu.open, isTrue);
  });

  for (final modal in [false, true]) {
    for (final animated in [false, true]) {
      testClient(
        'an owner-closed menu yields focus to a newly opened popover (modal=$modal, animated=$animated)',
        (tester) async {
          final menu = SdkMenuController(const [
            MenuEntry('one', 'One'),
          ], controlledOpen: false);
          final next = PopoverController<void, void>();
          var restored = false;
          tester.pumpComponent(
            div([
              if (animated)
                Component.element(
                  tag: 'style',
                  children: [
                    .text(
                      '@keyframes sdkMenuExit {to{opacity:0}} [data-menu-owner=owned-menu][data-closed]:not([hidden]){animation:sdkMenuExit 10s linear}',
                    ),
                  ],
                ),
              button(
                id: 'destination',
                events: {'focus': (_) => restored = true},
                [.text('Destination')],
              ),
              SdkMenu(
                id: 'owned-menu',
                label: 'Options',
                controller: menu,
                modality: modal ? MenuModality.modal : MenuModality.nonmodal,
                finalFocusSelector: '#destination',
              ),
              SdkPopover<void, void>(
                id: 'next-popup',
                label: 'Next',
                trigger: 'More',
                controller: next,
                initialFocusSelector: '#next-action',
                content: (_) => button(id: 'next-action', [.text('Action')]),
              ),
            ]),
          );
          await pumpEventQueue();
          menu.syncOpen(true);
          await pumpEventQueue();
          expect(web.document.activeElement?.id, 'owned-menu-entry-one');
          menu.syncOpen(false);
          next.open();
          await pumpEventQueue();
          expect(restored, isFalse);
          expect(web.document.activeElement?.id, 'next-action');
          if (animated) {
            final panel = web.document.querySelector(
              '[data-menu-owner=owned-menu][role=menu]',
            )!;
            expect(panel.hasAttribute('inert'), isTrue);
            panel.getAnimations().toDart.single.finish();
            await pumpEventQueue();
            expect(web.document.activeElement?.id, 'next-action');
          }
          next.close();
          await pumpEventQueue();
          menu.syncOpen(true);
          await pumpEventQueue();
          menu.syncOpen(false);
          await pumpEventQueue();
          expect(web.document.activeElement?.id, 'destination');
          if (animated) {
            menu.syncOpen(true);
            await pumpEventQueue();
            expect(web.document.activeElement?.id, 'owned-menu-entry-one');
          }
        },
      );
    }
  }
  testClient(
    'submitting a menu form closes its own level without activating its command',
    (tester) async {
      final actions = <String>[];
      final proposed = <Object?>[];
      final c = SdkMenuController(
        const [
          MenuEntry(
            'sub',
            'Options',
            kind: MenuEntryKind.submenu,
            children: [MenuEntry('nested', 'Nested choice')],
          ),
          MenuEntry('root', 'Root choice'),
        ],
        onAction: actions.add,
        onOpenChange: (change) {
          if (!change.value) proposed.add(change.returnValue);
        },
      );
      tester.pumpComponent(
        SdkMenu(
          id: 'form-menu',
          label: 'Choices',
          controller: c,
          itemBuilder: (entry, _, _) => entry.kind == MenuEntryKind.submenu
              ? .text(entry.label)
              : Component.element(
                  tag: 'form',
                  attributes: {'method': 'dialog'},
                  children: [
                    button(
                      id: 'submit-${entry.id}',
                      type: ButtonType.submit,
                      attributes: {'value': entry.id},
                      [.text(entry.label)],
                    ),
                  ],
                ),
        ),
      );
      await pumpEventQueue();
      final result = c.show();
      await pumpEventQueue();
      c.enter('sub');
      await pumpEventQueue();
      web.HTMLButtonElement control(String id) =>
          web.document.getElementById('submit-$id') as web.HTMLButtonElement;
      control('nested').click();
      await pumpEventQueue();
      expect((c.open, c.active), (true, 'sub'));
      expect(c.path, isEmpty);
      expect(web.document.activeElement?.id, 'form-menu-entry-sub');
      control('root').click();
      await pumpEventQueue();
      expect(c.open, isFalse);
      final closed = await result;
      expect((closed.reason, closed.value), (MenuReason.closePress, 'root'));
      expect(actions, isEmpty);
      expect(proposed, ['root']);
    },
  );

  testClient(
    'closing returns to the previous input and preserves focus moved by a menu item',
    (tester) async {
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final c = SdkMenuController(
        const [MenuEntry('edit', 'Edit')],
        onAction: (_) {
          Future.microtask(() => el('next-input').focus());
        },
      );
      tester.pumpComponent(
        div([
          input(id: 'initial-input'),
          input(id: 'next-input'),
          SdkMenu(id: 'cmd', label: 'Tools', controller: c),
        ]),
      );
      await pumpEventQueue();
      el('initial-input').focus();
      final result = c.show();
      await pumpEventQueue();
      expect(web.document.activeElement, el('cmd-entry-edit'));
      c.close();
      await result;
      await pumpEventQueue();
      expect(web.document.activeElement, el('initial-input'));
      el('cmd-trigger').click();
      await pumpEventQueue();
      el('cmd-entry-edit').click();
      await pumpEventQueue();
      expect(c.open, isFalse);
      expect(web.document.activeElement, el('next-input'));
    },
  );

  testClient(
    'controller focus can stay outside, move to an edge or target the open panel',
    (tester) async {
      final c = SdkMenuController(const [
        MenuEntry('one', 'First'),
        MenuEntry('two', 'Last'),
      ], controlledOpen: false);
      tester.pumpComponent(
        div([
          input(id: 'editor'),
          SdkMenu(id: 'commands', label: 'Commands', controller: c),
        ]),
      );
      await pumpEventQueue();
      final editor = web.document.getElementById('editor') as web.HTMLElement;
      editor.focus();
      final result = c.show(focus: MenuFocus.none);
      c.syncOpen(true);
      await pumpEventQueue();
      expect(web.document.activeElement, editor);
      expect(c.active, isNull);
      expect(c.show(focus: MenuFocus.last), same(result));
      await pumpEventQueue();
      expect(web.document.activeElement?.id, 'commands-entry-two');
      c.show(focus: MenuFocus.popup);
      await pumpEventQueue();
      expect(web.document.activeElement?.id, 'commands-popup');
      expect(c.active, 'two');
      c.show(focus: MenuFocus.none);
      await pumpEventQueue();
      expect(web.document.activeElement?.id, 'commands-popup');
      c.show();
      await pumpEventQueue();
      expect(web.document.activeElement?.id, 'commands-entry-one');
      c.syncOpen(false);
      await result;
    },
  );

  testClient(
    'choosing a menu action and unmounting both settle controller callers',
    (tester) async {
      final c = SdkMenuController(const [MenuEntry('run', 'Run')]);
      var visible = true;
      late StateSetter update;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return div([
              if (visible) SdkMenu(id: 'cmd', label: 'Tools', controller: c),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      final first = c.show();
      await pumpEventQueue();
      (web.document.getElementById('cmd-entry-run') as web.HTMLElement).click();
      await pumpEventQueue();
      expect((await first).reason, MenuReason.item);
      final next = c.show();
      await pumpEventQueue();
      update(() => visible = false);
      await pumpEventQueue();
      expect((await next).reason, MenuReason.unmount);
      c.dispose();
    },
  );
  testClient(
    'window blur closes the open submenu tree without focusing its trigger',
    (tester) async {
      final reasons = <MenuReason>[];
      final c = SdkMenuController(const [
        MenuEntry(
          'sub',
          'Options',
          kind: MenuEntryKind.submenu,
          children: [MenuEntry('one', 'One')],
        ),
      ], onOpenChange: (e) => reasons.add(e.reason));
      tester.pumpComponent(
        SdkMenu(id: 'blur-menu', label: 'Tools', controller: c),
      );
      await pumpEventQueue();
      final trigger =
          web.document.getElementById('blur-menu-trigger') as web.HTMLElement;
      trigger.click();
      await pumpEventQueue();
      c.enter('sub');
      await pumpEventQueue();
      web.window.dispatchEvent(web.Event('blur'));
      await pumpEventQueue();
      expect(reasons, [MenuReason.trigger, MenuReason.windowBlur]);
      expect(c.open, isFalse);
      expect(c.path, isEmpty);
      expect(web.document.activeElement, isNot(trigger));
    },
  );

  for (final kind in ['mouse', 'pen']) {
    testClient(
      'a $kind trigger press opens immediately and selects on held release',
      (tester) async {
        final calls = <String>[], sources = <ChangeSource>[];
        final c = SdkMenuController(
          const [MenuEntry('run', 'Run')],
          onActionWithDetails: (id, details) {
            calls.add(id);
            expect((details.input.event as web.PointerEvent).type, 'pointerup');
            sources.add(details.source);
          },
        );
        tester.pumpComponent(
          div([
            SdkMenu(id: 'tools', label: 'Tools', controller: c),
            SdkMenuTrigger(
              id: 'more',
              menuId: 'tools',
              controller: c,
              payload: 'second',
              child: .text('More'),
            ),
          ]),
        );
        await pumpEventQueue();
        web.HTMLElement node(String id) =>
            web.document.getElementById(id) as web.HTMLElement;
        void send(String id, String type, {int x = 0}) =>
            node(id).dispatchEvent(
              web.PointerEvent(
                type,
                {
                      'pointerId': 7,
                      'pointerType': kind,
                      'isPrimary': true,
                      'clientX': x + 0.25,
                      'bubbles': true,
                    }.jsify()
                    as web.PointerEventInit,
              ),
            );
        send('tools-trigger', 'pointerdown');
        await pumpEventQueue();
        expect(c.open, isTrue);
        expect(c.active, isNull);
        expect(web.document.activeElement, node('tools-popup'));
        send('tools-trigger', 'pointerup');
        node('tools-trigger').dispatchEvent(
          web.MouseEvent('click', web.MouseEventInit(detail: 1, bubbles: true)),
        );
        expect(c.open, isTrue);
        expect(calls, isEmpty);
        send('more', 'pointerdown');
        await pumpEventQueue();
        expect(c.payload, 'second');
        await Future<void>.delayed(const Duration(milliseconds: 220));
        send('tools-entry-run', 'pointerup', x: 30);
        await pumpEventQueue();
        expect(calls, ['run']);
        expect(sources, [ChangeSource.programmatic]);
        expect(c.open, isFalse);
        node('more').click();
        await pumpEventQueue();
        expect(c.active, 'run');
      },
    );
  }

  for (final presentation in [
    PopupPresentation.popover,
    PopupPresentation.sheet,
  ]) {
    testClient(
      'kept ${presentation.name} menu content preserves its editor while hidden',
      (tester) async {
        final c = SdkMenuController(const [
          MenuEntry('draft', 'Draft'),
          MenuEntry(
            'sub',
            'Options',
            kind: MenuEntryKind.submenu,
            children: [MenuEntry('child', 'Option')],
          ),
        ]);
        tester.pumpComponent(
          SdkMenu(
            id: 'kept',
            label: 'Tools',
            controller: c,
            presentation: presentation,
            keepMounted: true,
            itemBuilder: (entry, _, _) =>
                entry.id == 'draft' ? input(id: 'draft') : .text(entry.label),
          ),
        );
        await pumpEventQueue();
        final editor =
            web.document.getElementById('draft') as web.HTMLInputElement;
        final panel = web.document.getElementById('kept-popup')!;
        final trigger =
            web.document.getElementById('kept-trigger') as web.HTMLElement;
        expect(panel.hasAttribute('hidden'), isTrue);
        trigger.focus();
        editor.focus();
        expect(web.document.activeElement, trigger);
        trigger.click();
        await pumpEventQueue();
        expect(panel.hasAttribute('hidden'), isFalse);
        editor.value = 'in progress';
        (web.document.getElementById('kept-entry-sub') as web.HTMLElement)
            .click();
        await pumpEventQueue();
        expect(c.path, ['sub']);
        expect(
          panel.hasAttribute('hidden'),
          presentation == PopupPresentation.sheet,
        );
        expect(web.document.getElementById('draft'), editor);
        c.back();
        await pumpEventQueue();
        editor.focus();
        c.setOpen(false);
        await pumpEventQueue();
        expect(panel.hasAttribute('inert'), isTrue);
        expect(panel.hasAttribute('hidden'), isTrue);
        expect(web.document.querySelector(':modal'), isNull);
        editor.focus();
        expect(web.document.activeElement, trigger);
        trigger.click();
        await pumpEventQueue();
        expect(web.document.getElementById('draft'), editor);
        expect(editor.value, 'in progress');
        expect(panel.hasAttribute('inert'), isFalse);
      },
    );
  }

  testClient(
    'crossing a sibling on the way to a submenu keeps the child panel open',
    (tester) async {
      final c = SdkMenuController(const [
        MenuEntry(
          'page',
          'Page',
          kind: MenuEntryKind.submenu,
          children: [MenuEntry('inside', 'Inside')],
        ),
        MenuEntry('other', 'Other'),
      ]);
      tester.pumpComponent(
        SdkMenu(id: 'bridge', label: 'Tools', controller: c),
      );
      await pumpEventQueue();
      (web.document.getElementById('bridge-trigger') as web.HTMLElement)
          .click();
      await pumpEventQueue();
      (web.document.getElementById('bridge-entry-page') as web.HTMLElement)
          .click();
      await pumpEventQueue();
      final rect = web.document
          .getElementById('bridge-popup-1')!
          .getBoundingClientRect();
      final x = rect.left.round(), y = (rect.top + rect.height / 2).round();
      void send(String id, String type, int dx) => web.document
          .getElementById('bridge-entry-$id')!
          .dispatchEvent(
            web.PointerEvent(
              type,
              web.PointerEventInit(
                pointerType: 'mouse',
                clientX: x + dx,
                clientY: y,
                bubbles: type == 'pointermove',
              ),
            ),
          );
      send('page', 'pointerleave', -40);
      send('other', 'pointermove', -20);
      // Well inside the 100ms rest, which pumping the event queue can outlast.
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(c.path, ['page']);
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(c.path, isEmpty);
      expect(c.active, 'other');
    },
  );
  testClient('touch and stationary movement preserve the menu highlight', (
    tester,
  ) async {
    final c = SdkMenuController(const [
      MenuEntry('a', 'Alpha'),
      MenuEntry('b', 'Beta'),
    ]);
    tester.pumpComponent(SdkMenu(id: 'hover', label: 'Hover', controller: c));
    await pumpEventQueue();
    (web.document.getElementById('hover-trigger') as web.HTMLElement).click();
    await pumpEventQueue();
    void move(String id, int x, String kind) => web.document
        .getElementById('hover-entry-$id')!
        .dispatchEvent(
          web.PointerEvent(
            'pointermove',
            web.PointerEventInit(pointerType: kind, clientX: x, bubbles: true),
          ),
        );
    move('b', 20, 'touch');
    expect(c.active, 'a');
    move('b', 20, 'mouse');
    expect(c.active, 'b');
    move('a', 20, 'mouse');
    expect(c.active, 'b');
    move('a', 22, 'pen');
    expect(c.active, 'a');
    await pumpEventQueue();
    expect(web.document.activeElement?.textContent, 'Alpha');
  });
  for (final keep in [false, true]) {
    testClient('menu indicators follow checked state with keepMounted=$keep', (
      tester,
    ) async {
      final c = SdkMenuController(const [
        MenuEntry('pin', 'Pin', kind: MenuEntryKind.checkbox),
        MenuEntry(
          'locked',
          'Locked',
          kind: MenuEntryKind.checkbox,
          initialChecked: true,
          disabled: true,
        ),
        MenuEntry('action', 'Action'),
      ], initialOpen: true);
      tester.pumpComponent(
        SdkMenu(
          id: 'marks',
          label: 'Tools',
          controller: c,
          keepIndicatorMounted: keep,
          indicatorBuilder: (entry, checked) => .text('${entry.id} $checked'),
        ),
      );
      await pumpEventQueue();
      web.HTMLElement row(String id) =>
          web.document.getElementById('marks-entry-$id') as web.HTMLElement;
      web.Element? mark(String id) =>
          row(id).querySelector('[data-slot=menu-item-indicator]');
      final before = mark('pin');
      expect(before != null, keep);
      expect(row('pin').hasAttribute('data-unchecked'), isTrue);
      expect(mark('action'), isNull);
      expect(mark('locked')!.hasAttribute('data-disabled'), isTrue);
      row('pin').click();
      await pumpEventQueue();
      final checked = mark('pin')!;
      expect(checked.getAttribute('aria-hidden'), 'true');
      expect(checked.hasAttribute('data-checked'), isTrue);
      expect(checked.textContent, 'pin true');
      if (keep) expect(checked, before);
      row('pin').click();
      await pumpEventQueue();
      if (keep) {
        expect(mark('pin'), before);
        expect(before!.hasAttribute('data-unchecked'), isTrue);
      } else {
        expect(mark('pin'), isNull);
      }
    });
  }

  testClient(
    'checked menu roles reflect the supplied selection across data updates',
    (tester) async {
      final values = <String>[];
      List<MenuEntry> data(bool checked, String? value) => [
        MenuEntry(
          'pin',
          'Pin',
          kind: MenuEntryKind.checkbox,
          checked: checked,
          closeOnSelect: false,
        ),
        MenuRadioGroup(
          'size',
          'Size',
          controlled: true,
          value: value,
          children: const [
            MenuEntry(
              'small',
              'Small',
              kind: MenuEntryKind.radio,
              closeOnSelect: false,
            ),
          ],
        ),
      ];
      final c = SdkMenuController(
        data(false, null),
        onRadioChange: (_, e) => values.add(e.value),
      );
      tester.pumpComponent(
        SdkMenu(id: 'commands', label: 'Commands', controller: c),
      );
      await pumpEventQueue();
      (web.document.getElementById('commands-trigger') as web.HTMLElement)
          .click();
      await pumpEventQueue();
      web.HTMLElement row(String id) =>
          web.document.getElementById('commands-entry-$id') as web.HTMLElement;
      row('small').click();
      await pumpEventQueue();
      expect(values, ['small']);
      expect(row('small').getAttribute('aria-checked'), 'false');
      c.replaceEntries(data(true, 'small'));
      await pumpEventQueue();
      expect(row('pin').getAttribute('aria-checked'), 'true');
      expect(row('small').getAttribute('aria-checked'), 'true');
      expect(
        row('small')
            .closest('[data-slot=menu-radio-group]')!
            .getAttribute('aria-labelledby'),
        'commands-label-size',
      );
    },
  );

  testClient(
    'named and unnamed groups keep menu commands in one keyboard sequence',
    (tester) async {
      final calls = <String>[];
      final c = SdkMenuController(const [
        MenuEntry(
          'files',
          'File actions',
          kind: MenuEntryKind.group,
          children: [
            MenuEntry('new', 'New'),
            MenuEntry(
              'other',
              '',
              kind: MenuEntryKind.group,
              children: [MenuEntry('save', 'Save')],
            ),
          ],
        ),
      ], onAction: calls.add);
      tester.pumpComponent(
        SdkMenu(id: 'commands', label: 'Commands', controller: c),
      );
      await pumpEventQueue();
      (web.document.getElementById('commands-trigger') as web.HTMLElement)
          .click();
      await pumpEventQueue();
      final groups = web.document.querySelectorAll('[data-slot=menu-group]');
      expect(groups.length, 2);
      final group = groups.item(0) as web.Element;
      expect(
        web.document
            .getElementById(group.getAttribute('aria-labelledby')!)!
            .textContent,
        'File actions',
      );
      expect(
        (groups.item(1) as web.Element).hasAttribute('aria-labelledby'),
        isFalse,
      );
      Future<void> press(String key) async {
        web.document.activeElement!.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: key, bubbles: true),
          ),
        );
        await pumpEventQueue();
      }

      expect(web.document.activeElement?.textContent, 'New');
      await press('ArrowDown');
      expect(web.document.activeElement?.textContent, 'Save');
      await press('Enter');
      expect(calls, ['save']);
    },
  );

  testClient('disabled triggers may receive focus without opening a menu', (
    tester,
  ) async {
    final c = SdkMenuController(const [MenuEntry('item', 'Item')]);
    Component view(bool focusable) => div([
      SdkMenu(
        id: 'tools',
        label: 'Tools',
        controller: c,
        disabled: true,
        focusableWhenDisabled: focusable,
      ),
      SdkMenuTrigger(
        id: 'more',
        menuId: 'tools',
        controller: c,
        disabled: true,
        focusableWhenDisabled: focusable,
        child: .text('More'),
      ),
    ]);
    tester.pumpComponent(view(false));
    await pumpEventQueue();
    for (final id in ['tools-trigger', 'more']) {
      expect(web.document.getElementById(id)!.matches(':disabled'), isTrue);
    }
    tester.remount(view(true));
    await pumpEventQueue();
    for (final id in ['tools-trigger', 'more']) {
      final node = web.document.getElementById(id) as web.HTMLElement;
      expect(node.matches(':disabled'), isFalse);
      expect(node.getAttribute('aria-disabled'), 'true');
      node.focus();
      expect(web.document.activeElement, node);
      node.click();
      expect(c.open, isFalse);
      node.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'ArrowDown', bubbles: true),
        ),
      );
      expect(c.open, isFalse);
    }
  });

  testClient(
    'a menu closes with reason unmount when the trigger holding it open leaves',
    (tester) async {
      final c = SdkMenuController(const [MenuEntry('item', 'Item')]);
      var show = true;
      late StateSetter update;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return div([
              SdkMenu(id: 'tools', label: 'Tools', controller: c),
              if (show)
                SdkMenuTrigger(
                  id: 'more',
                  menuId: 'tools',
                  controller: c,
                  child: .text('More'),
                ),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      final more = web.document.getElementById('more') as web.HTMLElement;
      more.focus();
      more.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'ArrowDown', bubbles: true),
        ),
      );
      await pumpEventQueue();
      expect(c.open, isTrue);
      expect(c.activeTrigger, 'more');
      update(() => show = false);
      await pumpEventQueue();
      // The menu waits a task in case the trigger mounts again.
      await Future<void>.delayed(const Duration(milliseconds: 1));
      expect(c.open, isFalse);
      expect(c.closeReason, MenuReason.unmount);
    },
  );

  testClient(
    'trigger shortcuts toggle from the named opener and track rebinding',
    (tester) async {
      final events = <(MenuReason, ChangeSource)>[];
      final c = SdkMenuController(const [
        MenuEntry('one', 'One'),
      ], onOpenChange: (event) => events.add((event.reason, event.source)));
      var shortcut = 'ctrl+d', disabled = false, root = true;
      late StateSetter update;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return div([
              if (root)
                SdkMenu(
                  id: 'commands',
                  label: 'Commands',
                  controller: c,
                  triggerShortcut: 'ctrl+p',
                  payload: 'primary',
                  modality: MenuModality.modal,
                ),
              SdkMenuTrigger(
                id: 'more',
                menuId: 'commands',
                controller: c,
                shortcut: shortcut,
                payload: 'detached',
                disabled: disabled,
                child: .text('More'),
              ),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      Future<bool> press(String letter) async {
        final event = web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: letter,
            ctrlKey: true,
            cancelable: true,
            bubbles: true,
          ),
        );
        web.document.activeElement!.dispatchEvent(event);
        await pumpEventQueue();
        return event.defaultPrevented;
      }

      expect(await press('p'), isTrue);
      expect(c.payload, 'primary');
      expect(c.active, 'one');
      expect(await press('p'), isTrue);
      expect(c.open, isFalse);
      expect(await press('d'), isTrue);
      expect(c.payload, 'detached');
      expect(c.activeTrigger, 'more');
      expect(await press('d'), isTrue);
      expect(web.document.activeElement?.id, 'more');
      update(() => shortcut = 'ctrl+m');
      await pumpEventQueue();
      expect(
        web.document.getElementById('more')!.getAttribute('aria-keyshortcuts'),
        'Control+M',
      );
      expect(await press('d'), isFalse);
      update(() => disabled = true);
      await pumpEventQueue();
      expect(await press('m'), isFalse);
      update(() {
        disabled = false;
        root = false;
      });
      await pumpEventQueue();
      expect(await press('m'), isFalse);
      expect(
        events,
        List.filled(4, (MenuReason.shortcut, ChangeSource.programmatic)),
      );
    },
  );

  testClient(
    'menu item shortcuts resolve mounted triggers in the active layer',
    (tester) async {
      final calls = <String>[];
      final menu = SdkMenuController(const [
        MenuEntry(
          'tools',
          'Tools',
          kind: MenuEntryKind.submenu,
          children: [MenuEntry('save', 'Save', shortcut: 'ctrl+s')],
        ),
      ], onAction: calls.add);
      var attached = false;
      late StateSetter update;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return div([
              SdkMenu(id: 'commands', label: 'Commands', controller: menu),
              Component.element(
                tag: 'dialog',
                id: 'modal',
                children: [
                  if (attached)
                    SdkMenuTrigger(
                      id: 'extra',
                      menuId: 'commands',
                      controller: menu,
                      child: .text('More'),
                    ),
                ],
              ),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      bool press() {
        final event = web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 's',
            ctrlKey: true,
            cancelable: true,
            bubbles: true,
          ),
        );
        web.document.activeElement!.dispatchEvent(event);
        return event.defaultPrevented;
      }

      expect(press(), isTrue);
      expect(menu.open, isFalse);
      final modal =
          web.document.getElementById('modal') as web.HTMLDialogElement;
      modal.showModal();
      expect(press(), isFalse);
      update(() => attached = true);
      await pumpEventQueue();
      expect(press(), isTrue);
      update(() => attached = false);
      await pumpEventQueue();
      expect(press(), isFalse);
      modal.close();
      expect(press(), isTrue);
      expect(calls, ['save', 'save', 'save']);
    },
  );

  testClient(
    'open menu exposes shortcut hints and honors the closed-menu opt-out',
    (tester) async {
      final calls = <String>[];
      final c = SdkMenuController(
        const [MenuEntry('save', 'Save', shortcut: 'ctrl+s')],
        itemShortcuts: false,
        onAction: calls.add,
      );
      tester.pumpComponent(
        SdkMenu(
          id: 'keys',
          label: 'Keys',
          controller: c,
          modality: MenuModality.modal,
        ),
      );
      await pumpEventQueue();
      void press() => web.document.activeElement!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 's',
            ctrlKey: true,
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      press();
      expect(calls, isEmpty);
      (web.document.getElementById('keys-trigger') as web.HTMLElement).click();
      await pumpEventQueue();
      final item = web.document.getElementById('keys-entry-save')!;
      expect(item.getAttribute('aria-keyshortcuts'), 'Control+S');
      expect(
        item
            .querySelector('[data-slot=menu-shortcut]')!
            .getAttribute('aria-hidden'),
        'true',
      );
      press();
      await pumpEventQueue();
      expect(calls, ['save']);
      expect(c.open, isFalse);
      press();
      expect(calls, ['save']);
      c.replaceEntries(const [MenuEntry('again', 'Again', shortcut: 'ctrl+s')]);
      c.itemShortcuts = true;
      press();
      expect(calls, ['save', 'again']);
    },
  );

  testClient(
    'Space continues a matching menu label and otherwise activates the command',
    (tester) async {
      final called = <String>[];
      final menu = SdkMenuController(const [
        MenuEntry('list', 'List'),
        MenuEntry('new', 'New folder'),
        MenuEntry('file', 'New file'),
      ], onAction: called.add);
      tester.pumpComponent(
        SdkMenu(id: 'typed-menu', label: 'Files', controller: menu),
      );
      await pumpEventQueue();
      (web.document.getElementById('typed-menu-trigger') as web.HTMLElement)
          .click();
      await pumpEventQueue();
      Future<void> key(String text) async {
        web.document.activeElement!.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: text, bubbles: true),
          ),
        );
        await pumpEventQueue();
      }

      for (final char in 'new fi'.split('')) {
        await key(char);
      }
      expect(menu.active, 'file');
      expect(menu.open, true);
      expect(called, isEmpty);
      await key(' ');
      expect(called, ['file']);
      expect(menu.open, false);
    },
  );

  testClient(
    'disabled menu commands take keyboard focus and refuse activation',
    (tester) async {
      var calls = 0;
      final menu = SdkMenuController(const [
        MenuEntry('undo', 'Undo'),
        MenuEntry('divider', '', kind: MenuEntryKind.separator),
        MenuEntry('redo', 'Redo', disabled: true, kind: MenuEntryKind.checkbox),
        MenuEntry('next', 'Next'),
      ], onAction: (_) => calls++);
      tester.pumpComponent(
        SdkMenu(id: 'commands', label: 'Edit', controller: menu),
      );
      await pumpEventQueue();
      (web.document.getElementById('commands-trigger') as web.HTMLElement)
          .click();
      await pumpEventQueue();
      Future<void> key(String name) async {
        web.document.activeElement!.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: name, bubbles: true),
          ),
        );
        await pumpEventQueue();
      }

      await key('ArrowDown');
      final redo = web.document.activeElement!;
      expect(redo.textContent, 'Redo');
      expect(redo.getAttribute('aria-disabled'), 'true');
      expect(redo.hasAttribute('data-disabled'), isTrue);
      await key('Enter');
      (redo as web.HTMLElement).click();
      await pumpEventQueue();
      expect(menu.open, isTrue);
      expect(menu.checked(menu.items[2]), isFalse);
      expect(calls, 0);
      await key('ArrowDown');
      expect(web.document.activeElement?.textContent, 'Next');
    },
  );

  testClient(
    'crossing a sibling trigger toward the popup preserves the menu until the pointer rests',
    (tester) async {
      final bar = MenubarController([
        for (final name in ['File', 'Edit'])
          MenubarEntry(
            name,
            name,
            SdkMenuController([MenuEntry('item', '$name item')]),
          ),
      ]);
      tester.pumpComponent(
        SdkMenubar(id: 'bar', label: 'Bar', controller: bar),
      );
      await pumpEventQueue();
      web.HTMLElement el(String suffix) =>
          web.document.getElementById('bar-$suffix') as web.HTMLElement;
      el('File-trigger').click();
      await pumpEventQueue();
      final rect = el('File-popup').getBoundingClientRect();
      final x = (rect.left + rect.width / 2).round(), y = rect.top.round();
      void send(String suffix, String type, int dx, int dy) =>
          el(suffix).dispatchEvent(
            web.PointerEvent(
              type,
              web.PointerEventInit(
                bubbles: true,
                pointerType: 'mouse',
                clientX: x + dx,
                clientY: y + dy,
              ),
            ),
          );
      send('File-trigger', 'pointerout', 0, -30);
      send('Edit-trigger', 'pointerover', 1, -20);
      expect(bar.open, 'File');
      send('Edit-trigger', 'pointerout', 2, -10);
      send('File-popup', 'pointerover', 3, 2);
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(bar.open, 'File');
      send('File-trigger', 'pointerout', 0, -30);
      send('Edit-trigger', 'pointerover', 1, -20);
      expect(bar.open, 'File');
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(bar.open, 'Edit');
      await pumpEventQueue();
      expect(web.document.activeElement, el('Edit-popup'));
      el('Edit-trigger').focus();
      el('Edit-trigger').click();
      await pumpEventQueue();
      expect(bar.open, 'Edit');
      expect(web.document.activeElement, el('Edit-popup'));
      el('Edit-popup').dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'ArrowDown', bubbles: true),
        ),
      );
      await pumpEventQueue();
      expect(web.document.activeElement?.textContent, 'Edit item');
      bar.dispose();
    },
  );

  testClient(
    'a disabled menubar trigger holds pointer switching until Escape or blur',
    (tester) async {
      final bar = MenubarController([
        for (final name in ['File', 'Help', 'View'])
          MenubarEntry(
            name,
            name,
            SdkMenuController([MenuEntry('item', '$name item')]),
            disabled: name == 'Help',
          ),
      ]);
      tester.pumpComponent(
        div([
          SdkMenubar(id: 'bar', label: 'Bar', controller: bar),
          button(id: 'outside', [.text('Outside')]),
        ]),
      );
      await pumpEventQueue();
      web.HTMLElement trigger(String name) =>
          web.document.getElementById('bar-$name-trigger') as web.HTMLElement;
      void point(String name, {String type = 'mouse'}) {
        final el = trigger(name);
        el.dispatchEvent(
          web.PointerEvent(
            'pointerover',
            web.PointerEventInit(pointerType: type, bubbles: true),
          ),
        );
      }

      point('View');
      expect(bar.open, isNull);
      trigger('File').click();
      await pumpEventQueue();
      point('Help', type: 'touch');
      expect(bar.open, 'File');
      point('Help');
      await pumpEventQueue();
      expect(bar.open, isNull);
      expect(web.document.activeElement, trigger('Help'));
      expect(trigger('Help').getAttribute('aria-disabled'), 'true');
      point('View');
      expect(bar.open, 'View');
      await pumpEventQueue();
      point('Help');
      await pumpEventQueue();
      trigger('Help').dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true),
        ),
      );
      point('File');
      expect(bar.open, isNull);
      trigger('File').click();
      await pumpEventQueue();
      point('Help');
      await pumpEventQueue();
      expect(
        web.document.activeElement,
        trigger('Help'),
        reason: 'disabled trigger has focus after the second close',
      );
      (web.document.getElementById('outside') as web.HTMLElement).focus();
      expect(web.document.activeElement?.id, 'outside');
      point('View');
      expect(bar.held, isNull);
      expect(bar.open, isNull);
      bar.dispose();
    },
  );

  testClient(
    'row-targeted menu actions follow the active trigger across records',
    (tester) async {
      final registry = ObservationRegistry();
      final selected = <String>[];
      final c = SdkMenuController(const [
        MenuEntry('save', 'Save'),
      ], onAction: selected.add);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: ul([
            li([
              .text('Ada'),
              SdkMenu(
                id: 'row-menu',
                label: 'Actions',
                payload: 1,
                controller: c,
              ),
            ]),
            li([
              .text('Bea'),
              SdkMenuTrigger(
                id: 'other-record',
                menuId: 'row-menu',
                controller: c,
                payload: 1,
                child: .text('Actions'),
              ),
            ]),
          ]),
        ),
      );
      await pumpEventQueue();
      String? row() => registry.query(component: 'menu').single.row;
      expect(row(), isNull);
      void click(String id) =>
          (web.document.getElementById(id) as web.HTMLElement).click();
      click('row-menu-trigger');
      await pumpEventQueue();
      expect(row(), 'Ada');
      final stale = await registry.act(
        [
          AgentStep('Actions Ada', 'press', ['Save']),
        ],
        allow: (_, _) async {
          click('other-record');
          await pumpEventQueue();
          return true;
        },
      );
      expect(stale.status, AgentStatus.unavailable);
      expect(selected, isEmpty);
      expect(row(), 'Bea');
      expect(
        (await registry.act([
          AgentStep('Actions Bea', 'press', ['Save']),
        ])).status,
        AgentStatus.completed,
      );
      expect(selected, ['save']);
      expect(row(), isNull);
    },
  );

  testClient('panel labels override the opener and follow live edits', (
    tester,
  ) async {
    final c = SdkMenuController(const [
      MenuEntry(
        'edit',
        'Edit',
        kind: MenuEntryKind.submenu,
        children: [MenuEntry('copy', 'Copy')],
      ),
    ]);
    tester.pumpComponent(
      SdkMenu(
        id: 'names',
        label: 'More',
        controller: c,
        contentLabel: (depth) => depth == 1 ? 'Edit actions' : null,
      ),
    );
    await pumpEventQueue();
    (web.document.getElementById('names-trigger') as web.HTMLElement).click();
    await pumpEventQueue();
    final root = web.document.getElementById('names-popup')!;
    expect(root.getAttribute('aria-labelledby'), 'names-trigger');
    root.setAttribute('aria-label', 'Row actions');
    await pumpEventQueue();
    expect(root.hasAttribute('aria-labelledby'), isFalse);
    c.enter('edit');
    await pumpEventQueue();
    final submenu = web.document.getElementById('names-popup-1')!;
    expect(submenu.getAttribute('aria-label'), 'Edit actions');
    expect(submenu.hasAttribute('aria-labelledby'), isFalse);
    expect(root.getAttribute('aria-label'), 'Row actions');
    root.removeAttribute('aria-label');
    await pumpEventQueue();
    expect(root.getAttribute('aria-labelledby'), 'names-trigger');
  });

  testClient(
    'agent opening respects disabled fieldsets and uses the enabled detached trigger',
    (tester) async {
      final registry = ObservationRegistry();
      Object? chosen;
      late final SdkMenuController c;
      c = SdkMenuController(const [
        MenuEntry('save', 'Save'),
      ], onAction: (_) => chosen = c.payload);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            fieldset(disabled: true, [
              SdkMenu(id: 'agent-tools', label: 'Tools', controller: c),
            ]),
            fieldset(id: 'detached-fieldset', disabled: true, [
              SdkMenuTrigger(
                id: 'agent-detached',
                menuId: 'agent-tools',
                controller: c,
                payload: 'detached',
                child: .text('Detached'),
              ),
            ]),
          ]),
        ),
      );
      await pumpEventQueue();
      final open = AgentStep('Tools', 'setOpen', [true]);
      final press = AgentStep('Tools', 'press', ['Save']);
      for (final step in [open, press]) {
        expect((await registry.act([step])).status, AgentStatus.refused);
        expect(c.open, false);
        expect(chosen, isNull);
      }
      final detachedFieldset = web.document.getElementById(
        'detached-fieldset',
      ) as web.HTMLFieldSetElement;
      detachedFieldset.disabled = false;
      expect(
        (await registry.act(
          [open],
          allow: (_, __) async {
            detachedFieldset.disabled = true;
            return true;
          },
        )).status,
        AgentStatus.refused,
      );
      expect(c.open, false);
      detachedFieldset.disabled = false;
      expect((await registry.act([open])).status, AgentStatus.completed);
      await pumpEventQueue();
      expect(c.activeTrigger, 'agent-detached');
      expect(
        web.document
            .getElementById('agent-tools-popup')!
            .getAttribute('aria-labelledby'),
        'agent-detached',
      );
      final anchor = web.document
          .getElementById('agent-detached')!
          .getBoundingClientRect();
      final panel = web.document
          .getElementById('agent-tools-popup')!
          .getBoundingClientRect();
      expect(panel.left, closeTo(anchor.left, 1));
      expect((await registry.act([press])).status, AgentStatus.completed);
      expect(chosen, 'detached');
      await pumpEventQueue();
      expect(c.open, false);
      chosen = null;
      expect((await registry.act([press])).status, AgentStatus.completed);
      expect(chosen, 'detached');
    },
  );

  testClient(
    'menu placement, custom item visuals and final focus use the configured parts',
    (tester) async {
      final c = SdkMenuController(const [MenuEntry('save', 'Save report')]);
      tester.pumpComponent(
        div(
          attributes: {'style': 'position:fixed;left:100px;top:90px'},
          [
            button(id: 'menu-final-focus', [.text('Return here')]),
            SdkMenu(
              id: 'custom-menu-position',
              label: 'Tools',
              controller: c,
              side: PopupSide.right,
              gap: 12,
              alignOffset: 5,
              arrowBuilder: (_) => .text('Arrow'),
              itemBuilder: (item, active, checked) =>
                  strong([.text(item.label)]),
              finalFocusSelector: '#menu-final-focus',
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final opener = web.document.getElementById(
        'custom-menu-position-trigger',
      ) as web.HTMLElement;
      opener.focus();
      opener.click();
      await pumpEventQueue();
      final panel = web.document.getElementById('custom-menu-position-popup')!;
      final item = panel.querySelector('[role=menuitem]')!;
      expect(item.getAttribute('aria-label'), 'Save report');
      expect(item.querySelector('strong')?.textContent, 'Save report');
      expect(
        panel
            .querySelector('[data-slot=menu-arrow]')
            ?.getAttribute('data-side'),
        'right',
      );
      expect(
        panel.getBoundingClientRect().left,
        closeTo(opener.getBoundingClientRect().right + 12, 1),
      );
      expect(
        panel.getBoundingClientRect().top,
        closeTo(opener.getBoundingClientRect().top + 5, 1),
      );
      item.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
        ),
      );
      await pumpEventQueue();
      expect(c.open, false);
      expect(web.document.activeElement?.id, 'menu-final-focus');
    },
  );

  testClient(
    'modal menubar keeps its triggers usable while making other content inert',
    (tester) async {
      final first = SdkMenuController(const [MenuEntry('one', 'One')]);
      final second = SdkMenuController(const [MenuEntry('two', 'Two')]);
      final bar = MenubarController([
        MenubarEntry('first', 'First', first, shortcut: 'ctrl+f'),
        MenubarEntry('second', 'Second', second),
      ], modality: MenuModality.modal);
      tester.pumpComponent(
        div([
          button(id: 'outside-group', [.text('Outside')]),
          SdkMenubar(id: 'bar', label: 'Bar', controller: bar),
        ]),
      );
      bar.activate('first', openMenu: true);
      await pumpEventQueue();
      final outside = web.document.getElementById('outside-group')!;
      expect(outside.closest('[inert]'), isNotNull);
      final sibling =
          web.document.getElementById('bar-second-trigger') as web.HTMLElement;
      expect(sibling.closest('[inert]'), isNull);
      sibling.dispatchEvent(
        web.PointerEvent('pointerdown', web.PointerEventInit(bubbles: true)),
      );
      sibling.click();
      await pumpEventQueue();
      expect((first.open, second.open, bar.open), (false, true, 'second'));
      web.document.activeElement!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 'f',
            ctrlKey: true,
            cancelable: true,
            bubbles: true,
          ),
        ),
      );
      await pumpEventQueue();
      expect((first.open, second.open, bar.open), (true, false, 'first'));
      first.setOpen(false);
      await pumpEventQueue();
      expect(outside.closest('[inert]'), isNull);
      bar.dispose();
    },
  );

  testClient(
    'menu keeps the last submenu inert during CSS exit and completes once',
    (tester) async {
      final c = SdkMenuController(const [
        MenuEntry(
          'edit',
          'Edit',
          kind: MenuEntryKind.submenu,
          children: [MenuEntry('paste', 'Paste')],
        ),
      ]);
      final completed = <bool>[];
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
          SdkMenu(
            id: 'testmenu',
            label: 'Actions',
            controller: c,
            onOpenChangeComplete: completed.add,
          ),
        ]),
      );
      c.setOpen(true);
      await pumpEventQueue();
      c.enter('edit');
      await pumpEventQueue();
      expect(completed, [true]);
      c.setOpen(false);
      await pumpEventQueue();
      final nodes = web.document.querySelectorAll('[data-slot=menu-content]');
      expect(nodes.length, 2);
      for (var i = 0; i < nodes.length; i++) {
        final node = nodes.item(i)! as web.HTMLElement;
        expect(node.hasAttribute('inert'), true);
        for (final a in node.getAnimations().toDart) {
          a.finish();
        }
      }
      await pumpEventQueue();
      expect(completed, [true, false]);
      expect(web.document.querySelector('[data-slot=menu-content]'), isNull);
    },
  );

  testClient(
    'a detached menu anchor takes over payload and receives focus after selection',
    (tester) async {
      Object? chosen;
      late final SdkMenuController c;
      c = SdkMenuController(
        const [
          MenuEntry(
            'files',
            'File commands',
            kind: MenuEntryKind.submenu,
            children: [MenuEntry('save', 'Save')],
          ),
        ],
        onAction: (_) {
          chosen = c.payload;
        },
      );
      tester.pumpComponent(
        div([
          SdkMenu(id: 'tools', label: 'First', payload: 'first', controller: c),
          SdkMenuTrigger(
            id: 'other',
            menuId: 'tools',
            controller: c,
            payload: 'other',
            child: .text('Other'),
          ),
        ]),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      el('tools-trigger').click();
      await pumpEventQueue();
      el('tools-entry-files').click();
      await pumpEventQueue();
      el('other').focus();
      el('other').click();
      await pumpEventQueue();
      expect(c.payload, 'other');
      expect(c.path, ['files']);
      expect(web.document.activeElement, el('tools-entry-save'));
      expect(el('tools-trigger').getAttribute('aria-expanded'), 'false');
      expect(el('other').getAttribute('aria-expanded'), 'true');
      el('tools-entry-save').click();
      await pumpEventQueue();
      expect(chosen, 'other');
      expect(web.document.activeElement?.id, 'other');
    },
  );

  testClient(
    'sheet presents one level in a native modal and restores its trigger',
    (tester) async {
      final c = SdkMenuController(const [
        MenuEntry(
          'more',
          'More',
          kind: MenuEntryKind.submenu,
          children: [MenuEntry('print', 'Print')],
        ),
      ]);
      tester.pumpComponent(
        SdkMenu(
          id: 'sheet',
          label: 'Tools',
          controller: c,
          presentation: PopupPresentation.sheet,
        ),
      );
      await pumpEventQueue();
      final trigger =
          web.document.getElementById('sheet-trigger') as web.HTMLButtonElement;
      trigger.click();
      await pumpEventQueue();
      final layer =
          web.document.getElementById('sheet-layer') as web.HTMLDialogElement;
      expect(layer.matches(':modal'), true);
      (web.document.getElementById('sheet-entry-more') as web.HTMLElement)
          .click();
      await pumpEventQueue();
      expect(layer.querySelectorAll('[role=menu]').length, 1);
      expect(layer.textContent, contains('Back'));
      expect(
        layer.querySelector('[role=menu]')!.getAttribute('aria-label'),
        'More',
      );
      layer.dispatchEvent(web.Event('cancel'));
      await pumpEventQueue();
      expect(c.path, isEmpty);
      layer.dispatchEvent(web.Event('cancel'));
      await pumpEventQueue();
      expect(web.document.activeElement, trigger);
    },
  );

  testClient(
    'custom and virtual menu anchors keep the detached opener as the panel name',
    (tester) async {
      final c = SdkMenuController(const [MenuEntry('run', 'Run')]);
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      tester.pumpComponent(
        div([
          div(
            id: 'target',
            attributes: {
              'style':
                  'position:fixed;left:45px;top:50px;width:25px;height:20px',
            },
            [],
          ),
          SdkMenu(
            id: 'anchored',
            label: 'Actions',
            anchorSelector: '#target',
            controller: c,
          ),
          SdkMenuTrigger(
            id: 'opener',
            menuId: 'anchored',
            controller: c,
            child: .text('Open'),
          ),
        ]),
      );
      await pumpEventQueue();
      el('opener').focus();
      el('opener').click();
      await pumpEventQueue();
      final popup = el('anchored-popup');
      expect(popup.getAttribute('aria-labelledby'), 'opener');
      expect(popup.getBoundingClientRect().x, 45);
      expect(popup.getBoundingClientRect().y, 70);
      el('target').style.top = '80px';
      await pumpEventQueue();
      expect(popup.getBoundingClientRect().y, 100);
      c.show(
        payload: 'selection',
        anchor: (x: 120, y: 70, width: 25, height: 15),
      );
      await pumpEventQueue();
      expect(popup.getBoundingClientRect().x, 120);
      expect(popup.getBoundingClientRect().y, 85);
      expect(popup.getAttribute('aria-labelledby'), 'opener');
      el('anchored-entry-run').click();
      await pumpEventQueue();
      expect(web.document.activeElement, el('opener'));
    },
  );

  testClient(
    'context menu anchors to the pointer and its submenu anchors to the parent item',
    (tester) async {
      final c = SdkMenuController(const [
        MenuEntry(
          'more',
          'More',
          kind: MenuEntryKind.submenu,
          children: [MenuEntry('save', 'Save')],
        ),
        MenuEntry(
          'copy',
          'Copy',
          kind: MenuEntryKind.checkbox,
          closeOnSelect: false,
        ),
      ]);
      tester.pumpComponent(
        SdkMenu(
          id: 'actions',
          label: 'Actions',
          controller: c,
          contextTrigger: true,
        ),
      );
      await pumpEventQueue();
      web.HTMLElement element(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      element('actions-trigger').dispatchEvent(
        web.MouseEvent(
          'contextmenu',
          web.MouseEventInit(clientX: 120, clientY: 160, cancelable: true),
        ),
      );
      await pumpEventQueue();
      final root = element('actions-popup').getBoundingClientRect();
      expect(root.x, 120);
      expect(root.y, 160);
      element('actions-entry-more').click();
      await pumpEventQueue();
      final parent = element('actions-entry-more').getBoundingClientRect(),
          child = element('actions-popup-1').getBoundingClientRect();
      expect(child.x, closeTo(parent.right, 1));
      expect(child.y, closeTo(parent.top, 1));
      expect(web.document.activeElement, element('actions-entry-save'));
      element('actions-entry-copy').click();
      await pumpEventQueue();
      expect(c.path, isEmpty);
      expect(c.checked(c.entries.last), true);
      c.setOpen(false);
      await pumpEventQueue();
      element('actions-trigger').dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'F10', shiftKey: true),
        ),
      );
      await pumpEventQueue();
      expect(
        element('actions-popup').getBoundingClientRect().top,
        element('actions-trigger').getBoundingClientRect().bottom,
      );
    },
  );
}
