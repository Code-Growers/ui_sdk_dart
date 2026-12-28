@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

import 'remount.dart';

void main() {
  testClient(
    'a triggerless popover stays interactive in an external container',
    (tester) async {
      final parent = DialogController<void, void>();
      final child = PopoverController<void, void>();
      var presses = 0;
      tester.pumpComponent(
        div([
          div(id: 'nested-container', []),
          SdkDialog<void, void>(
            id: 'parent',
            title: 'Parent',
            controller: parent,
            content: (_) => div([
              button(id: 'open-child', onClick: () => child.open(), [
                .text('More'),
              ]),
              SdkPopover<void, void>(
                id: 'child',
                label: 'Options',
                trigger: '',
                authored: true,
                controller: child,
                container: '#nested-container',
                content: (_) => button(
                  id: 'child-action',
                  onClick: () => presses++,
                  [.text('Archive')],
                ),
              ),
            ]),
          ),
        ]),
      );
      parent.open();
      await pumpEventQueue();
      (web.document.getElementById('open-child') as web.HTMLElement).click();
      await pumpEventQueue();
      final popup = web.document.getElementById('child')!;
      expect(popup.closest('#nested-container'), isNotNull);
      expect(popup.closest('[inert]'), isNull);
      final action =
          web.document.getElementById('child-action') as web.HTMLElement;
      action.focus();
      expect(web.document.activeElement, action);
      action.click();
      expect(presses, 1);
      expect(parent.isOpen && child.isOpen, isTrue);
      action.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
        ),
      );
      expect(child.isOpen, isFalse);
      expect(parent.isOpen, isTrue);
    },
  );

  testClient('a nested tooltip restores its enclosing hover trigger', (
    tester,
  ) async {
    final outer = TooltipController<void>(
      delay: Duration.zero,
      closeDelay: Duration.zero,
    );
    final inner = TooltipController<void>(
      delay: Duration.zero,
      closeDelay: Duration.zero,
    );
    tester.pumpComponent(
      div([
        SdkTooltip<void>(
          id: 'outer',
          trigger: '',
          message: 'Outer',
          externalTrigger: 'outer-anchor',
          controller: outer,
        ),
        SdkTooltip<void>(
          id: 'inner',
          trigger: '',
          message: 'Inner',
          externalTrigger: 'inner-anchor',
          controller: inner,
        ),
        SdkPopoverTrigger<void, String>(
          id: 'outer-anchor',
          href: '#outer',
          popoverId: 'outer',
          controller: outer,
          child: SdkPopoverTrigger<void, String>(
            id: 'inner-anchor',
            href: '#inner',
            popoverId: 'inner',
            controller: inner,
            child: span([.text('Inner')]),
          ),
        ),
      ]),
    );
    await pumpEventQueue();
    final outside = web.document.getElementById('outer-anchor')!;
    final inside = web.document.getElementById('inner-anchor')!;
    void point(web.Element el, String type, [web.Element? related]) {
      el.dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(pointerType: 'mouse', relatedTarget: related),
        ),
      );
    }

    point(outside, 'pointerenter');
    await pumpEventQueue();
    expect(outer.isOpen, isTrue);
    point(inside, 'pointerenter', outside);
    await pumpEventQueue();
    expect(outer.isOpen, isFalse);
    expect(inner.isOpen, isTrue);
    point(inside, 'pointerleave', outside);
    await pumpEventQueue();
    expect(inner.isOpen, isFalse);
    expect(outer.isOpen, isTrue);
  });

  testClient('an open popover recovers focus when its focused content leaves', (
    tester,
  ) async {
    final c = PopoverController<void, void>();
    var show = true;
    late void Function() remove;
    tester.pumpComponent(
      SdkPopover<void, void>(
        id: 'preview',
        label: 'Preview',
        trigger: 'Open',
        controller: c,
        initialFocusSelector: '#first',
        content: (_) => StatefulBuilder(
          builder: (_, setState) {
            remove = () => setState(() => show = false);
            return div([
              if (show)
                button(key: const ValueKey('first'), id: 'first', [
                  .text('First'),
                ]),
              button(key: const ValueKey('second'), id: 'second', [
                .text('Second'),
              ]),
            ]);
          },
        ),
      ),
    );
    await pumpEventQueue();
    (web.document.getElementById('preview-trigger') as web.HTMLElement).click();
    await pumpEventQueue();
    expect(web.document.activeElement?.id, 'first');
    remove();
    await pumpEventQueue();
    expect(c.isOpen, isTrue);
    expect(web.document.activeElement?.id, 'second');
  });

  for (final resolve in [false, true]) {
    testClient(
      'popover focuses shadow controls from an element or lookup (lookup=$resolve)',
      (tester) async {
        final c = PopoverController<void, void>();
        final editor = web.HTMLInputElement();
        final next = web.HTMLButtonElement();
        web.HTMLElement? destination;
        tester.pumpComponent(
          div([
            div(id: 'outside-host', []),
            SdkPopover<void, void>(
              id: 'preview',
              label: 'Preview',
              trigger: 'Open',
              controller: c,
              keepMounted: true,
              initialFocusTarget: resolve
                  ? PopupFocusTarget.resolve(() => editor)
                  : PopupFocusTarget.element(editor),
              finalFocusTarget: resolve
                  ? PopupFocusTarget.resolve(() => destination)
                  : PopupFocusTarget.element(next),
              content: (_) => div(id: 'inside-host', []),
            ),
          ]),
        );
        await pumpEventQueue();
        web.ShadowRoot shadow(String id) => web.document
            .getElementById(id)!
            .attachShadow(web.ShadowRootInit(mode: 'open'));
        final inside = shadow('inside-host')..appendChild(editor);
        final outside = shadow('outside-host')..appendChild(next);
        final trigger =
            web.document.getElementById('preview-trigger') as web.HTMLElement;
        trigger.focus();
        trigger.click();
        await pumpEventQueue();
        expect(inside.activeElement, editor);
        destination = next;
        c.close();
        await pumpEventQueue();
        expect(outside.activeElement, next);

        editor.disabled = true;
        next.disabled = true;
        trigger.focus();
        trigger.click();
        await pumpEventQueue();
        expect(web.document.activeElement?.id, 'preview');
        c.close();
        await pumpEventQueue();
        expect(web.document.activeElement, trigger);
      },
    );
  }
  for (final shortcut in [false, true]) {
    testClient(
      'closing a popover restores the invoking editor and its selection (shortcut=$shortcut)',
      (tester) async {
        final c = PopoverController<void, void>();
        tester.pumpComponent(
          div([
            div(
              id: 'author',
              attributes: {'contenteditable': 'true'},
              [.text('abcdefgh')],
            ),
            button(id: 'unavailable', disabled: true, [.text('Unavailable')]),
            SdkPopover<void, void>(
              id: 'preview',
              label: 'Preview',
              trigger: 'Open',
              controller: c,
              triggerShortcut: 'Control+i',
              finalFocusSelector: '#unavailable',
              content: (_) => input(id: 'popup-input'),
            ),
          ]),
        );
        await pumpEventQueue();
        final editor = web.document.getElementById('author') as web.HTMLElement;
        final text = editor.firstChild!;
        editor.focus();
        final selection = web.document.getSelection()!;
        selection.setBaseAndExtent(text, 6, text, 2);
        if (shortcut) {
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
        } else {
          c.open();
        }
        await pumpEventQueue();
        expect(web.document.activeElement?.id, 'popup-input');
        selection.removeAllRanges();
        c.close();
        await pumpEventQueue();
        expect(web.document.activeElement, editor);
        expect(selection.anchorNode, text);
        expect((selection.anchorOffset, selection.focusOffset), (6, 2));
      },
    );
  }
  testClient('popover dismisses when focus enters an outside frame', (
    tester,
  ) async {
    final c = PopoverController<void, void>();
    Component frame(String id) => Component.element(
      tag: 'iframe',
      id: id,
      attributes: {'title': id},
      children: [],
    );
    tester.pumpComponent(
      div([
        SdkPopover<void, void>(
          id: 'preview',
          label: 'Preview',
          trigger: 'Open',
          controller: c,
          initialFocus: PopoverFocus.content,
          content: (_) => frame('inside-frame'),
        ),
        frame('outside-frame'),
      ]),
    );
    final result = c.open();
    await pumpEventQueue();
    web.window.dispatchEvent(web.Event('blur'));
    await pumpEventQueue();
    expect(c.isOpen, isTrue);
    Future<void> focusFrame(String id) async {
      final child = web.document.getElementById(id) as web.HTMLIFrameElement;
      final doc = child.contentDocument!;
      final field = doc.createElement('input') as web.HTMLInputElement;
      doc.body!.appendChild(field);
      field.focus();
      expect(web.document.activeElement, child);
      web.window.dispatchEvent(web.Event('blur'));
      await pumpEventQueue();
    }

    await focusFrame('inside-frame');
    expect(c.isOpen, isTrue);
    await focusFrame('outside-frame');
    expect(c.isOpen, isFalse);
    expect((await result)?.reason, PopupReason.focusOut);
    expect(web.document.activeElement?.id, 'outside-frame');
  });
  testClient(
    'only a Tab that leaves the document dismisses a focused popover',
    (tester) async {
      final c = PopoverController<void, void>();
      tester.pumpComponent(
        SdkPopover<void, void>(
          id: 'preview',
          label: 'Preview',
          trigger: 'Open',
          controller: c,
          content: (_) => button(id: 'last', [.text('Last control')]),
        ),
      );
      final session = c.open();
      await pumpEventQueue();
      final last = web.document.getElementById('last') as web.HTMLElement;
      void leave({bool tab = false}) {
        last.focus();
        if (tab) {
          final e = web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: 'Tab', bubbles: true, cancelable: true),
          );
          last.dispatchEvent(e);
          expect(e.defaultPrevented, isFalse);
        }
        last.blur();
        if (!web.document.hasFocus()) {
          last.dispatchEvent(
            web.FocusEvent('focusout', web.FocusEventInit(bubbles: true)),
          );
        }
      }

      leave();
      await pumpEventQueue();
      expect(c.isOpen, isTrue);
      leave(tab: true);
      await pumpEventQueue();
      expect(c.isOpen, isFalse);
      expect((await session)?.reason, PopupReason.focusOut);
      expect(web.document.activeElement, web.document.body);
    },
  );

  for (final dialog in [false, true]) {
    testClient('frame tab stops follow the active trap (dialog=$dialog)', (
      tester,
    ) async {
      final popover = PopoverController<void, void>(initialOpen: true);
      final dialogController = DialogController<void, void>(initialOpen: true);
      Component content(void _) => div([
        button(id: 'previous', [.text('Previous')]),
        Component.element(
          tag: 'iframe',
          id: 'editor',
          attributes: {'title': 'Editor'},
          children: [],
        ),
        button(id: 'next', [.text('Next')]),
      ]);
      Component view(bool trap) => dialog
          ? SdkDialog<void, void>(
              id: 'trap',
              title: 'Editor',
              controller: dialogController,
              modal: false,
              trapFocus: trap,
              content: content,
            )
          : SdkPopover<void, void>(
              id: 'trap',
              label: 'Editor',
              trigger: 'Open',
              controller: popover,
              modal: false,
              trapFocus: trap,
              content: content,
            );
      var trap = true;
      late void Function() toggle;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            toggle = () => setState(() => trap = !trap);
            return view(trap);
          },
        ),
      );
      await pumpEventQueue();
      final frame =
          web.document.getElementById('editor') as web.HTMLIFrameElement;
      final doc = frame.contentDocument!;
      final field = doc.createElement('input') as web.HTMLElement;
      doc.body!.appendChild(field);
      Future<void> enter() async {
        frame.contentWindow!.focus();
        field.focus();
        expect(
          web.document.activeElement,
          frame,
          reason: "entering embedded editor",
        );
        web.window.dispatchEvent(web.Event('blur'));
        await pumpEventQueue();
      }

      for (final backwards in [false, true]) {
        await enter();
        final guard =
            (backwards
                    ? frame.previousElementSibling
                    : frame.nextElementSibling)
                as web.HTMLElement;
        expect(
          guard.getAttribute('aria-hidden'),
          'true',
          reason: 'entering the frame, backwards=$backwards',
        );
        expect(guard.tabIndex, 0);
        guard.focus();
        if (!web.document.hasFocus() && web.document.activeElement == guard) {
          guard.dispatchEvent(
            web.FocusEvent(
              'focusin',
              web.FocusEventInit(bubbles: true, composed: true),
            ),
          );
        }
        expect(web.document.activeElement?.id, backwards ? 'previous' : 'next');
        expect(frame.previousElementSibling?.id, 'previous');
        expect(frame.nextElementSibling?.id, 'next');
      }
      await enter();
      toggle();
      await pumpEventQueue();
      expect(frame.previousElementSibling?.id, 'previous');
      expect(frame.nextElementSibling?.id, 'next');
      toggle();
      await pumpEventQueue();
      expect(
        frame.previousElementSibling?.getAttribute('aria-hidden'),
        'true',
        reason: 'reenabling the trap',
      );
      final parent = frame.parentElement!;
      if (dialog) {
        dialogController.close();
      } else {
        popover.close();
      }
      expect(parent.querySelector('[aria-hidden=true][tabindex]'), isNull);
    });
  }

  for (final modal in [false, true]) {
    testClient(
      'trapped popover follows positive tab order and wraps at a shadow button (modal=$modal)',
      (tester) async {
        final c = PopoverController<void, void>();
        tester.pumpComponent(
          div([
            button(
              id: 'outside',
              attributes: {'tabindex': '2'},
              [.text('Outside')],
            ),
            SdkPopover<void, void>(
              id: 'trap',
              label: 'Options',
              trigger: 'Open',
              controller: c,
              trapFocus: true,
              modal: modal,
              content: (_) => div([
                button(
                  id: 'third',
                  attributes: {'tabindex': '3'},
                  [.text('Third')],
                ),
                button(
                  id: 'first',
                  attributes: {'tabindex': '1'},
                  [.text('First')],
                ),
                button(id: 'disabled', disabled: true, [.text('Disabled')]),
                div(id: 'shadow-host', []),
              ]),
            ),
          ]),
        );
        c.open();
        await pumpEventQueue();
        web.HTMLElement el(String id) =>
            web.document.getElementById(id) as web.HTMLElement;
        final panel = el('trap');
        final root = el('shadow-host')
            .attachShadow(web.ShadowRootInit(mode: 'open'));
        final shadow = web.HTMLButtonElement()..textContent = 'Shadow button';
        root.appendChild(shadow);
        expect(web.document.activeElement, el('first'));
        bool tab(web.HTMLElement from, {bool back = false}) {
          final e = web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(
              key: 'Tab',
              shiftKey: back,
              bubbles: true,
              cancelable: true,
              composed: true,
            ),
          );
          from.dispatchEvent(e);
          return e.defaultPrevented;
        }

        expect(tab(el('first')), true);
        expect(web.document.activeElement, el('third'));
        expect(tab(el('third')), true);
        expect(root.activeElement, shadow);
        expect(tab(shadow), true);
        expect(web.document.activeElement, el('first'));
        expect(tab(el('first'), back: true), true);
        expect(root.activeElement, shadow);
        panel.focus();
        expect(tab(panel, back: true), true);
        expect(root.activeElement, shadow);
        c.close();
      },
    );
  }

  for (final onTrigger in [false, true]) {
    testClient(
      'Escape closes the nested popover before its dialog (on trigger=$onTrigger)',
      (tester) async {
        final dialog = DialogController<void, void>(initialOpen: true);
        var veto = true;
        final popover = PopoverController<void, void>(
          onOpenChange: (change) {
            if (veto && !change.value) change.cancel();
          },
        );
        tester.pumpComponent(
          SdkDialog(
            id: 'parent-panel',
            title: 'Parent',
            controller: dialog,
            content: (_) => SdkPopover<void, void>(
              id: 'inner-popup',
              label: 'Details',
              trigger: 'Show',
              controller: popover,
              initialFocus: onTrigger ? PopoverFocus.none : PopoverFocus.auto,
              content: (_) => button(id: 'inside-popup', [.text('Inside')]),
            ),
          ),
        );
        await pumpEventQueue();
        final trigger = web.document.getElementById(
          'inner-popup-trigger',
        ) as web.HTMLElement;
        trigger.focus();
        trigger.click();
        await pumpEventQueue();
        expect(
          web.document.activeElement?.id,
          onTrigger ? 'inner-popup-trigger' : 'inside-popup',
        );
        void escape() => web.document.activeElement!.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(
              key: 'Escape',
              bubbles: true,
              cancelable: true,
            ),
          ),
        );
        escape();
        await pumpEventQueue();
        expect((dialog.isOpen, popover.isOpen), (true, true));
        veto = false;
        escape();
        await pumpEventQueue();
        expect((dialog.isOpen, popover.isOpen), (true, false));
        escape();
        await pumpEventQueue();
        expect(dialog.isOpen, isFalse);
      },
    );
  }

  for (final chosen in [false, true]) {
    testClient(
      'popover focus follows the opener and honors an explicit touch target (chosen=$chosen)',
      (tester) async {
        final c = PopoverController<void, void>(initialOpen: true);
        tester.pumpComponent(
          div([
            button(id: 'before', [.text('Before')]),
            SdkPopover(
              id: 'preview',
              label: 'Preview',
              trigger: 'Open',
              controller: c,
              initialFocusSelector: chosen ? '#entry' : null,
              content: (_) => input(id: 'entry'),
            ),
          ]),
        );
        await pumpEventQueue();
        String? focused() => web.document.activeElement?.id;
        expect(focused(), isNot('entry'));
        c.close();
        await pumpEventQueue();
        final before = web.document.getElementById('before') as web.HTMLElement;
        before.focus();
        c.open(reason: PopupReason.triggerHover);
        await pumpEventQueue();
        expect(focused(), 'before');
        c.close();
        await pumpEventQueue();
        web.HTMLElement trigger() =>
            web.document.getElementById('preview-trigger') as web.HTMLElement;
        withChangeSource(ChangeSource.touch, () => trigger().click());
        await pumpEventQueue();
        expect(
          focused(),
          chosen ? 'entry' : 'preview',
          reason: 'touch, explicit target $chosen, open ${c.isOpen}',
        );
        c.close();
        await pumpEventQueue();
        withChangeSource(ChangeSource.keyboard, () => trigger().click());
        await pumpEventQueue();
        expect(
          focused(),
          'entry',
          reason: 'keyboard, explicit target $chosen, open ${c.isOpen}',
        );
        c.close();
        await pumpEventQueue();
      },
    );
  }

  for (final parentIsDialog in [true, false]) {
    for (final childIsMenu in [false, true]) {
      final outer = parentIsDialog ? 'dialog' : 'popover';
      final inner = childIsMenu ? 'menu' : 'select';
      testClient(
        'a backdrop tap closes only the portalled $inner sheet inside a $outer sheet',
        (tester) async {
          final mediaKey = 'matchMedia'.toJS;
          final original = globalContext.getProperty<JSFunction>(mediaKey);
          addTearDown(() => globalContext.setProperty(mediaKey, original));
          globalContext.setProperty(
            mediaKey,
            ((JSString query) => original.callAsFunction(
              globalContext,
              query.toDart == '(max-width: 640px) and (pointer: coarse)'
                  ? 'all'.toJS
                  : query,
            )).toJS,
          );
          final parent = PopoverController<void, void>();
          final select = SelectController(const [
            SelectOption('week', 'Last week'),
          ]);
          final menu = SdkMenuController(const [
            MenuEntry('week', 'Last week'),
          ]);
          final child = childIsMenu
              ? SdkMenu(
                  id: 'child',
                  label: 'Date range',
                  controller: menu,
                  container: '#overlays',
                  presentation: PopupPresentation.auto,
                )
              : SdkSelect(
                  id: 'child',
                  label: 'Date range',
                  placeholder: 'Choose',
                  controller: select,
                  container: '#overlays',
                  presentation: PopupPresentation.auto,
                );
          final body = div(attributes: {'style': 'height:45vh'}, [child]);
          tester.pumpComponent(
            div([
              div(id: 'overlays', []),
              if (parentIsDialog)
                SdkDialog(
                  id: 'parent',
                  title: 'Filters',
                  trigger: 'Open filters',
                  controller: parent,
                  container: '#overlays',
                  presentation: PopupPresentation.sheet,
                  content: (_) => body,
                )
              else
                SdkPopover(
                  id: 'parent',
                  label: 'Filters',
                  trigger: 'Open filters',
                  controller: parent,
                  container: '#overlays',
                  presentation: PopupPresentation.sheet,
                  content: (_) => body,
                ),
            ]),
          );
          await pumpEventQueue();
          web.HTMLElement el(String id) =>
              web.document.getElementById(id) as web.HTMLElement;
          el('parent-trigger').focus();
          el('parent-trigger').click();
          await pumpEventQueue();
          final trigger = el('child-trigger');
          trigger.focus();
          trigger.click();
          await pumpEventQueue();
          final sheet =
              (childIsMenu
                      ? el('child-layer')
                      : web.document.querySelector('[data-slot=choice-popup]'))
                  as web.HTMLDialogElement;
          expect(sheet.matches(':modal'), isTrue);
          expect(sheet.contains(web.document.activeElement), isTrue);
          final bounds = el('parent').getBoundingClientRect();
          final x = bounds.left.round() + 20, y = bounds.top.round() + 10;
          final hit = web.document.elementFromPoint(x, y)!;
          expect(hit, sheet);
          hit.dispatchEvent(
            web.PointerEvent(
              'pointerdown',
              web.PointerEventInit(
                pointerType: 'touch',
                clientX: x,
                clientY: y,
                bubbles: true,
                cancelable: true,
              ),
            ),
          );
          hit.dispatchEvent(
            web.PointerEvent(
              'pointerup',
              web.PointerEventInit(
                pointerType: 'touch',
                clientX: x,
                clientY: y,
                bubbles: true,
              ),
            ),
          );
          hit.dispatchEvent(
            web.MouseEvent(
              'click',
              web.MouseEventInit(clientX: x, clientY: y, bubbles: true),
            ),
          );
          await pumpEventQueue();
          expect(childIsMenu ? menu.open : select.isOpen, isFalse);
          expect(parent.isOpen, isTrue);
          expect(el('parent').matches(':modal'), isTrue);
          expect(web.document.activeElement, trigger);
          parent.close();
          await pumpEventQueue();
          expect(web.document.activeElement, el('parent-trigger'));
        },
      );
    }
  }

  testClient(
    'opening a nested hover card preserves its parent and a sibling dismisses the hovered layers',
    (tester) async {
      HoverCardController<void> card() => HoverCardController(
        delay: Duration.zero,
        closeDelay: const Duration(seconds: 5),
      );
      final parent = card(), child = card(), peer = card();
      Component view(
        String id,
        HoverCardController<void> controller,
        Component content,
      ) => SdkHoverCard(
        id: id,
        href: '#$id',
        trigger: id,
        controller: controller,
        content: (_) => content,
      );
      tester.pumpComponent(
        div([
          view(
            'parent',
            parent,
            view('child', child, span([.text('Preview')])),
          ),
          view('peer', peer, span([.text('Peer preview')])),
        ]),
      );
      await pumpEventQueue();
      void hover(String id) => web.document
          .getElementById('$id-trigger')!
          .dispatchEvent(
            web.PointerEvent(
              'pointerenter',
              web.PointerEventInit(pointerType: 'mouse'),
            ),
          );
      hover('parent');
      await pumpEventQueue();
      hover('child');
      await pumpEventQueue();
      expect(parent.isOpen && child.isOpen, isTrue);
      hover('peer');
      expect(parent.isOpen, isFalse);
      expect(child.isOpen, isFalse);
      expect(peer.isOpen, isTrue);
      tester.remount(div([]));
      await pumpEventQueue();
    },
  );

  testClient(
    'initially open nested popovers enter the top layer in parent-first order',
    (tester) async {
      const depth = 8;
      final controllers = [
        for (var i = 0; i < depth; i++)
          PopoverController<void, void>(initialOpen: true),
      ];
      final opened = <String>[];
      final heard = ((web.ToggleEvent event) {
        final target = event.target as web.HTMLElement;
        if (event.newState == 'open' && target.id.startsWith('level-')) {
          opened.add(target.id);
        }
      }).toJS;
      web.document.addEventListener('beforetoggle', heard, true.toJS);
      addTearDown(
        () =>
            web.document.removeEventListener('beforetoggle', heard, true.toJS),
      );
      Component nest(int i) => i == depth
          ? .text('Leaf')
          : SdkPopover<void, void>(
              id: 'level-$i',
              controller: controllers[i],
              trigger: 'Open level $i',
              label: 'Level $i',
              initialFocus: PopoverFocus.none,
              content: (_) => nest(i + 1),
            );
      tester.pumpComponent(nest(0));
      await pumpEventQueue();
      expect(opened, [for (var i = 0; i < depth; i++) 'level-$i']);
      expect(
        web.document
            .querySelectorAll('[data-slot=popover-content]:popover-open')
            .length,
        depth,
      );
      web.document.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
        ),
      );
      await pumpEventQueue();
      expect(controllers.last.isOpen, false);
      expect(
        controllers.take(depth - 1).every((controller) => controller.isOpen),
        true,
      );
    },
  );

  testClient(
    'CSS exit keeps its payload mounted until the modal animation completes',
    (tester) async {
      final c = PopoverController<String, void>();
      final completions = <bool>[];
      tester.pumpComponent(
        div([
          Component.element(
            tag: 'style',
            children: [
              .text(
                '@keyframes sdkFade {from {opacity:1} to {opacity:0}} #animated:popover-open[data-closed]{animation:sdkFade 10s linear}',
              ),
            ],
          ),
          SdkPopover(
            id: 'animated',
            controller: c,
            label: 'Details',
            trigger: 'Show',
            onOpenChangeComplete: completions.add,
            content: (p) => span([.text(p!)]),
          ),
        ]),
      );
      c.open(payload: 'Existing payload');
      await pumpEventQueue();
      expect(completions, [true]);
      c.close();
      await pumpEventQueue();
      final dialog = web.document.getElementById('animated') as web.HTMLElement;
      expect(dialog.textContent, contains('Existing payload'));
      expect(dialog.hasAttribute('inert'), true);
      for (final animation in dialog.getAnimations().toDart) {
        animation.finish();
      }
      await pumpEventQueue();
      expect(completions, [true, false]);
      expect(dialog.matches(':popover-open'), false);
      expect(dialog.textContent, isNot(contains('Existing payload')));
    },
  );

  testClient(
    'detached hover card link takes over without closing and keeps native link semantics',
    (tester) async {
      final c = HoverCardController<String>(delay: Duration.zero);
      tester.pumpComponent(
        div([
          SdkHoverCard(
            id: 'card',
            trigger: 'First',
            href: '#one',
            controller: c,
            payload: 'one',
            content: (value) => .text(value ?? ''),
          ),
          SdkPopoverTrigger(
            id: 'second',
            popoverId: 'card',
            href: '#two',
            controller: c,
            payload: 'two',
            child: .text('Second'),
          ),
        ]),
      );
      await pumpEventQueue();
      final first = web.document.getElementById('card-trigger')!,
          second = web.document.getElementById('second')!;
      void enter(web.Element element) => element.dispatchEvent(
        web.PointerEvent(
          'pointerenter',
          web.PointerEventInit(pointerType: 'mouse'),
        ),
      );
      enter(first);
      await pumpEventQueue();
      final session = c.open();
      enter(second);
      await pumpEventQueue();
      expect(c.payload, 'two');
      expect(c.activeTrigger, 'second');
      expect(web.document.getElementById('card')!.textContent, 'two');
      expect(second.getAttribute('href'), '#two');
      expect(second.hasAttribute('aria-haspopup'), false);
      c.close();
      expect((await session!).reason, PopupReason.imperative);
    },
  );
  testClient(
    'detached popover trigger takes over the session and receives focus on close',
    (tester) async {
      final registry = ObservationRegistry();
      String? row() => registry.snapshot(component: 'popover').single.row;
      final transitions = <bool>[];
      final c = PopoverController<String, String>(
        onOpenChange: (e) => transitions.add(e.value),
        onPayloadChange: (e) {
          if (e.value == 'B') e.cancel();
        },
      );
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: ul([
            li([
              .text('First record'),
              SdkPopover(
                id: 'shared',
                label: 'Info',
                controller: c,
                trigger: 'First',
                payload: 'A',
                content: (value) => span([.text(value!)]),
              ),
            ]),
            li([
              .text('Second record'),
              SdkPopoverTrigger(
                id: 'second',
                popoverId: 'shared',
                controller: c,
                payload: 'B',
                child: span([.text('Second')]),
              ),
            ]),
          ]),
        ),
      );
      await pumpEventQueue();
      final primary =
              web.document.getElementById('shared-trigger') as web.HTMLElement,
          second = web.document.getElementById('second') as web.HTMLElement;
      expect(row(), isNull);
      primary.click();
      await pumpEventQueue();
      expect(row(), 'First record');
      second.focus();
      second.click();
      await pumpEventQueue();
      expect(transitions, [true]);
      expect(c.payload, 'A');
      expect(row(), 'Second record');
      expect(second.getAttribute('aria-expanded'), 'true');
      expect(primary.getAttribute('aria-expanded'), 'false');
      final panel = web.document.getElementById('shared') as web.HTMLElement;
      panel.focus();
      c.close();
      await pumpEventQueue();
      expect(web.document.activeElement, second);
      expect(row(), isNull);
    },
  );

  testClient(
    'trigger shortcut opens with its payload and closes with the shortcut reason',
    (tester) async {
      final reasons = <PopupReason>[];
      final c = PopoverController<String, String>(
        onOpenChange: (e) => reasons.add(e.reason),
      );
      tester.pumpComponent(
        SdkPopover(
          id: 'info',
          controller: c,
          trigger: 'Details',
          label: 'Info',
          triggerShortcut: 'ctrl+i',
          showShortcut: true,
          payload: 'row 7',
          content: (p) => span([.text(p!)]),
        ),
      );
      await pumpEventQueue();
      void toggle() => web.document.dispatchEvent(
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
      toggle();
      await pumpEventQueue();
      expect(c.payload, 'row 7');
      expect(
        web.document
            .getElementById('info-trigger')!
            .getAttribute('aria-keyshortcuts'),
        'Control+I',
      );
      toggle();
      await pumpEventQueue();
      expect(c.isOpen, false);
      expect(reasons, [PopupReason.shortcut, PopupReason.shortcut]);
    },
  );
  testClient(
    'sheet is modal, positioned at the viewport edge and returns focus after Escape',
    (tester) async {
      final c = PopoverController<String, String>();
      tester.pumpComponent(
        SdkPopover(
          id: 'details',
          label: 'Details',
          controller: c,
          presentation: PopupPresentation.sheet,
          trigger: 'Open details',
          content: (_) => span([.text('Body')]),
        ),
      );
      await pumpEventQueue();
      final trigger = web.document.getElementById(
        'details-trigger',
      ) as web.HTMLButtonElement;
      trigger.focus();
      trigger.click();
      await pumpEventQueue();
      final panel =
          web.document.getElementById('details') as web.HTMLDialogElement;
      expect(panel.matches(':modal'), true);
      expect(panel.getAttribute('data-presentation'), 'sheet');
      expect(
        panel.getBoundingClientRect().bottom,
        closeTo(web.window.innerHeight, 1),
      );
      panel.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true),
        ),
      );
      await pumpEventQueue();
      expect(c.isOpen, false);
      expect(web.document.activeElement, trigger);
    },
  );

  for (final (name, controller) in [
    ('tooltip', TooltipController<void>.new),
    ('hover card', HoverCardController<void>.new),
  ]) {
    testClient(
      'a press on the trigger of a $name closes the popups open beneath it',
      (tester) async {
        final popover = PopoverController<void, String>();
        final menu = SdkMenuController([const MenuEntry('a', 'A')]);
        final hint = controller();
        tester.pumpComponent(
          div([
            SdkPopover<void, String>(
              id: 'beneath',
              trigger: 'Filters',
              label: 'Filters',
              controller: popover,
              content: (_) => .text('Content'),
            ),
            SdkMenu(
              id: 'menu',
              label: 'Menu',
              modality: MenuModality.nonmodal,
              controller: menu,
            ),
            if (hint case final TooltipController<void> tip)
              SdkTooltip<void>(
                id: 'hint',
                trigger: 'Save',
                message: 'Saves the page',
                controller: tip,
              )
            else if (hint case final HoverCardController<void> card)
              SdkHoverCard<void>(
                id: 'hint',
                trigger: 'Save',
                href: '#save',
                controller: card,
                content: (_) => .text('Saves the page'),
              ),
          ]),
        );
        await pumpEventQueue();
        void press(String id) => web.document
            .getElementById(id)!
            .dispatchEvent(
              web.PointerEvent(
                'pointerdown',
                web.PointerEventInit(
                  bubbles: true,
                  cancelable: true,
                  isPrimary: true,
                  pointerType: 'mouse',
                ),
              ),
            );
        popover.open();
        await pumpEventQueue();
        hint.open();
        await pumpEventQueue();
        expect((popover.isOpen, hint.isOpen), (true, true));
        press('hint');
        await pumpEventQueue();
        expect(popover.isOpen, isTrue, reason: 'A press inside the $name.');
        press('hint-trigger');
        await pumpEventQueue();
        expect(popover.isOpen, isFalse);

        menu.setOpen(true);
        hint.open();
        await pumpEventQueue();
        expect((menu.open, hint.isOpen), (true, true));
        press('hint-trigger');
        await pumpEventQueue();
        expect(menu.open, isFalse);
      },
    );
  }

  testClient("a press on a tooltip's own trigger keeps its popover open", (
    tester,
  ) async {
    final popover = PopoverController<void, String>();
    final tip = TooltipController<void>();
    tester.pumpComponent(
      div([
        SdkPopover<void, String>(
          id: 'beneath',
          trigger: 'Filters',
          label: 'Filters',
          controller: popover,
          content: (_) => .text('Content'),
        ),
        SdkTooltip<void>(
          id: 'hint',
          trigger: '',
          message: 'Filters the list',
          externalTrigger: 'beneath-trigger',
          controller: tip,
        ),
      ]),
    );
    await pumpEventQueue();
    popover.open();
    await pumpEventQueue();
    tip.open();
    await pumpEventQueue();
    web.document
        .getElementById('beneath-trigger')!
        .dispatchEvent(
          web.PointerEvent('pointerdown', web.PointerEventInit(bubbles: true)),
        );
    await pumpEventQueue();
    expect(popover.isOpen, isTrue);
  });
}
