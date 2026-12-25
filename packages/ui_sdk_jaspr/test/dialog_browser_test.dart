@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'dart:async';
import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

@JS('Object.defineProperty')
external JSObject _defineEventProperty(
  JSObject obj,
  String key,
  JSObject descriptor,
);

void main() {
  testClient('a reduced-motion scroll drawer fades and settles between snaps', (
    tester,
  ) async {
    final window = web.window as JSObject;
    final match = window['matchMedia']! as JSFunction;
    window['matchMedia'] =
        ((JSString query) => query.toDart == '(prefers-reduced-motion: reduce)'
                ? {'matches': true}.jsify()
                : match.callAsFunction(window, query))
            .toJS;
    addTearDown(() => window['matchMedia'] = match);
    const low = DrawerSnap.pixels(120), high = DrawerSnap.pixels(280);
    final controller = DrawerController<void, void>(points: [low, high]);
    final completed = <bool>[];
    tester.pumpComponent(
      SdkDrawer<void, void>(
        id: 'reduced-drawer',
        title: 'Preview',
        driver: DrawerDriver.scrollSnap,
        controller: controller,
        onOpenChangeComplete: completed.add,
        content: (_) => div([]),
      ),
    );
    await pumpEventQueue();
    controller.open();
    await pumpEventQueue();
    final panel = web.document.getElementById('reduced-drawer')!;
    final viewport =
        panel.querySelector('[data-slot=drawer-viewport]') as web.HTMLElement;
    expect(panel.getAnimations().toDart, isNotEmpty);
    expect(viewport.scrollTop, closeTo(120, 1));
    await Future<void>.delayed(const Duration(milliseconds: 220));
    expect(completed, [true]);
    controller.setSnap(high);
    await pumpEventQueue();
    expect(viewport.scrollTop, lessThan(280));
    await Future<void>.delayed(const Duration(milliseconds: 260));
    expect(viewport.scrollTop, closeTo(280, 1));
    controller.close();
    await pumpEventQueue();
    expect(panel.getAnimations().toDart, isNotEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 220));
    expect(completed, [true, false]);
  });

  testClient('a dialog retains focus when an editor becomes disabled', (
    tester,
  ) async {
    final controller = DialogController<void, void>();
    tester.pumpComponent(
      SdkDialog<void, void>(
        id: 'editor-recovery',
        title: 'Editors',
        controller: controller,
        initialFocusSelector: '#first-editor',
        content: (_) =>
            div([input(id: 'first-editor'), input(id: 'second-editor')]),
      ),
    );
    controller.open();
    await pumpEventQueue();
    final focused = web.document.activeElement as web.HTMLInputElement;
    expect(focused.id, 'first-editor');
    focused.disabled = true;
    await pumpEventQueue();
    expect(web.document.activeElement?.id, 'second-editor');
    expect(controller.isOpen, isTrue);
  });

  testClient('a dialog viewport scrolls tall content over the page', (
    tester,
  ) async {
    final c = DialogController<void, void>();
    tester.pumpComponent(
      SdkDialog<void, void>(
        id: 'preview-viewport',
        title: 'Preview',
        controller: c,
        scrollViewport: true,
        focusPanelOnOpen: true,
        content: (_) =>
            div(id: 'long-content', attributes: {'style': 'height:200vh'}, []),
      ),
    );
    await pumpEventQueue();
    c.open();
    await pumpEventQueue();
    final viewport = web.document.getElementById(
      'preview-viewport',
    ) as web.HTMLDialogElement;
    expect(viewport.getAttribute('data-slot'), 'dialog-viewport');
    expect(viewport.querySelector('[data-viewport] #long-content'), isNotNull);
    expect(viewport.scrollHeight, greaterThan(viewport.clientHeight));
    viewport.scrollTop = 100;
    expect(viewport.scrollTop, 100);
    final content = web.document.getElementById('long-content')!;
    void press(web.Element element) {
      for (final type in ['pointerdown', 'click']) {
        element.dispatchEvent(
          web.MouseEvent(type, web.MouseEventInit(bubbles: true)),
        );
      }
    }

    press(content);
    expect(c.isOpen, isTrue);
    press(viewport);
    expect(c.isOpen, isFalse);
  });

  testClient(
    'pointer drawer handle applies mouse and touch travel only beyond the configured slop',
    (tester) async {
      const low = DrawerSnap.pixels(100), high = DrawerSnap.pixels(280);
      final c = DrawerController<void, void>(
        points: [low, high],
        physics: const DrawerPhysics(mouseSlop: 5, touchSlop: 12),
      );
      tester.pumpComponent(
        SdkDrawer<void, void>(
          id: 'logs',
          title: 'Logs',
          trigger: 'Open logs',
          driver: DrawerDriver.pointer,
          controller: c,
          content: (_) => div([]),
        ),
      );
      await pumpEventQueue();
      c.open();
      await pumpEventQueue();
      final handle = web.document.querySelector('[data-slot=drawer-handle]')!;
      for (final (kind, slop) in [('mouse', 5), ('touch', 12)]) {
        void send(String type, int x, int y) =>
            (type == 'pointerdown' ? handle : web.document).dispatchEvent(
              web.PointerEvent(
                type,
                web.PointerEventInit(
                  pointerId: 3,
                  pointerType: kind,
                  isPrimary: true,
                  bubbles: true,
                  buttons: 1,
                  button: 0,
                  clientX: x,
                  clientY: y,
                ),
              ),
            );
        send('pointerdown', 10, 100);
        send('pointermove', 10, 101 - slop);
        expect(c.dragging, false);
        send('pointermove', 10, 90 - slop);
        expect(c.extent, 110);
        send('pointercancel', 10, 90 - slop);
        expect(c.extent, 100);
      }
    },
  );
  testClient(
    'pointer down catches the drawer at the current CSS transition height',
    (tester) async {
      final c = DrawerController<void, void>(
        points: const [DrawerSnap.pixels(120), DrawerSnap.pixels(300)],
      );
      tester.pumpComponent(
        SdkDrawer<void, void>(
          id: 'logs',
          title: 'Logs',
          trigger: 'Open logs',
          driver: DrawerDriver.pointer,
          controller: c,
          content: (_) => div([]),
        ),
      );
      await pumpEventQueue();
      c.open();
      await pumpEventQueue();
      final panel = web.document.getElementById('logs')!;
      c.startDrag();
      c.dragBy(-110);
      await pumpEventQueue();
      expect(panel.getBoundingClientRect().height, closeTo(230, 1));
      c.endDrag(cancel: true);
      await pumpEventQueue();
      final spring = panel.getAnimations().toDart.single;
      spring.pause();
      spring.currentTime = 50.toJS;
      final shown = panel.getBoundingClientRect().height;
      expect(shown, inExclusiveRange(120, 230));
      final handle = panel.querySelector('[data-slot=drawer-handle]')!;
      void send(String type, int y) => handle.dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            bubbles: true,
            pointerType: 'mouse',
            pointerId: 2,
            button: 0,
            buttons: 1,
            clientY: y,
          ),
        ),
      );
      send('pointerdown', 100);
      expect(c.dragging, true);
      expect(c.extent, closeTo(shown, 1));
      send('pointermove', 99);
      expect(c.extent, closeTo(shown + 1, 1));
      send('pointercancel', 99);
      expect(c.extent, 120);
    },
  );
  testClient(
    'a drawer release uses coalesced pen samples to distinguish a late flick',
    (tester) async {
      const low = DrawerSnap.pixels(100), high = DrawerSnap.pixels(300);
      final c = DrawerController<void, void>(
        points: [low, high],
        physics: const DrawerPhysics(minFlingVelocity: 1),
      );
      tester.pumpComponent(
        SdkDrawer<void, void>(
          id: 'logs',
          title: 'Logs',
          trigger: 'Open logs',
          driver: DrawerDriver.pointer,
          controller: c,
          content: (_) => div([]),
        ),
      );
      await pumpEventQueue();
      c.open();
      await pumpEventQueue();
      final handle = web.document.querySelector('[data-slot=drawer-handle]')!;
      web.PointerEvent pen(String type, int time, int y) {
        final event = web.PointerEvent(
          type,
          web.PointerEventInit(
            button: 0,
            buttons: 1,
            bubbles: true,
            isPrimary: true,
            pointerType: 'pen',
            pointerId: 6,
            clientY: y,
          ),
        );
        _defineEventProperty(
          event,
          'timeStamp',
          {'value': time}.jsify()! as JSObject,
        );
        return event;
      }

      void drag(bool withHistory) {
        handle.dispatchEvent(pen('pointerdown', 0, 100));
        final move = pen('pointermove', 30, 78);
        if (withHistory) {
          move.setProperty(
            'getCoalescedEvents'.toJS,
            (() => [
              pen('pointermove', 15, 100),
              pen('pointermove', 20, 100),
              pen('pointermove', 25, 96),
            ].toJS).toJS,
          );
        }
        web.document.dispatchEvent(move);
        expect(c.extent, 114);
        web.document.dispatchEvent(pen('pointerup', 30, 78));
      }

      drag(false);
      expect(c.snap, low);
      drag(true);
      expect(c.snap, high);
    },
  );
  for (final popover in [false, true]) {
    testClient(
      'an outside field keeps focus when a nonmodal popup closes (popover=$popover)',
      (tester) async {
        final c = PopoverController<void, void>(controlledOpen: false);
        Component editor(void _) => input(id: 'inside');
        tester.pumpComponent(
          div([
            input(id: 'outside-field'),
            button(id: 'preferred', [.text('Preferred return')]),
            if (popover)
              SdkPopover<void, void>(
                id: 'preview',
                label: 'Preview',
                trigger: 'Open',
                controller: c,
                initialFocusSelector: '#inside',
                finalFocusSelector: '#preferred',
                content: editor,
              )
            else
              SdkDialog<void, void>(
                id: 'preview',
                title: 'Preview',
                modal: false,
                controller: c,
                initialFocusSelector: '#inside',
                finalFocusSelector: '#preferred',
                content: editor,
              ),
          ]),
        );
        await pumpEventQueue();
        c.syncOpen(true);
        await pumpEventQueue();
        expect(web.document.activeElement?.id, 'inside');
        final outside =
            web.document.getElementById('outside-field') as web.HTMLElement;
        outside.focus();
        c.syncOpen(false);
        await pumpEventQueue();
        expect(web.document.activeElement, outside);
      },
    );
  }
  for (final family in [
    'dialog',
    'drawer',
    'nonmodal dialog',
    'modal popover',
    'popover',
  ]) {
    testClient(
      'a closing $family releases focus throughout its exit animation',
      (tester) async {
        final owner = DrawerController<void, void>(controlledOpen: false);
        final popover = PopoverController<void, void>(controlledOpen: false);
        final isPopover = family.endsWith('popover');
        final modal = family != 'popover' && family != 'nonmodal dialog';
        final openSelector = modal
            ? ':modal'
            : isPopover
            ? ':popover-open'
            : '[open]';
        final sync = isPopover ? popover.syncOpen : owner.syncOpen;
        final next = PopoverController<void, void>();
        final completed = <bool>[];
        Component editor(void _) => input(id: 'inside');
        tester.pumpComponent(
          div([
            Component.element(
              tag: 'style',
              children: [
                .text(
                  '@keyframes sdkExit {to{opacity:0}} #outgoing:is([open],:popover-open)[data-closed]{animation:sdkExit 10s linear}',
                ),
              ],
            ),
            button(id: 'after', [.text('Next step')]),
            if (isPopover)
              SdkPopover<void, void>(
                id: 'outgoing',
                label: 'Edit',
                trigger: 'Open',
                controller: popover,
                modal: modal,
                initialFocusSelector: '#inside',
                finalFocusSelector: '#after',
                onOpenChangeComplete: completed.add,
                content: editor,
              )
            else if (family == 'drawer')
              SdkDrawer<void, void>(
                id: 'outgoing',
                title: 'Edit',
                trigger: 'Open',
                controller: owner,
                finalFocusSelector: '#after',
                initialFocusSelector: '#inside',
                onOpenChangeComplete: completed.add,
                content: editor,
              )
            else
              SdkDialog<void, void>(
                modal: modal,
                id: 'outgoing',
                title: 'Edit',
                trigger: 'Open',
                controller: owner,
                finalFocusSelector: '#after',
                initialFocusSelector: '#inside',
                onOpenChangeComplete: completed.add,
                content: editor,
              ),
            SdkPopover<void, void>(
              id: 'next',
              label: 'More',
              trigger: 'Continue',
              controller: next,
              initialFocusSelector: '#action',
              content: (_) => input(id: 'action'),
            ),
          ]),
        );
        await pumpEventQueue();
        sync(true);
        await pumpEventQueue();
        final panel = web.document.getElementById('outgoing')!;
        expect(panel.matches(openSelector), isTrue);
        sync(false);
        next.open();
        await pumpEventQueue();
        expect(panel.hasAttribute('inert'), isTrue);
        expect(web.document.activeElement?.id, 'action');
        expect(completed, [true]);
        panel.getAnimations().toDart.single.finish();
        await pumpEventQueue();
        expect(completed, [true, false]);
        expect(panel.matches('[open],:popover-open'), isFalse);
        expect(web.document.activeElement?.id, 'action');
        next.close();
        sync(true);
        await pumpEventQueue();
        sync(false);
        await pumpEventQueue();
        expect(web.document.activeElement?.id, 'after');
        sync(true);
        await pumpEventQueue();
        expect(panel.matches(openSelector), isTrue);
        expect(web.document.activeElement?.id, 'inside');
        expect(completed, [true, false, true, true]);
        sync(false);
        sync(true);
        await pumpEventQueue();
        expect(panel.matches(openSelector), isTrue);
        expect(panel.hasAttribute('inert'), isFalse);
        expect(web.document.activeElement?.id, 'inside');
        expect(completed, [true, false, true, true, true]);
      },
    );
  }
  for (final chosen in [false, true]) {
    testClient(
      'controlled dialog remembers a touch opener (explicit editor=$chosen)',
      (tester) async {
        final c = DialogController<void, void>(controlledOpen: false);
        tester.pumpComponent(
          SdkDialog<void, void>(
            id: 'preview',
            title: 'Preview',
            trigger: 'Open',
            controller: c,
            initialFocusSelector: chosen ? '#entry' : null,
            content: (_) => input(id: 'entry'),
          ),
        );
        await pumpEventQueue();
        final trigger =
            web.document.getElementById('preview-trigger') as web.HTMLElement;
        for (final source in [ChangeSource.touch, ChangeSource.keyboard]) {
          withChangeSource(source, () => trigger.click());
          c.syncOpen(true);
          await pumpEventQueue();
          expect(
            web.document.activeElement?.id,
            source == ChangeSource.touch && !chosen ? 'preview' : 'entry',
          );
          c.syncOpen(false);
          await pumpEventQueue();
        }
      },
    );
  }
  for (final drawer in [false, true]) {
    testClient('keyboard opening can focus the panel itself (drawer=$drawer)', (
      tester,
    ) async {
      final c = DrawerController<void, void>();
      Component content(void _) =>
          input(id: 'editor', attributes: {'autofocus': ''});
      tester.pumpComponent(
        drawer
            ? SdkDrawer<void, void>(
                id: 'panel',
                title: 'Edit',
                trigger: 'Open',
                controller: c,
                focusPanelOnOpen: true,
                content: content,
              )
            : SdkDialog<void, void>(
                id: 'panel',
                title: 'Edit',
                trigger: 'Open',
                controller: c,
                focusPanelOnOpen: true,
                content: content,
              ),
      );
      await pumpEventQueue();
      final trigger =
          web.document.getElementById('panel-trigger') as web.HTMLElement;
      trigger.focus();
      withChangeSource(ChangeSource.keyboard, () => trigger.click());
      await pumpEventQueue();
      expect(web.document.activeElement?.id, 'panel');
      c.close();
      await pumpEventQueue();
      expect(web.document.activeElement, trigger);
    });
    testClient(
      'closing returns focus to the button that opened it, though a field '
      'took focus as it mounted (drawer=$drawer)',
      (tester) async {
        final c = DrawerController<void, void>();
        Component content(void _) =>
            input(id: 'goal', attributes: {'autofocus': ''});
        tester.pumpComponent(
          div([
            button(id: 'from-state', onClick: () => c.open(), [
              .text('Open from state'),
            ]),
            drawer
                ? SdkDrawer<void, void>(
                    id: 'goals',
                    title: 'Goals',
                    controller: c,
                    content: content,
                  )
                : SdkDialog<void, void>(
                    id: 'goals',
                    title: 'Goals',
                    controller: c,
                    content: content,
                  ),
          ]),
        );
        await pumpEventQueue();
        final opener =
            web.document.getElementById('from-state') as web.HTMLElement;
        opener
          ..focus()
          ..click();
        await pumpEventQueue();
        expect(web.document.activeElement?.id, 'goal');
        web.document.activeElement!.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(
              key: 'Escape',
              bubbles: true,
              cancelable: true,
            ),
          ),
        );
        await pumpEventQueue();
        expect(c.isOpen, isFalse);
        expect(web.document.activeElement, opener);
        opener
          ..focus()
          ..click();
        await pumpEventQueue();
        expect(web.document.activeElement?.id, 'goal');
        (web.document.querySelector(
          '#goals [data-dialog-close]',
        ) as web.HTMLElement).click();
        await pumpEventQueue();
        expect(c.isOpen, isFalse);
        expect(web.document.activeElement, opener);
      },
    );
    for (final returnFocus in [true, false]) {
      testClient(
        'dialog focus targets work on close and unmount (drawer=$drawer, return=$returnFocus)',
        (tester) async {
          final c = DrawerController<void, void>();
          final next = web.HTMLButtonElement();
          final initial = PopupFocusTarget.resolve(
            () => web.document.getElementById('editor') as web.HTMLElement?,
          );
          final destination = PopupFocusTarget.element(next);
          var visible = true;
          late void Function() remove;
          Component content(void _) => div([
            button([.text('First')]),
            input(id: 'editor'),
          ]);
          tester.pumpComponent(
            StatefulBuilder(
              builder: (_, setState) {
                remove = () => setState(() => visible = false);
                return div([
                  div(id: 'outside', []),
                  if (visible && drawer)
                    SdkDrawer<void, void>(
                      id: 'panel',
                      title: 'Preview',
                      trigger: 'Open',
                      controller: c,
                      content: content,
                      focusPanelOnOpen: true,
                      initialFocusTarget: initial,
                      returnFocus: returnFocus,
                      finalFocusTarget: destination,
                    )
                  else if (visible)
                    SdkDialog<void, void>(
                      id: 'panel',
                      title: 'Preview',
                      trigger: 'Open',
                      controller: c,
                      content: content,
                      focusPanelOnOpen: true,
                      initialFocusTarget: initial,
                      returnFocus: returnFocus,
                      finalFocusTarget: destination,
                    ),
                ]);
              },
            ),
          );
          await pumpEventQueue();
          final outside =
              web.document
                  .getElementById('outside')!
                  .attachShadow(web.ShadowRootInit(mode: 'open'))
                ..appendChild(next);
          for (final unmount in [false, true]) {
            (web.document.getElementById('panel-trigger') as web.HTMLElement)
                .click();
            await pumpEventQueue();
            expect(web.document.activeElement?.id, 'editor');
            if (unmount) {
              remove();
            } else {
              c.close();
            }
            await pumpEventQueue();
            expect(outside.activeElement, returnFocus ? next : isNull);
          }
        },
      );
    }
  }
  for (final controlled in [false, true]) {
    testClient(
      'a dialog shortcut returns to the editor selection (controlled=$controlled)',
      (tester) async {
        final c = DialogController<void, void>(
          controlledOpen: controlled ? false : null,
        );
        tester.pumpComponent(
          div([
            div(
              id: 'author',
              attributes: {'contenteditable': 'true'},
              [.text('abcdefgh')],
            ),
            SdkDialog<void, void>(
              id: 'preview',
              title: 'Preview',
              trigger: 'Open',
              triggerShortcut: 'Control+i',
              controller: c,
              initialFocusSelector: '#popup-input',
              content: (_) => input(id: 'popup-input'),
            ),
          ]),
        );
        await pumpEventQueue();
        final editor = web.document.getElementById('author') as web.HTMLElement;
        final text = editor.firstChild!;
        editor.focus();
        final selection = web.document.getSelection()!;
        selection.setBaseAndExtent(text, 2, text, 7);
        editor.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(
              key: 'i',
              ctrlKey: true,
              bubbles: true,
              cancelable: true,
            ),
          ),
        );
        if (controlled) {
          expect(c.isOpen, isFalse);
          expect(web.document.activeElement, editor);
          c.syncOpen(true);
        }
        await pumpEventQueue();
        expect(web.document.activeElement?.id, 'popup-input');
        selection.removeAllRanges();
        c.close();
        if (controlled) c.syncOpen(false);
        await pumpEventQueue();
        expect(web.document.activeElement, editor);
        expect((selection.anchorOffset, selection.focusOffset), (2, 7));
      },
    );
  }
  for (final popover in [false, true]) {
    testClient(
      'removing an open popup returns focus to its surviving detached trigger (popover=$popover)',
      (tester) async {
        final dialog = DialogController<void, void>();
        final preview = PopoverController<void, void>();
        var visible = true;
        late void Function() remove;
        tester.pumpComponent(
          StatefulBuilder(
            builder: (_, setState) {
              remove = () => setState(() => visible = false);
              return div([
                if (popover)
                  SdkPopoverTrigger<void, void>(
                    id: 'owner',
                    popoverId: 'panel',
                    controller: preview,
                    child: .text('Inspect'),
                  )
                else
                  SdkDialogTrigger<void, void>(
                    id: 'owner',
                    dialogId: 'panel',
                    controller: dialog,
                    label: 'Inspect',
                  ),
                if (visible && popover)
                  SdkPopover<void, void>(
                    id: 'panel',
                    trigger: 'Primary',
                    label: 'Preview',
                    controller: preview,
                    content: (_) => input(id: 'editor'),
                  ),
                if (visible && !popover)
                  SdkDialog<void, void>(
                    id: 'panel',
                    title: 'Preview',
                    controller: dialog,
                    content: (_) => input(id: 'editor'),
                  ),
              ]);
            },
          ),
        );
        await pumpEventQueue();
        final owner = web.document.getElementById('owner') as web.HTMLElement;
        owner.focus();
        owner.click();
        await pumpEventQueue();
        (web.document.getElementById('editor') as web.HTMLElement).focus();
        remove();
        await pumpEventQueue();
        expect(web.document.getElementById('panel'), isNull);
        expect(web.document.activeElement, owner);
      },
    );
  }
  testClient('popup removal keeps focus in a replacement dialog', (
    tester,
  ) async {
    final preview = PopoverController<void, void>();
    final dialog = DialogController<void, void>(initialOpen: true);
    bool replaced = false;
    late void Function() replace;
    tester.pumpComponent(
      StatefulBuilder(
        builder: (_, setState) {
          replace = () => setState(() => replaced = true);
          return div([
            button(id: 'preferred', [.text('Final focus')]),
            if (!replaced)
              SdkPopover<void, void>(
                id: 'preview',
                trigger: 'Open',
                label: 'Preview',
                controller: preview,
                finalFocusSelector: '#preferred',
                content: (_) => input(id: 'old-input'),
              )
            else
              SdkDialog<void, void>(
                id: 'replacement',
                title: 'Replacement',
                controller: dialog,
                initialFocusSelector: '#new-input',
                content: (_) => input(id: 'new-input'),
              ),
          ]);
        },
      ),
    );
    preview.open();
    await pumpEventQueue();
    (web.document.getElementById('old-input') as web.HTMLElement).focus();
    replace();
    await pumpEventQueue();
    expect(web.document.activeElement?.id, 'new-input');
    dialog.close();
  });
  testClient('a trap recovers when native Tab skips the remaining controls', (
    tester,
  ) async {
    final c = DialogController<void, void>(initialOpen: true);
    tester.pumpComponent(
      SdkDialog<void, void>(
        id: 'wrap',
        title: 'Dialog',
        controller: c,
        modal: false,
        trapFocus: true,
        content: (_) => div([input(id: 'first'), input(id: 'middle')]),
      ),
    );
    await pumpEventQueue();
    final panel = web.document.getElementById('wrap')!;
    final middle = panel.querySelector('#middle') as web.HTMLElement;
    final first = panel.querySelector('#first');
    final last = panel.querySelector('[data-dialog-close]');
    void skippedTab({bool backwards = false}) {
      middle.focus();
      final e = web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(
          key: 'Tab',
          shiftKey: backwards,
          bubbles: true,
          cancelable: true,
        ),
      );
      middle.dispatchEvent(e);
      expect(e.defaultPrevented, isFalse);
      middle.blur();
    }

    for (final backwards in [false, true]) {
      skippedTab(backwards: backwards);
      await pumpEventQueue();
      expect(web.document.activeElement, backwards ? last : first);
    }
    skippedTab();
    c.close();
    await pumpEventQueue();
    expect(panel.contains(web.document.activeElement), isFalse);
  });
  testClient(
    'native modal dialog wraps Tab before focus reaches the browser chrome',
    (tester) async {
      final c = DialogController<void, void>(initialOpen: true);
      tester.pumpComponent(
        SdkDialog<void, void>(
          id: 'wrap',
          title: 'Dialog',
          controller: c,
          content: (_) => input(id: 'first'),
        ),
      );
      await pumpEventQueue();
      final panel = web.document.getElementById('wrap')!;
      expect(panel.matches(':modal'), isTrue);
      final first = panel.querySelector('#first') as web.HTMLElement;
      final close =
          panel.querySelector('[data-dialog-close]') as web.HTMLElement;
      close.focus();
      for (final backwards in [false, true]) {
        final event = web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 'Tab',
            shiftKey: backwards,
            bubbles: true,
            cancelable: true,
          ),
        );
        web.document.activeElement!.dispatchEvent(event);
        expect(event.defaultPrevented, isTrue);
        expect(web.document.activeElement, backwards ? close : first);
      }
      c.close();
    },
  );
  testClient(
    'focus-only dialog wraps Tab, updates live and delivers outside presses',
    (tester) async {
      final c = DialogController<void, void>();
      var trap = true, presses = 0;
      late void Function() toggle;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            toggle = () => setState(() => trap = !trap);
            return div([
              button(id: 'outside', onClick: () => presses++, [
                .text('Outside'),
              ]),
              SdkDialog<void, void>(
                id: 'trap',
                title: 'Focus',
                controller: c,
                modal: false,
                trapFocus: trap,
                content: (_) => div([
                  button(
                    id: 'later',
                    attributes: {'tabindex': '2'},
                    [.text('Later')],
                  ),
                  button(
                    id: 'first',
                    attributes: {'tabindex': '1'},
                    [.text('First')],
                  ),
                  button(disabled: true, [.text('Disabled')]),
                  button(id: 'normal', [.text('Normal')]),
                ]),
              ),
            ]);
          },
        ),
      );
      final session = c.open();
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final panel = el('trap');
      expect(panel.matches(':modal,[aria-modal]'), isFalse);
      expect(
        web.document.documentElement!.getAttribute('style') ?? '',
        isNot(contains('overflow: hidden')),
      );
      final last =
          panel.querySelector('[data-dialog-close]') as web.HTMLElement;
      bool tab({bool back = false}) {
        final event = web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 'Tab',
            shiftKey: back,
            bubbles: true,
            cancelable: true,
          ),
        );
        web.document.activeElement!.dispatchEvent(event);
        return event.defaultPrevented;
      }

      last.focus();
      expect(tab(), isTrue);
      expect(web.document.activeElement, el('first'));
      expect(tab(), isTrue);
      expect(web.document.activeElement, el('later'));
      el('first').focus();
      expect(tab(back: true), isTrue);
      expect(web.document.activeElement, last);
      toggle();
      await pumpEventQueue();
      expect(tab(), isFalse);
      toggle();
      await pumpEventQueue();
      expect(c.isOpen, isTrue);
      final outside = el('outside');
      outside.dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(bubbles: true, cancelable: true),
        ),
      );
      outside.click();
      expect(presses, 1);
      expect((await session!).reason, PopupReason.outsidePress);
    },
  );

  testClient(
    'a focus-only dialog can keep outside clicks and takes Escape from the page',
    (tester) async {
      final c = DialogController<void, void>(
        initialOpen: true,
        closeOnOutsidePress: false,
      );
      tester.pumpComponent(
        div([
          button(id: 'background', [.text('Page')]),
          SdkDialog<void, void>(
            id: 'trap-only',
            title: 'Dialog',
            trapFocus: true,
            controller: c,
            content: (_) => .text('Panel'),
          ),
        ]),
      );
      await pumpEventQueue();
      final outside =
          web.document.getElementById('background') as web.HTMLElement;
      outside.dispatchEvent(
        web.PointerEvent('pointerdown', web.PointerEventInit(bubbles: true)),
      );
      outside.focus();
      expect(web.document.activeElement, outside);
      expect(c.isOpen, isTrue);
      outside.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
        ),
      );
      expect(c.isOpen, isFalse);
    },
  );

  for (final popover in [false, true]) {
    for (final openNext in [false, true]) {
      testClient(
        'owner close reads the new focus target unless another popup opens '
        '(popover=$popover, next=$openNext)',
        (tester) async {
          final first = PopoverController<void, void>(controlledOpen: false);
          final next = PopoverController<void, void>();
          var selector = '#old-target';
          final visits = <String>[];
          tester.pumpComponent(
            StatefulBuilder(
              builder: (_, setState) {
                Component content(void _) => button(
                  id: 'finish',
                  onClick: () {
                    first.syncOpen(false);
                    setState(() => selector = '#new-target');
                    if (openNext) next.open();
                  },
                  [.text('Finish')],
                );
                return div([
                  for (final id in ['old-target', 'new-target'])
                    button(
                      id: id,
                      events: {'focus': (_) => visits.add(id)},
                      [.text(id)],
                    ),
                  if (popover)
                    SdkPopover<void, void>(
                      id: 'first',
                      label: 'First',
                      trigger: 'Open',
                      controller: first,
                      initialFocusSelector: '#finish',
                      finalFocusSelector: selector,
                      content: content,
                    )
                  else
                    SdkDialog<void, void>(
                      id: 'first',
                      title: 'First',
                      controller: first,
                      initialFocusSelector: '#finish',
                      finalFocusSelector: selector,
                      content: content,
                    ),
                  SdkPopover<void, void>(
                    id: 'second',
                    label: 'Second',
                    trigger: 'Next',
                    controller: next,
                    initialFocusSelector: '#next-focus',
                    content: (_) =>
                        button(id: 'next-focus', [.text('Next action')]),
                  ),
                ]);
              },
            ),
          );
          await pumpEventQueue();
          first.syncOpen(true);
          await pumpEventQueue();
          final finish =
              web.document.getElementById('finish') as web.HTMLElement;
          finish.focus();
          finish.click();
          await pumpEventQueue();
          expect(
            web.document.activeElement?.id,
            openNext ? 'next-focus' : 'new-target',
          );
          expect(visits, isNot(contains('old-target')));
          if (openNext) expect(visits, isEmpty);
        },
      );
    }
  }

  testClient(
    'scripted presses preserve a caller source through an async close',
    (tester) async {
      final gate = Completer<void>();
      final sources = <ChangeSource>[];
      final c = DialogController<void, String>(
        onOpenChange: (e) => sources.add(e.source),
      );
      tester.pumpComponent(
        SdkDialog(
          id: 'source-dialog',
          title: 'Choose',
          trigger: 'Open',
          controller: c,
          closeAction: () => gate.future,
          closeValue: 'done',
          content: (_) => .text('Body'),
        ),
      );
      await pumpEventQueue();
      (web.document.getElementById(
        'source-dialog-trigger',
      ) as web.HTMLButtonElement).click();
      await pumpEventQueue();
      final pending = c.open();
      final close = web.document.querySelector(
        '[data-dialog-close]',
      ) as web.HTMLButtonElement;
      // The element dispatches a synthetic click for an agent action.
      withChangeSource(ChangeSource.agent, () => close.click());
      gate.complete();
      final result = await pending!;
      expect((result.value, result.source), ('done', ChangeSource.agent));
      expect(sources, [ChangeSource.programmatic, ChangeSource.agent]);
      await pumpEventQueue();
    },
  );

  testClient(
    'dialog presses toggle the owning trigger and return focus to a new owner',
    (tester) async {
      final requests = <bool>[];
      final c = DialogController<String, void>(
        closeOnOutsidePress: true,
        onOpenChange: (e) => requests.add(e.value),
      );
      tester.pumpComponent(
        div([
          SdkDialog(
            id: 'share',
            modal: false,
            title: 'Details',
            trigger: 'First',
            controller: c,
            payload: 'first',
            content: (value) => button(id: 'inside', [.text(value ?? '')]),
          ),
          SdkDialogTrigger(
            id: 'other',
            dialogId: 'share',
            controller: c,
            label: 'Other',
            payload: 'second',
          ),
        ]),
      );
      await pumpEventQueue();
      web.HTMLButtonElement buttonById(String id) =>
          web.document.getElementById(id) as web.HTMLButtonElement;
      final first = buttonById('share-trigger'), second = buttonById('other');
      expect(first.getAttribute('aria-expanded'), 'false');
      expect(first.hasAttribute('aria-controls'), isFalse);
      first.click();
      await pumpEventQueue();
      expect(first.getAttribute('aria-controls'), 'share');
      expect(second.hasAttribute('aria-controls'), isFalse);
      second.dispatchEvent(
        web.PointerEvent('pointerdown', web.PointerEventInit(bubbles: true)),
      );
      second.click();
      await pumpEventQueue();
      expect(c.payload, 'second');
      expect(second.getAttribute('aria-expanded'), 'true');
      expect(first.hasAttribute('data-closed'), isTrue);
      expect(second.hasAttribute('data-open'), isTrue);
      buttonById('inside').focus();
      c.close();
      await pumpEventQueue();
      expect(web.document.activeElement, second);
      second.click();
      await pumpEventQueue();
      second.click();
      await pumpEventQueue();
      expect(c.isOpen, isFalse);
      expect(requests, [true, false, true, false]);
    },
  );

  testClient(
    'kept dialog and popover content use the last payload after close',
    (tester) async {
      final dialog = DialogController<String, void>();
      final popover = PopoverController<String, void>();
      tester.pumpComponent(
        div([
          SdkDialog(
            id: 'retained-dialog',
            controller: dialog,
            title: 'Details',
            keepMounted: true,
            content: (value) =>
                span(id: 'dialog-record', [.text(value ?? 'empty')]),
          ),
          SdkPopover(
            id: 'retained-popover',
            controller: popover,
            trigger: 'More',
            label: 'Options',
            keepMounted: true,
            content: (value) =>
                span(id: 'popover-record', [.text(value ?? 'empty')]),
          ),
        ]),
      );
      await pumpEventQueue();
      for (final (kind, c) in [('dialog', dialog), ('popover', popover)]) {
        String? rendered() =>
            web.document.getElementById('$kind-record')?.textContent;
        c.open(payload: 'record');
        await pumpEventQueue();
        c.close();
        await pumpEventQueue();
        expect(rendered(), 'record');
        c.open();
        await pumpEventQueue();
        expect(rendered(), 'empty');
        c.close();
        await pumpEventQueue();
      }
    },
  );
  for (final modal in [false, true]) {
    testClient(
      'a dialog form honors the submitting button and a close veto (modal=$modal)',
      (tester) async {
        final proposed = <String?>[];
        final c = DialogController<void, String>(
          onOpenChange: (e) {
            if (e.value) return;
            proposed.add(e.returnValue);
            if (e.returnValue == 'save') e.cancel();
          },
        );
        tester.pumpComponent(
          SdkDialog(
            id: 'form-dialog',
            title: 'Choose',
            modal: modal,
            controller: c,
            content: (_) => Component.element(
              tag: 'form',
              id: 'choices',
              attributes: {'method': 'DiAlOg'},
              children: [
                button(
                  id: 'save',
                  type: ButtonType.submit,
                  attributes: {'value': 'save'},
                  [.text('Save')],
                ),
                button(
                  id: 'post',
                  type: ButtonType.submit,
                  attributes: {'formmethod': 'post'},
                  [.text('Post')],
                ),
              ],
            ),
          ),
        );
        final result = c.open();
        await pumpEventQueue();
        final form =
            web.document.getElementById('choices') as web.HTMLFormElement;
        final save =
            web.document.getElementById('save') as web.HTMLButtonElement;
        final post =
            web.document.getElementById('post') as web.HTMLButtonElement;
        bool? postIntercepted;
        final stopPost = ((web.Event event) {
          postIntercepted = event.defaultPrevented;
          event.preventDefault();
        }).toJS;
        web.document.addEventListener('submit', stopPost);
        try {
          form.requestSubmit(post);
        } finally {
          web.document.removeEventListener('submit', stopPost);
        }
        expect(postIntercepted, isFalse);
        form.requestSubmit(save);
        await pumpEventQueue();
        expect(c.isOpen, isTrue);
        expect(
          (web.document.getElementById(
            'form-dialog',
          ) as web.HTMLDialogElement).open,
          isTrue,
        );
        expect(proposed, ['save']);
        save.value = 'publish';
        form.requestSubmit(save);
        await pumpEventQueue();
        expect(c.isOpen, isFalse);
        expect(proposed, ['save', 'publish']);
        final closed = await result!;
        expect(
          (closed.reason, closed.value),
          (PopupReason.closePress, 'publish'),
        );
      },
    );
  }

  testClient(
    'a formmethod override in a nested popover closes only that popover',
    (tester) async {
      final parent = DialogController<void, String>();
      final child = PopoverController<void, String>();
      tester.pumpComponent(
        SdkDialog(
          id: 'outer-form',
          title: 'Outer',
          modal: false,
          controller: parent,
          content: (_) => SdkPopover(
            id: 'child-form',
            label: 'Options',
            trigger: 'Options',
            controller: child,
            container: '#outer-form',
            content: (_) => Component.element(
              tag: 'form',
              id: 'nested-form',
              children: [
                Component.element(
                  tag: 'input',
                  id: 'pick',
                  attributes: {
                    'type': 'submit',
                    'formmethod': 'dialog',
                    'value': 'picked',
                  },
                ),
              ],
            ),
          ),
        ),
      );
      parent.open();
      await pumpEventQueue();
      final result = child.open();
      await pumpEventQueue();
      final form =
          web.document.getElementById('nested-form') as web.HTMLFormElement;
      final pick = web.document.getElementById('pick') as web.HTMLInputElement;
      form.requestSubmit(pick);
      await pumpEventQueue();
      expect((await result!).value, 'picked');
      expect(parent.isOpen, isTrue);
      parent.close();
      await pumpEventQueue();
    },
  );

  testClient('dialog actions follow the live title, trigger and panel name', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final controller = DialogController<void, void>();
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkDialog(
          id: 'named-panel',
          controller: controller,
          modal: false,
          title: 'Release notes',
          trigger: 'Show changes',
          dialogAttributes: const {'aria-label': 'Changelog'},
          content: (_) => button([.text('Do something else')]),
        ),
      ),
    );
    await pumpEventQueue();
    AgentComponent snapshot() => registry.snapshot(component: 'dialog').single;
    final ref = snapshot().ref;
    final title = web.document.getElementById('named-panel-title')!;
    final trigger = web.document.getElementById('named-panel-trigger')!;
    expect(snapshot().label, 'Release notes');
    title.textContent = 'Changes in December';
    expect(
      (await registry.act([
        AgentStep('Changes in December', 'setOpen', [true]),
      ])).status,
      AgentStatus.completed,
    );
    await pumpEventQueue();
    expect(controller.isOpen, isTrue);
    title.setAttribute('data-agent-secret', '');
    expect(snapshot().label, 'Show changes');
    trigger.setAttribute('data-agent-hidden', '');
    expect(snapshot().label, 'Changelog');
    final panel = web.document.getElementById('named-panel')!;
    panel.removeAttribute('aria-label');
    expect(snapshot().label, isNull);
    expect(snapshot().ref, ref);
  });

  testClient('a shared dialog belongs to the row that opened it', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final dialog = DialogController<String, void>();
    Component row(String id, String file) => li([
      span(id: 'name-$id', [.text(file)]),
      span(attributes: {'data-agent-secret': ''}, [.text('Private detail')]),
      SdkDialogTrigger(
        id: id,
        dialogId: 'delete',
        label: 'Delete',
        controller: dialog,
        payload: 'same',
      ),
    ]);
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div([
          ul([row('report', 'Report.pdf'), row('assets', 'Assets.zip')]),
          SdkDialog(
            id: 'delete',
            title: 'Delete file',
            controller: dialog,
            modal: false,
            content: (_) => .text('Confirm deletion'),
          ),
        ]),
      ),
    );
    await pumpEventQueue();
    AgentComponent snapshot() => registry.snapshot(component: 'dialog').single;
    void press(String id) =>
        (web.document.getElementById(id) as web.HTMLElement).click();
    expect(snapshot().row, isNull);
    press('assets');
    await pumpEventQueue();
    final ref = snapshot().ref;
    expect(snapshot().row, 'Assets.zip');
    expect(registry.snapshot(query: 'Assets.zip').single.ref, ref);
    expect(registry.snapshot(query: 'Private detail'), isEmpty);
    Future<AgentStatus> close(String row) async => (await registry.act([
      AgentStep(row, 'setOpen', [false]),
    ])).status;
    expect(await close('Report.pdf'), AgentStatus.unavailable);
    final waiting = Completer<bool>();
    final decision = registry.act([
      AgentStep('Assets.zip', 'setOpen', [false]),
    ], allow: (_, _) => waiting.future);
    press('report');
    waiting.complete(true);
    expect((await decision).status, AgentStatus.unavailable);
    expect(dialog.isOpen, isTrue);
    expect(snapshot().row, 'Report.pdf');
    final active = web.document.getElementById('report')!;
    active.setAttribute('data-agent-secret', '');
    expect(snapshot().row, isNull);
    active.removeAttribute('data-agent-secret');
    web.document.getElementById('name-report')!.textContent = 'Revised.pdf';
    expect(await close('Report.pdf'), AgentStatus.unavailable);
    expect(await close('Revised.pdf'), AgentStatus.completed);
    expect(snapshot().row, isNull);
    expect(snapshot().ref, ref);
  });

  testClient(
    'a shared overlay host renders queued confirmations and notifications',
    (tester) async {
      final overlays = createOverlays();
      final question = overlays.confirm(
        const ConfirmOptions('Publish report?', confirmLabel: 'Publish'),
      );
      final toast = overlays.toaster.show('Ready', persistent: true);
      var mounted = true;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (context, setState) => div([
            button(
              id: 'unmount-overlays',
              onClick: () => setState(() => mounted = false),
              [.text('Remove host')],
            ),
            if (mounted)
              SdkOverlayHost(
                id: 'overlays',
                registry: overlays,
                child: span([.text('Main')]),
              ),
          ]),
        ),
      );
      await pumpEventQueue();
      expect(overlays.hasHost, true);
      final popup = web.document.querySelector('[role=alertdialog]')!;
      expect(popup.textContent, contains('Publish report?'));
      final notification = web.document.querySelector('[data-toast="$toast"]')!;
      expect(notification.textContent, contains('Ready'));
      final publish = popup.querySelector(
        'button:not([data-dialog-close])',
      ) as web.HTMLElement;
      publish.click();
      expect(await question, true);
      (web.document.getElementById('unmount-overlays') as web.HTMLElement)
          .click();
      await pumpEventQueue();
      expect(overlays.hasHost, false);
    },
  );

  for (final hover in [false, true]) {
    testClient(
      'automatic drawer driver accounts for hover on a coarse pointer (hover=$hover)',
      (tester) async {
        final key = 'matchMedia'.toJS;
        final original = globalContext.getProperty<JSFunction>(key);
        addTearDown(() => globalContext.setProperty(key, original));
        globalContext.setProperty(
          key,
          ((JSString query) => original.callAsFunction(
            globalContext,
            switch (query.toDart) {
              '(pointer: coarse)' => 'all'.toJS,
              '(hover: none) and (pointer: coarse)' =>
                (hover ? 'not all' : 'all').toJS,
              _ => query,
            },
          )).toJS,
        );
        final c = DrawerController<void, void>();
        tester.pumpComponent(
          SdkDrawer(
            id: 'automatic',
            title: 'Files',
            trigger: 'Open',
            controller: c,
            content: (_) => span([.text('File list')]),
          ),
        );
        c.open();
        await pumpEventQueue();
        final el = web.document.getElementById('automatic')!;
        expect(
          el.getAttribute('data-driver'),
          hover ? 'pointer' : 'scroll-snap',
        );
        expect(el.querySelector('[data-slot=drawer-viewport]') != null, !hover);
        c.close();
      },
    );
  }

  for (final dismissible in [true, false]) {
    testClient(
      'native drawer settles from the browser offset and reports a refused bounce once (dismissible=$dismissible)',
      (tester) async {
        const low = DrawerSnap.pixels(100), high = DrawerSnap.pixels(280);
        final attempts = <PopupReason>[];
        final c = DrawerController<void, void>(
          points: [low, high],
          dismissible: dismissible,
          onDismissAttempt: attempts.add,
        );
        tester.pumpComponent(
          SdkDrawer(
            id: 'native-rest',
            controller: c,
            title: 'Files',
            trigger: 'Open',
            driver: DrawerDriver.scrollSnap,
            content: (_) => div([]),
          ),
        );
        c.open();
        await pumpEventQueue();
        final host = web.document.querySelector(
          '[data-slot=drawer-viewport]',
        ) as web.HTMLElement;
        // Set the offset a native engine reports while settling or bouncing.
        _defineEventProperty(
          host,
          'scrollTop',
          {'value': 0, 'writable': true, 'configurable': true}.jsify()!
              as JSObject,
        );
        void scroll(double offset) {
          host.scrollTop = offset;
          host.dispatchEvent(web.Event('scroll'));
        }

        void touch(String type, int remaining) {
          final e = web.Event(type, web.EventInit(bubbles: true));
          e.setProperty('touches'.toJS, {'length': remaining}.jsify());
          host.dispatchEvent(e);
        }

        if (dismissible) {
          scroll(25);
          host.dispatchEvent(web.Event('scrollend'));
          expect(c.isOpen, isTrue);
          expect(c.snap, low);
          expect(host.scrollTop, 100);
          scroll(2);
          host.dispatchEvent(web.Event('scrollend'));
          expect(c.isOpen, isTrue);
          expect(host.scrollTop, 100);
          host.dispatchEvent(
            web.WheelEvent('wheel', web.WheelEventInit(deltaY: -10)),
          );
          scroll(2);
          host.dispatchEvent(web.Event('scrollend'));
          expect(c.isOpen, isFalse);
        } else {
          // It rests at 24, the room a refused swipe gives into.
          touch('touchstart', 1);
          scroll(24 - 65);
          expect(c.extent, 35);
          touch('touchend', 1);
          expect(attempts, isEmpty);
          touch('touchend', 0);
          expect(attempts, [PopupReason.swipe]);
          host.dispatchEvent(web.Event('scrollend'));
          expect(attempts, [PopupReason.swipe]);
          expect(c.isOpen, isTrue);
          touch('touchstart', 1);
          scroll(24 - 2);
          touch('touchend', 0);
          host.dispatchEvent(web.Event('scrollend'));
          expect(attempts, [PopupReason.swipe]);
          c.close();
        }
      },
    );
  }

  testClient(
    'an early scrollend waits for the last touch before committing the drawer snap',
    (tester) async {
      const low = DrawerSnap.pixels(100), high = DrawerSnap.pixels(300);
      final drawer = DrawerController<void, void>(points: const [low, high]);
      tester.pumpComponent(
        SdkDrawer(
          id: 'held',
          title: 'Files',
          trigger: 'Open',
          driver: DrawerDriver.scrollSnap,
          controller: drawer,
          content: (_) => div([]),
        ),
      );
      drawer.open();
      await pumpEventQueue();
      final host = web.document.querySelector(
        '[data-slot=drawer-viewport]',
      ) as web.HTMLElement;
      void touch(String type, int remaining) {
        final event = web.Event(type, web.EventInit(bubbles: true));
        event.setProperty('touches'.toJS, {'length': remaining}.jsify());
        host.dispatchEvent(event);
      }

      touch('touchstart', 2);
      host.scrollTop = 300;
      host.dispatchEvent(web.Event('scroll'));
      host.dispatchEvent(web.Event('scrollend'));
      touch('touchend', 1);
      await Future<void>.delayed(const Duration(milliseconds: 180));
      expect(drawer.snap, low);
      expect(drawer.dragging, isTrue);
      touch('touchend', 0);
      await Future<void>.delayed(const Duration(milliseconds: 180));
      expect(drawer.snap, high);
      expect(drawer.dragging, isFalse);
      drawer.close();
    },
  );

  testClient(
    'native drawer hands inner scrolling to the largest snap and restores authored styles',
    (tester) async {
      const low = DrawerSnap.pixels(100), high = DrawerSnap.pixels(300);
      final drawer = DrawerController<void, void>(points: const [low, high]);
      tester.pumpComponent(
        SdkDrawer(
          id: 'scroll-handoff',
          title: 'Files',
          trigger: 'Open',
          controller: drawer,
          driver: DrawerDriver.scrollSnap,
          content: (_) => div([
            div(
              id: 'inner-files',
              attributes: {
                'style': 'height:45px;overflow-y:scroll!important;overscroll-behavior:contain none!important',
              },
              [
                div(attributes: {'style': 'height:450px'}, []),
              ],
            ),
            div(
              attributes: {'popover': 'manual'},
              [
                div(
                  id: 'popup-files',
                  attributes: {
                    'style': 'overflow-y:auto;overscroll-behavior-y:contain',
                  },
                  [],
                ),
              ],
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      drawer.open();
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final inner = el('inner-files'), popup = el('popup-files');
      String overflow(web.HTMLElement el) =>
          web.window.getComputedStyle(el).overflowY;
      expect(overflow(inner), 'hidden');
      expect(inner.style.getPropertyValue('overscroll-behavior-y'), 'auto');
      expect(popup.style.getPropertyValue('overscroll-behavior-y'), 'contain');
      final lateList = web.document.createElement('div') as web.HTMLElement;
      lateList.style.setProperty('overflow-y', 'auto');
      inner.parentElement!.appendChild(lateList);
      await pumpEventQueue();
      expect(overflow(lateList), 'hidden');
      lateList.style.setProperty('overflow-y', 'scroll', 'important');
      await pumpEventQueue();
      expect(overflow(lateList), 'hidden');
      lateList.remove();
      await pumpEventQueue();
      expect(lateList.style.getPropertyValue('overflow-y'), 'scroll');
      expect(lateList.style.getPropertyPriority('overflow-y'), 'important');
      drawer.setSnap(high);
      await pumpEventQueue();
      expect(overflow(inner), 'scroll');
      expect(inner.style.getPropertyPriority('overflow-y'), 'important');
      inner.scrollTop = 25;
      expect(inner.scrollTop, 25);
      expect(inner.style.getPropertyValue('overscroll-behavior-y'), 'auto');
      drawer.setSnap(low);
      await pumpEventQueue();
      expect(overflow(inner), 'hidden');
      drawer.close();
      await pumpEventQueue();
      expect(inner.style.getPropertyValue('overflow-y'), 'scroll');
      expect(inner.style.getPropertyValue('overscroll-behavior-x'), 'contain');
      expect(inner.style.getPropertyValue('overscroll-behavior-y'), 'none');
      expect(
        inner.style.getPropertyPriority('overscroll-behavior-y'),
        'important',
      );
    },
  );

  testClient(
    'native bottom drawer settles at browser snap points, tints and restores theme colors',
    (tester) async {
      const low = DrawerSnap.pixels(100), high = DrawerSnap.pixels(300);
      final c = DrawerController<void, void>(
        points: const [low, high],
        modalAbove: low,
      );
      final meta = web.document.createElement('meta') as web.HTMLMetaElement;
      meta.name = 'theme-color';
      meta.content = '#ffffff';
      web.document.head!.appendChild(meta);
      try {
        tester.pumpComponent(
          SdkDrawer(
            id: 'snaps',
            title: 'Files',
            trigger: 'Open',
            controller: c,
            themeColor: true,
            driver: DrawerDriver.scrollSnap,
            content: (_) => span([.text('Contents')]),
          ),
        );
        await pumpEventQueue();
        c.open();
        await pumpEventQueue();
        final scroller = web.document.querySelector(
          '[data-slot=drawer-viewport]',
        ) as web.HTMLElement;
        expect(scroller.scrollTop, closeTo(100, 1));
        scroller.scrollTop = 300;
        scroller.dispatchEvent(web.Event('scroll'));
        scroller.dispatchEvent(web.Event('scrollend'));
        await pumpEventQueue();
        expect(c.snap, high);
        expect(meta.content, 'rgb(204 204 204)');
        expect(
          (web.document.getElementById('snaps') as web.HTMLDialogElement)
              .matches(':modal'),
          true,
        );
        c.setSnap(low);
        await pumpEventQueue();
        expect(scroller.scrollTop, closeTo(100, 1));
        expect(meta.content, '#ffffff');
        c.close();
        await pumpEventQueue();
        expect(meta.content, '#ffffff');
      } finally {
        meta.remove();
      }
    },
  );

  testClient(
    'nested persistent elements stay focusable and inert and scroll styles restore',
    (tester) async {
      final outer = DialogController<void, void>(),
          inner = DialogController<void, void>();
      tester.pumpComponent(
        div([
          button(id: 'launcher', [.text('Help')]),
          button(id: 'other', [.text('Other')]),
          button(id: 'page-locked', [.text('Page locked')]),
          div(id: 'already', attributes: {'inert': ''}, [.text('Hidden')]),
          SdkDialog(
            id: 'parent',
            title: 'Parent',
            controller: outer,
            content: (_) => div([
              button(id: 'parent-control', [.text('Parent action')]),
              SdkDialog(
                id: 'child',
                title: 'Child',
                controller: inner,
                persistentElements: ['#launcher'],
                content: (_) => button(id: 'inside', [.text('Child action')]),
              ),
            ]),
          ),
        ]),
      );
      web.HTMLElement el(String id) =>
          web.document.getElementById(id)! as web.HTMLElement;
      final root = web.document.documentElement! as web.HTMLElement;
      final previous = root.style.getPropertyValue('scroll-behavior');
      root.style.setProperty('scroll-behavior', 'smooth');
      try {
        outer.open();
        await pumpEventQueue();
        expect(el('parent').matches(':modal'), true);
        expect(root.style.getPropertyValue('scroll-behavior'), 'auto');
        inner.open();
        await pumpEventQueue();
        expect(el('child').matches(':popover-open'), true);
        expect(el('parent-control').closest('[inert]'), isNotNull);
        expect(el('other').closest('[inert]'), isNotNull);
        expect(el('page-locked').hasAttribute('inert'), true);
        el('page-locked').setAttribute('inert', '');
        el('launcher').focus();
        expect(web.document.activeElement, el('launcher'));
        el('launcher').dispatchEvent(
          web.PointerEvent('pointerdown', web.PointerEventInit(bubbles: true)),
        );
        expect(inner.isOpen, true);
        inner.close();
        await pumpEventQueue();
        expect(el('parent').matches(':modal'), true);
        expect(root.style.getPropertyValue('scroll-behavior'), 'auto');
        outer.close();
        await pumpEventQueue();
        expect(el('other').closest('[inert]'), isNull);
        expect(el('page-locked').hasAttribute('inert'), true);
        expect(el('already').hasAttribute('inert'), true);
        expect(root.style.getPropertyValue('scroll-behavior'), 'smooth');
      } finally {
        if (previous.isEmpty) {
          root.style.removeProperty('scroll-behavior');
        } else {
          root.style.setProperty('scroll-behavior', previous);
        }
      }
    },
  );

  testClient(
    'detached drawer outlet seeks CSS keyframes while dragging and releases them on close',
    (tester) async {
      const low = DrawerSnap.pixels(100),
          mid = DrawerSnap.pixels(200),
          high = DrawerSnap.pixels(400);
      final c = DrawerController<void, void>(
        points: [low, mid, high],
        modalAbove: mid,
      );
      c.measure(500, 500);
      tester.pumpComponent(
        SdkDrawerOutlet(
          controller: c,
          keyframes: const {
            'opacity': [1, .4],
          },
          child: span([.text('Page')]),
        ),
      );
      c.open();
      await pumpEventQueue();
      final outlet = web.document.querySelector(
        '[data-slot=drawer-outlet]',
      ) as web.HTMLElement;
      expect(outlet.style.getPropertyValue('--drawer-progress'), '0.25');
      c.setSnap(mid);
      c.startDrag();
      c.dragBy(-100);
      await pumpEventQueue();
      expect(outlet.style.getPropertyValue('--drawer-expand'), '0.5');
      expect(
        double.parse(web.window.getComputedStyle(outlet).opacity),
        closeTo(.7, .005),
      );
      c.close();
      await pumpEventQueue();
      expect(web.window.getComputedStyle(outlet).opacity, '1');
      expect(outlet.hasAttribute('data-closed'), isTrue);
    },
  );
  testClient(
    'closing the parent settles its nested dialog during a pending action',
    (tester) async {
      final parent = DialogController<void, void>(),
          inner = DialogController<void, void>();
      tester.pumpComponent(
        SdkDialog(
          id: 'outer',
          title: 'Outer',
          dialogAttributes: {'style': '--overlay-opacity:.7'},
          controller: parent,
          content: (_) => SdkDialog(
            id: 'inner',
            title: 'Inner',
            controller: inner,
            content: (_) => .text('Content'),
          ),
        ),
      );
      parent.open();
      await pumpEventQueue();
      inner.open();
      await pumpEventQueue();
      expect(inner.nested, true);
      expect(parent.stackDepth, 1);
      final outerPanel =
          web.document.getElementById('outer') as web.HTMLElement;
      final innerPanel =
          web.document.getElementById('inner') as web.HTMLElement;
      expect(outerPanel.hasAttribute('data-nested-open'), isTrue);
      expect(innerPanel.hasAttribute('data-nested'), isTrue);
      expect(outerPanel.style.getPropertyValue('--dialog-stack'), '1');
      expect(outerPanel.style.getPropertyValue('--overlay-opacity'), '.7');
      inner.close();
      await pumpEventQueue();
      expect(outerPanel.hasAttribute('data-nested-open'), isFalse);
      expect(outerPanel.style.getPropertyValue('--dialog-stack'), '0');
      final session = inner.open();
      await pumpEventQueue();
      final gate = Completer<void>();
      final action = inner.pressClose(action: () => gate.future);
      parent.close();
      expect((await session!).reason, PopupReason.parentClose);
      gate.complete();
      expect(await action, false);
      expect(parent.stackDepth, 0);
      await pumpEventQueue();
    },
  );
  for (final scriptExit in [false, true]) {
    testClient(
      'old child motion does not hold a dialog exit (script exit=$scriptExit)',
      (tester) async {
        final c = DialogController<void, void>();
        final completions = <bool>[];
        tester.pumpComponent(
          SdkDialog(
            id: 'exit-dialog',
            title: 'Details',
            controller: c,
            onOpenChangeComplete: completions.add,
            content: (_) => span(id: 'progress', [.text('Working')]),
          ),
        );
        c.open();
        await pumpEventQueue();
        final dialog =
            web.document.getElementById('exit-dialog') as web.HTMLDialogElement;
        final child = web.document.getElementById('progress')!;
        final frames =
            [
                  {'opacity': 0.1},
                  {'opacity': 1},
                ].jsify()
                as JSObject;
        final progress = child.animate(frames, 30000.toJS);
        final now =
            (web.document.timeline.currentTime as JSNumber).toDartDouble;
        progress.startTime = (now - 1000).toJS;
        web.Animation? settling;
        final closed = Completer<void>();
        web.window.requestAnimationFrame(
          ((num _) {
            if (scriptExit) {
              settling = dialog.animate(frames, 15000.toJS);
              settling!.startTime = web.document.timeline.currentTime;
            }
            c.close();
            closed.complete();
          }).toJS,
        );
        await closed.future;
        await pumpEventQueue();
        if (settling case final leaving?) {
          expect(dialog.open, isTrue);
          expect(completions, [true]);
          leaving.finish();
          await pumpEventQueue();
        }
        expect(dialog.open, isFalse);
        expect(completions, [true, false]);
        expect(progress.playState, isNot('finished'));
        progress.cancel();
      },
    );
  }
  for (final child in [false, true]) {
    testClient(
      'CSS exit keeps its payload mounted until the modal animation completes (child=$child)',
      (tester) async {
        final c = DialogController<String, void>();
        final completions = <bool>[];
        final target = child ? ' .dialog-body' : '';
        tester.pumpComponent(
          div([
            Component.element(
              tag: 'style',
              children: [
                .text(
                  '@keyframes sdkFade {from {opacity:1} to {opacity:0}} #animated[open][data-closed]$target{animation:sdkFade 10s linear}',
                ),
              ],
            ),
            SdkDialog(
              id: 'animated',
              trigger: 'Open details',
              controller: c,
              title: 'Details',
              onOpenChangeComplete: completions.add,
              content: (p) => span(classes: 'dialog-body', [.text(p!)]),
            ),
          ]),
        );
        c.open(payload: 'Existing payload');
        await pumpEventQueue();
        expect(completions, [true]);
        c.close();
        await pumpEventQueue();
        final dialog =
            web.document.getElementById('animated') as web.HTMLDialogElement;
        final trigger = web.document.getElementById('animated-trigger')!;
        expect(trigger.getAttribute('aria-controls'), 'animated');
        expect(trigger.hasAttribute('aria-expanded'), isFalse);
        expect(dialog.textContent, contains('Existing payload'));
        expect(dialog.hasAttribute('inert'), true);
        final animated = child ? dialog.querySelector('.dialog-body')! : dialog;
        animated.getAnimations().toDart.single.finish();
        await pumpEventQueue();
        expect(completions, [true, false]);
        expect(dialog.open, false);
        expect(dialog.textContent, isNot(contains('Existing payload')));
        expect(trigger.hasAttribute('aria-controls'), isFalse);
      },
    );
  }
  testClient(
    'controlled horizontal drawer opens at its content width and retains the session until confirmed',
    (tester) async {
      final c = DrawerController<void, int>(
        side: DrawerSide.left,
        controlledOpen: false,
      );
      tester.pumpComponent(
        SdkDrawer(
          id: 'side-sheet',
          controller: c,
          title: 'Details',
          trigger: 'Open',
          content: (_) => div(attributes: const {'style': 'width:230px'}, []),
        ),
      );
      final result = c.open();
      expect(c.isOpen, false);
      c.syncOpen(true);
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final frame =
          web.document.getElementById('side-sheet') as web.HTMLDialogElement;
      expect(frame.matches(':modal'), true);
      expect(frame.offsetWidth, inInclusiveRange(230, 290));
      expect(c.extent, closeTo(frame.offsetWidth, 1));
      c.close(value: 7);
      expect(frame.open, true);
      c.syncOpen(false);
      expect((await result!).value, 7);
    },
  );
  testClient('confirm host focuses Cancel and advances the question queue', (
    tester,
  ) async {
    late BuildContext caller;
    tester.pumpComponent(
      SdkConfirmHost(
        id: 'questions',
        child: Builder(
          builder: (ctx) {
            caller = ctx;
            return span([]);
          },
        ),
      ),
    );
    await pumpEventQueue();
    final first = sdkConfirm(
          caller,
          const ConfirmOptions('Overwrite?', confirmLabel: 'Overwrite'),
        ),
        second = sdkConfirm(caller, const ConfirmOptions('Archive?'));
    await pumpEventQueue();
    final dialog =
        web.document.getElementById('questions') as web.HTMLDialogElement;
    expect(dialog.matches(':modal'), true);
    expect(web.document.activeElement?.textContent, 'Cancel');
    (dialog.querySelector('button:not([data-dialog-close])') as web.HTMLElement)
        .click();
    expect(await first, true);
    await pumpEventQueue();
    expect(dialog.textContent, contains('Archive?'));
    (dialog.querySelector('[data-dialog-close]') as web.HTMLElement).click();
    expect(await second, false);
  });

  testClient('a confirmation is out of an agent\'s reach, and a quick second '
      'press leaves the next question open', (tester) async {
    final registry = ObservationRegistry();
    final queue = ConfirmQueue<ConfirmOptions>();
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkConfirmHost(id: 'questions', queue: queue, child: span([])),
      ),
    );
    await pumpEventQueue();
    expect(registry.snapshot(), isEmpty);
    // Opened without a question, it has nothing to approve.
    unawaited(queue.controller.open());
    await pumpEventQueue();
    final dialog =
        web.document.getElementById('questions') as web.HTMLDialogElement;
    Iterable<web.HTMLElement> confirms() {
      final found = dialog.querySelectorAll('button:not([data-dialog-close])');
      return [
        for (var i = 0; i < found.length; i++) found.item(i) as web.HTMLElement,
      ];
    }

    expect(confirms(), isEmpty);
    queue.controller.close();
    await pumpEventQueue();

    final first = queue(const ConfirmOptions('Archive?'));
    bool? answer;
    unawaited(
      queue(const ConfirmOptions('Delete?')).then((value) => answer = value),
    );
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await pumpEventQueue();
    expect(registry.snapshot(), isEmpty);
    expect(registry.query(text: 'Continue'), isEmpty);
    // Two taps each report one click.
    confirms().single.click();
    expect(await first, true);
    await pumpEventQueue();
    expect(dialog.textContent, contains('Delete?'));
    confirms().single.click();
    await pumpEventQueue();
    expect(answer, isNull);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    confirms().single.click();
    await pumpEventQueue();
    expect(answer, true);
  });

  testClient('a double click on a confirmation answers only that question', (
    tester,
  ) async {
    late BuildContext caller;
    tester.pumpComponent(
      SdkConfirmHost(
        id: 'questions',
        child: Builder(
          builder: (ctx) {
            caller = ctx;
            return span([]);
          },
        ),
      ),
    );
    await pumpEventQueue();
    final first = sdkConfirm(caller, const ConfirmOptions('Archive?'));
    bool? answer;
    unawaited(
      sdkConfirm(
        caller,
        const ConfirmOptions('Delete?'),
      ).then((value) => answer = value),
    );
    await pumpEventQueue();
    final dialog =
        web.document.getElementById('questions') as web.HTMLDialogElement;
    Future<void> click(int count) async {
      dialog
          .querySelector('button:not([data-dialog-close])')!
          .dispatchEvent(
            web.MouseEvent(
              'click',
              web.MouseEventInit(
                bubbles: true,
                cancelable: true,
                detail: count,
              ),
            ),
          );
      await pumpEventQueue();
    }

    await click(1);
    expect(await first, true);
    expect(dialog.textContent, contains('Delete?'));
    await click(2);
    expect(answer, isNull);
    // A press of its own comes after the person saw the new question.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(dialog.textContent, contains('Delete?'));
    await click(1);
    expect(answer, true);
  });

  testClient(
    'detached trigger opens a dialog and a pending close action preserves its session',
    (tester) async {
      final c = DialogController<String, int>(), gate = Completer<void>();
      tester.pumpComponent(
        div([
          SdkDialogTrigger(
            id: 'open',
            dialogId: 'report',
            label: 'Open report',
            controller: c,
            payload: 'Row 2',
          ),
          SdkDialog(
            id: 'report',
            title: 'Report',
            controller: c,
            closeValue: 7,
            closeAction: () => gate.future,
            content: (v) => span([.text(v!)]),
          ),
        ]),
      );
      await pumpEventQueue();
      final trigger =
          web.document.getElementById('open') as web.HTMLButtonElement;
      expect(trigger.hasAttribute('aria-expanded'), isFalse);
      trigger.focus();
      trigger.click();
      await pumpEventQueue();
      expect(trigger.hasAttribute('aria-expanded'), isFalse);
      expect(trigger.getAttribute('aria-controls'), 'report');
      final panel =
          web.document.getElementById('report') as web.HTMLDialogElement;
      expect(panel.matches(':modal'), true);
      expect(panel.textContent, contains('Row 2'));
      final result = c.open();
      final close =
          panel.querySelector('[data-dialog-close]') as web.HTMLButtonElement;
      close.click();
      await pumpEventQueue();
      expect(close.getAttribute('aria-busy'), 'true');
      panel.dispatchEvent(web.Event('cancel'));
      expect(c.isOpen, true);
      gate.complete();
      expect((await result!).value, 7);
      await pumpEventQueue();
      expect(panel.open, false);
      expect(web.document.activeElement, trigger);
    },
  );
}
