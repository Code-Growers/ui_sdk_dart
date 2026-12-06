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

import 'focus_fixture.dart';

// Ports of upstream create-popup: a popup animating out, the kit's focus
// return cases for our popups, and a shown popup's modal effects.

web.HTMLElement _el(String id) =>
    web.document.getElementById(id)! as web.HTMLElement;

void _escape([web.EventTarget? target]) =>
    (target ?? web.document.activeElement ?? web.document.body!).dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
      ),
    );

Future<void> _settle() async {
  await pumpEventQueue();
  await Future<void>.delayed(const Duration(milliseconds: 20));
  await pumpEventQueue();
}

/// What reached [el] pressed with the mouse at ([x], [y]): its pointerdown,
/// said prevented when it was, and its click.
List<String> _pressOn(web.Element el, num x, num y) {
  final heard = <String>[];
  final hear = ((web.Event event) => heard.add(
    '${event.type}${event.defaultPrevented ? ' prevented' : ''}',
  )).toJS;
  el.addEventListener('pointerdown', hear);
  el.addEventListener('click', hear);
  final down = web.PointerEvent(
    'pointerdown',
    web.PointerEventInit(
      bubbles: true,
      cancelable: true,
      composed: true,
      pointerType: 'mouse',
      button: 0,
      buttons: 1,
      clientX: x.round(),
      clientY: y.round(),
    ),
  );
  el.dispatchEvent(down);
  // The browser still sends the press's click after a prevented pointerdown.
  el.dispatchEvent(
    web.MouseEvent(
      'click',
      web.MouseEventInit(
        bubbles: true,
        cancelable: true,
        composed: true,
        detail: 1,
        clientX: x.round(),
        clientY: y.round(),
      ),
    ),
  );
  el.removeEventListener('pointerdown', hear);
  el.removeEventListener('click', hear);
  return heard;
}

/// A press on the backdrop of the modal dialog [id], left of its box.
void _pressBackdrop(String id) {
  final panel = _el(id);
  final box = panel.getBoundingClientRect();
  final x = (box.left / 2).round(), y = (box.top + box.height / 2).round();
  for (final type in ['pointerdown', 'click']) {
    panel.dispatchEvent(
      type == 'click'
          ? web.MouseEvent(
              type,
              web.MouseEventInit(
                bubbles: true,
                cancelable: true,
                detail: 1,
                clientX: x,
                clientY: y,
              ),
            )
          : web.PointerEvent(
              type,
              web.PointerEventInit(
                bubbles: true,
                cancelable: true,
                pointerType: 'mouse',
                button: 0,
                buttons: 1,
                clientX: x,
                clientY: y,
              ),
            ),
    );
  }
}

const _exitStyle =
    '@keyframes gapExit {to{opacity:0}} '
    '#p[data-closed]:is([open],:popover-open){animation:gapExit 10s linear} '
    '#p{width:200px;height:200px;padding:0;border:0} '
    '#after{position:fixed;left:10px;top:10px;width:20px;height:20px}';

void main() {
  // a popup animating out
  for (final modal in [false, true]) {
    testClient(
      'lets a press on its content through to the page, modal: $modal',
      (tester) async {
        final c = PopoverController<void, void>();
        tester.pumpComponent(
          div([
            Component.element(tag: 'style', children: [.text(_exitStyle)]),
            SdkPopover<void, void>(
              id: 'p',
              label: 'Share',
              trigger: 'Share',
              modal: modal,
              controller: c,
              content: (_) => button(id: 'inside', [.text('Copy link')]),
            ),
            button(id: 'after', [.text('After')]),
          ]),
        );
        await pumpEventQueue();
        _el('p-trigger').click();
        await _settle();
        expect(c.isOpen, isTrue);
        final panel = _el('p');
        _escape(_el('inside'));
        await _settle();
        expect(c.isOpen, isFalse);
        expect(panel.isConnected && panel.hasAttribute('data-closed'), isTrue);
        expect(panel.getAnimations().toDart, isNotEmpty, reason: 'Exiting.');
        // Lay the page's button under the exiting content.
        final box = panel.getBoundingClientRect();
        final after = _el('after')
          ..style.left = '${box.left + 50}px'
          ..style.top = '${box.top + 50}px';
        final hit = web.document.elementFromPoint(box.left + 55, box.top + 55);
        expect(hit, after, reason: 'An exiting popup is inert.');
        expect(_pressOn(after, box.left + 55, box.top + 55), [
          'pointerdown',
          'click',
        ]);
        expect(panel.hasAttribute('data-closed') && panel.isConnected, isTrue);
      },
    );
  }

  Component backdropDialog(DialogController<void, void> c) => div([
    Component.element(tag: 'style', children: [.text(_exitStyle)]),
    SdkDialog<void, void>(
      id: 'p',
      title: 'Share',
      trigger: 'Share',
      controller: c,
      content: (_) => button(id: 'inside', [.text('Copy link')]),
    ),
    button(id: 'after', [.text('After')]),
  ]);

  testClient(
    'a modal dialog a press on its backdrop closed swallows the next press there',
    (tester) async {
      final c = DialogController<void, void>();
      tester.pumpComponent(backdropDialog(c));
      await pumpEventQueue();
      _el('p-trigger').click();
      await _settle();
      _pressBackdrop('p');
      await _settle();
      expect(c.isOpen, isFalse);
      final panel = _el('p');
      expect(panel.getAnimations().toDart, isNotEmpty, reason: 'Exiting.');
      final box = panel.getBoundingClientRect();
      final after = _el('after');
      expect(_pressOn(after, box.left / 2, box.top + 10), [
        'pointerdown prevented',
      ]);
      expect(_pressOn(after, box.left + 50, box.top + 50), [
        'pointerdown',
        'click',
      ]);
      expect(panel.hasAttribute('data-closed') && panel.isConnected, isTrue);
    },
  );

  testClient(
    'a modal dialog closed with Escape lets a press on its backdrop through to the page',
    (tester) async {
      final c = DialogController<void, void>();
      tester.pumpComponent(backdropDialog(c));
      await pumpEventQueue();
      _el('p-trigger').click();
      await _settle();
      _escape(_el('inside'));
      await _settle();
      expect(c.isOpen, isFalse);
      final panel = _el('p');
      expect(panel.getAnimations().toDart, isNotEmpty, reason: 'Exiting.');
      final box = panel.getBoundingClientRect();
      expect(_pressOn(_el('after'), box.left / 2, box.top + 10), [
        'pointerdown',
        'click',
      ]);
    },
  );

  testClient(
    "a modal dialog closed by a press on its backdrop lets the next click through when the press's own click never comes",
    (tester) async {
      final c = DialogController<void, void>();
      tester.pumpComponent(backdropDialog(c));
      await pumpEventQueue();
      final trigger = _el('p-trigger');
      trigger.click();
      await _settle();
      _pressBackdrop('p');
      await _settle();
      expect(c.isOpen, isFalse);
      trigger.focus();
      // A key's click, like Space on the trigger, has no press detail.
      trigger.click();
      await _settle();
      expect(c.isOpen, isTrue);
    },
  );

  // our popups on the kit
  testClient(
    'Popover closing after the trigger that opened it is gone and another binds moves focus past it',
    (tester) async {
      final c = PopoverController<void, void>();
      var grace = true, linus = false;
      late void Function(void Function()) update;
      Component trigger(String id) => SdkPopoverTrigger<void, void>(
        key: ValueKey(id),
        id: id,
        popoverId: 'p',
        controller: c,
        child: .text(id),
      );
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return div([
              div([
                trigger('ada'),
                if (grace) trigger('grace'),
                button(key: ValueKey('after'), id: 'after', [.text('After')]),
                if (linus) trigger('linus'),
              ]),
              SdkPopover<void, void>(
                id: 'p',
                label: 'Share',
                trigger: 'Primary',
                controller: c,
                content: (_) => button(id: 'inside', [.text('Copy link')]),
              ),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      _el('grace')
        ..focus()
        ..click();
      await _settle();
      _el('inside').focus();
      update(() {
        grace = false;
        linus = true;
      });
      await _settle();
      _escape(_el('inside'));
      await _settle();
      expect(c.isOpen, isFalse);
      expect(web.document.activeElement?.id, 'after');
    },
  );

  testClient(
    'Popover closing from its other trigger after the one that opened it is gone leaves focus there',
    (tester) async {
      final c = PopoverController<void, void>();
      var grace = true;
      late void Function(void Function()) update;
      Component trigger(String id) => SdkPopoverTrigger<void, void>(
        key: ValueKey(id),
        id: id,
        popoverId: 'p',
        controller: c,
        child: .text(id),
      );
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return div([
              div([
                trigger('ada'),
                if (grace) trigger('grace'),
                button(key: ValueKey('after'), id: 'after', [.text('After')]),
              ]),
              SdkPopover<void, void>(
                id: 'p',
                label: 'Share',
                trigger: 'Primary',
                controller: c,
                content: (_) => button(id: 'inside', [.text('Copy link')]),
              ),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      _el('grace')
        ..focus()
        ..click();
      await _settle();
      update(() => grace = false);
      await _settle();
      _el('ada').focus();
      await _settle();
      _escape(_el('ada'));
      await _settle();
      expect(c.isOpen, isFalse);
      expect(web.document.activeElement?.id, 'ada');
    },
  );

  testClient(
    'Dialog opened from a popover whose trigger is then removed returns focus past that trigger',
    (tester) async {
      final menu = PopoverController<void, void>();
      final confirm = DialogController<void, void>();
      var grace = true;
      late void Function(void Function()) update;
      Component trigger(String id) => SdkPopoverTrigger<void, void>(
        key: ValueKey(id),
        id: id,
        popoverId: 'p',
        controller: menu,
        child: .text(id),
      );
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return div([
              div([
                trigger('ada'),
                if (grace) trigger('grace'),
                button(key: ValueKey('after'), id: 'after', [.text('After')]),
              ]),
              SdkPopover<void, void>(
                id: 'p',
                label: 'Actions',
                trigger: 'Primary',
                controller: menu,
                content: (_) => button(id: 'delete', [.text('Delete')]),
              ),
              SdkDialog<void, void>(
                id: 'd',
                title: 'Delete?',
                controller: confirm,
                content: (_) => button(id: 'yes', [.text('Confirm')]),
              ),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      _el('grace')
        ..focus()
        ..click();
      await _settle();
      _el('delete').focus();
      confirm.open();
      await _settle();
      menu.close();
      await _settle();
      update(() => grace = false);
      await _settle();
      _el('yes').focus();
      _escape(_el('yes'));
      await _settle();
      expect(confirm.isOpen, isFalse);
      expect(web.document.activeElement?.id, 'after');
    },
  );

  testClient(
    'Popover opened from a contenteditable keeps a caret the app placed in it while open',
    (tester) async {
      final c = PopoverController<void, void>();
      tester.pumpComponent(
        div([
          div(
            id: 'editor',
            attributes: {'contenteditable': 'true'},
            [.text('Hello world')],
          ),
          SdkPopover<void, void>(
            id: 'p',
            label: 'Link',
            trigger: 'Link',
            controller: c,
            initialFocusSelector: '#url',
            content: (_) => input(id: 'url', attributes: {'aria-label': 'URL'}),
          ),
        ]),
      );
      await pumpEventQueue();
      final editor = _el('editor')..focus();
      web.document.getSelection()!.collapse(editor.firstChild, 11);
      c.open();
      await _settle();
      expect(web.document.activeElement?.id, 'url');
      final link = editor.appendChild(web.document.createTextNode(' link'));
      web.document.getSelection()!.collapse(link, 5);
      _escape(_el('url'));
      await _settle();
      expect(c.isOpen, isFalse);
      expect(web.document.activeElement, editor);
      expect(web.document.getSelection()!.anchorNode, link);
      expect(web.document.getSelection()!.anchorOffset, 5);
    },
  );

  testClient(
    'Popover opened from code after the trigger that opened it last is gone returns focus to its other trigger',
    (tester) async {
      final c = PopoverController<void, void>();
      var grace = true;
      late void Function(void Function()) update;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return div([
              SdkPopover<void, void>(
                id: 'p',
                label: 'Share',
                trigger: 'Ada',
                controller: c,
                initialFocusSelector: '#inside',
                content: (_) => button(id: 'inside', [.text('Copy link')]),
              ),
              if (grace)
                SdkPopoverTrigger<void, void>(
                  id: 'grace',
                  popoverId: 'p',
                  controller: c,
                  child: .text('Grace'),
                ),
              button(id: 'after', [.text('After')]),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      _el('grace')
        ..focus()
        ..click();
      await _settle();
      update(() => grace = false);
      await _settle();
      _escape();
      await _settle();
      (web.document.activeElement as web.HTMLElement?)?.blur();
      c.open();
      await _settle();
      _escape();
      await _settle();
      expect(c.isOpen, isFalse);
      expect(web.document.activeElement?.id, 'p-trigger');
    },
  );

  testClient(
    'Popover opened by its open option after the trigger that opened it last is gone returns focus to its other trigger',
    (tester) async {
      late PopoverController<void, void> c;
      var open = false, grace = true;
      late void Function(void Function()) update;
      c = PopoverController<void, void>(
        controlledOpen: false,
        onOpenChange: (change) => update(() => open = change.value),
      );
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            c.syncOpen(open);
            return div([
              SdkPopover<void, void>(
                id: 'p',
                label: 'Share',
                trigger: 'Ada',
                controller: c,
                content: (_) => button(id: 'inside', [.text('Copy link')]),
              ),
              if (grace)
                SdkPopoverTrigger<void, void>(
                  id: 'grace',
                  popoverId: 'p',
                  controller: c,
                  child: .text('Grace'),
                ),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      _el('grace').click();
      await _settle();
      expect(c.isOpen, isTrue);
      _el('inside').focus();
      update(() {
        grace = false;
        open = false;
      });
      await _settle();
      update(() => open = true);
      await _settle();
      _el('inside').focus();
      update(() => open = false);
      await _settle();
      expect(c.isOpen, isFalse);
      expect(web.document.activeElement?.id, 'p-trigger');
    },
  );

  testClient('Hover Card opens on keyboard focus and Escape closes it', (
    tester,
  ) async {
    final c = HoverCardController<void>(delay: Duration.zero);
    tester.pumpComponent(
      div([
        SdkHoverCard<void>(
          id: 'p',
          trigger: 'Ada',
          href: '/ada',
          controller: c,
          content: (_) => .text('Wrote the first program.'),
        ),
      ]),
    );
    await pumpEventQueue();
    final trigger = _el('p-trigger');
    focusOn(trigger);
    await _settle();
    // A page without focus, like Firefox's headless runner, shows no focus
    // ring at all, and the card opens only on a visible focus.
    if (!web.document.hasFocus() && !trigger.matches(':focus-visible')) {
      markTestSkipped('The page has no focus, so no focus is visible.');
      return;
    }
    expect(trigger.matches(':focus-visible'), isTrue);
    expect(c.isOpen, isTrue);
    _escape(trigger);
    await _settle();
    expect(c.isOpen, isFalse);
    expect(web.document.activeElement, trigger);
  });

  // a shown popup's modal effects
  const modals = <String, ({bool? modal, bool trap})>{
    'undefined': (modal: null, trap: false),
    'false': (modal: false, trap: false),
    'true': (modal: true, trap: false),
    'trap-focus': (modal: null, trap: true),
  };
  for (final name in ['Dialog', 'Popover']) {
    for (final from in modals.keys) {
      for (final to in modals.keys.where((to) => to != from)) {
        testClient('$name follows modal from $from to $to while open', (
          tester,
        ) async {
          final dialog = DialogController<void, void>(initialOpen: true);
          final popover = PopoverController<void, void>(initialOpen: true);
          var modal = modals[from]!;
          late void Function(void Function()) update;
          tester.pumpComponent(
            StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                Component content(void _) =>
                    button(id: 'inside', [.text('Copy link')]);
                return div([
                  button(
                    id: 'outside',
                    attributes: {
                      'style': 'position:fixed;left:0;bottom:0;width:40px',
                    },
                    [.text('Outside')],
                  ),
                  if (name == 'Dialog')
                    SdkDialog<void, void>(
                      id: 'p',
                      title: 'Share',
                      trigger: 'Share',
                      modal: modal.modal,
                      trapFocus: modal.trap,
                      controller: dialog,
                      content: content,
                    )
                  else
                    SdkPopover<void, void>(
                      id: 'p',
                      label: 'Share',
                      trigger: 'Share',
                      modal: modal.modal,
                      trapFocus: modal.trap,
                      initialFocusSelector: '#inside',
                      controller: popover,
                      content: content,
                    ),
                ]);
              },
            ),
          );
          await _settle();
          final focused = web.document.activeElement;
          update(() => modal = modals[to]!);
          await _settle();
          final inertAndLock = modal.modal ?? (name == 'Dialog' && !modal.trap);
          expect(name == 'Dialog' ? dialog.isOpen : popover.isOpen, isTrue);
          // A panel that changes element hands focus to its new copy. Turning
          // modal with focus on the page body, a native modal dialog's
          // showModal moves focus into the popup.
          if (inertAndLock && focused == web.document.body) {
            expect(web.document.activeElement, isNot(web.document.body));
          } else {
            expect(web.document.activeElement?.id, focused?.id);
          }
          final outside = _el('outside');
          final box = outside.getBoundingClientRect();
          final hit = web.document.elementFromPoint(
            box.left + 5,
            box.top + box.height / 2,
          );
          expect(hit != outside, inertAndLock, reason: 'outside inert');
          final root = web.document.documentElement! as web.HTMLElement;
          final locked =
              root.style.overflowY == 'hidden' ||
              web.document.body!.style.overflowY == 'hidden';
          expect(locked, inertAndLock, reason: 'page scroll locked');
        });
      }
    }
  }

  const modalities = <String, PopupModality?>{
    'undefined': null,
    'false': PopupModality.nonmodal,
    'true': PopupModality.modal,
    'pointer': PopupModality.pointer,
  };
  // A modal combobox renders its own input inside the native modal, so focus
  // moves between the field and that input; only Select is ported here.
  for (final name in ['Select']) {
    for (final from in modalities.keys) {
      for (final to in modalities.keys.where((to) => to != from)) {
        testClient('$name follows modal from $from to $to while open', (
          tester,
        ) async {
          final select = SelectController(const [
            SelectOption('apple', 'Apple'),
          ], initialOpen: true);
          final combobox = ComboboxController(const [
            SelectOption('apple', 'Apple'),
          ], initialOpen: true);
          var modality = modalities[from];
          late void Function(void Function()) update;
          tester.pumpComponent(
            StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return div([
                  button(
                    id: 'outside',
                    attributes: {
                      'style': 'position:fixed;left:0;bottom:0;width:40px',
                    },
                    [.text('Outside')],
                  ),
                  if (name == 'Select')
                    SdkSelect(
                      id: 'p',
                      label: 'Fruit',
                      placeholder: 'Fruit',
                      // Upstream's default: focus moves into the list.
                      virtualFocus: false,
                      modality: modality,
                      controller: select,
                    )
                  else
                    SdkCombobox(
                      id: 'p',
                      label: 'Fruit',
                      modality: modality,
                      controller: combobox,
                    ),
                ]);
              },
            ),
          );
          await _settle();
          final focused = web.document.activeElement;
          update(() => modality = modalities[to]);
          await _settle();
          final inertAndLock = modality == PopupModality.modal;
          expect(name == 'Select' ? select.isOpen : combobox.isOpen, isTrue);
          // A panel that changes element hands focus to its new copy. Turning
          // modal with focus on the page body, a native modal dialog's
          // showModal moves focus into the popup.
          if (inertAndLock && focused == web.document.body) {
            expect(web.document.activeElement, isNot(web.document.body));
          } else {
            expect(web.document.activeElement?.id, focused?.id);
          }
          final outside = _el('outside');
          final box = outside.getBoundingClientRect();
          final hit = web.document.elementFromPoint(
            box.left + 5,
            box.top + box.height / 2,
          );
          expect(hit != outside, inertAndLock, reason: 'outside inert');
          final root = web.document.documentElement! as web.HTMLElement;
          final locked =
              root.style.overflowY == 'hidden' ||
              web.document.body!.style.overflowY == 'hidden';
          expect(locked, inertAndLock, reason: 'page scroll locked');
        });
      }
    }
  }

  for (final modal in [false, true]) {
    testClient(
      'a child shown outside its parent stays usable when the parent turns modal, child modal: $modal',
      (tester) async {
        final parent = DialogController<void, void>(initialOpen: true);
        final child = DialogController<void, void>();
        var parentModal = false;
        late void Function(void Function()) update;
        tester.pumpComponent(
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return div([
                div(id: 'host', []),
                SdkDialog<void, void>(
                  id: 'parent',
                  title: 'Parent',
                  modal: parentModal,
                  controller: parent,
                  content: (_) => div([
                    SdkDialogTrigger<void, void>(
                      id: 'child-trigger',
                      dialogId: 'child',
                      label: 'Child',
                      controller: child,
                    ),
                    // Shown outside its parent, in the page's host.
                    SdkDialog<void, void>(
                      id: 'child',
                      container: '#host',
                      title: 'Child',
                      modal: modal,
                      controller: child,
                      content: (_) => button(id: 'child-inside', [.text('Go')]),
                    ),
                  ]),
                ),
              ]);
            },
          ),
        );
        await _settle();
        child.open();
        await _settle();
        update(() => parentModal = true);
        await _settle();
        final content = _el('child');
        expect(content.closest('[inert]'), isNull);
        final inside = _el('child-inside')..focus();
        expect(web.document.activeElement, inside);
        final box = inside.getBoundingClientRect();
        expect(
          web.document.elementFromPoint(
            box.left + box.width / 2,
            box.top + box.height / 2,
          ),
          inside,
        );
      },
    );
  }

  testClient(
    "a modal makes a carousel's slides inert, and leaves a status region live",
    (tester) async {
      final view = DialogController<void, void>();
      tester.pumpComponent(
        div([
          SdkCarousel(
            id: 'photos',
            label: 'Photos',
            controller: CarouselController(slideCount: 2),
            slideBuilder: (i) => div([.text(i == 0 ? 'One' : 'Two')]),
          ),
          SdkDialog<void, void>(
            id: 'view',
            title: 'View',
            controller: view,
            content: (_) => button(id: 'view-inside', [.text('Go')]),
          ),
        ]),
      );
      await _settle();
      // The page's status region, appended outside the app before the modal opens.
      final status = web.document.body!.appendChild(
        web.document.createElement('div')..setAttribute('role', 'status'),
      ) as web.HTMLElement;
      addTearDown(() => status.remove());
      view.open();
      await _settle();
      bool inert(web.Element? node) => node?.closest('[inert]') != null;
      final slides = web.document.querySelector(
        '#photos [data-slot=carousel-content]',
      );
      expect(slides?.getAttribute('aria-live'), 'polite');
      expect(inert(slides), isTrue);
      expect(
        inert(
          web.document.querySelector('#photos [data-slot=carousel-viewport]'),
        ),
        isTrue,
      );
      expect(inert(status), isFalse);
    },
  );

  testClient("a modal makes a quiet output and a calendar's heading inert", (
    tester,
  ) async {
    final view = DialogController<void, void>();
    tester.pumpComponent(
      div([
        SdkCalendar(id: 'month', controller: CalendarController()),
        SdkDialog<void, void>(
          id: 'quiet-view',
          title: 'View',
          controller: view,
          content: (_) => button([.text('Go')]),
        ),
      ]),
    );
    await _settle();
    final quiet = web.document.body!.appendChild(
      web.document.createElement('output')
        ..setAttribute('role', 'status')
        ..setAttribute('aria-live', 'off')
        ..textContent = '50',
    ) as web.HTMLElement;
    final heading = web.document.body!.appendChild(
      web.document.createElement('h2')
        ..setAttribute('data-slot', 'calendar-heading')
        ..setAttribute('aria-live', 'polite')
        ..textContent = 'May',
    ) as web.HTMLElement;
    // A live status region keeps the page on explicit inert, so the quiet
    // regions are checked against the live-region rule rather than the
    // browser's own modal.
    final status = web.document.body!.appendChild(
      web.document.createElement('div')..setAttribute('role', 'status'),
    ) as web.HTMLElement;
    addTearDown(() {
      quiet.remove();
      heading.remove();
      status.remove();
    });
    view.open();
    await _settle();
    bool inert(web.Element? node) => node?.closest('[inert]') != null;
    expect(inert(quiet), isTrue);
    expect(inert(heading), isTrue);
    expect(inert(status), isFalse);
    final own = web.document.querySelector(
      '#month [data-slot=calendar-heading]',
    );
    expect(own?.getAttribute('aria-live'), 'polite');
    expect(inert(own), isTrue);
  });

  testClient(
    "page content moved into the open dialog can be used, and keeps the page's "
    'own inert',
    (tester) async {
      final view = DialogController<void, void>();
      tester.pumpComponent(
        div([
          button(id: 'before', [.text('Before')]),
          SdkDialog<void, void>(
            id: 'moved-into',
            title: 'View',
            controller: view,
            content: (_) => button([.text('Go')]),
          ),
        ]),
      );
      await _settle();
      final parked = web.document.createElement('section')..id = 'parked';
      parked.append(
        web.document.createElement('p')
          ..setAttribute('role', 'status')
          ..textContent = 'Saved',
      );
      var pressed = false;
      final moved = web.HTMLButtonElement()
        ..id = 'parked-button'
        ..textContent = 'Parked';
      moved.addEventListener('click', ((web.Event _) => pressed = true).toJS);
      final own = web.HTMLButtonElement()
        ..id = 'page-inert'
        ..setAttribute('inert', '');
      parked
        ..append(moved)
        ..append(own);
      web.document.body!.append(parked);
      addTearDown(() => parked.remove());
      bool inert(web.Element? node) => node?.closest('[inert]') != null;
      view.open();
      await _settle();
      expect(inert(moved), isTrue);
      _el('moved-into').append(parked);
      await _settle();
      expect(inert(moved), isFalse);
      moved.click();
      expect(pressed, isTrue);
      expect(own.hasAttribute('inert'), isTrue);
      _escape(moved);
      await _settle();
      expect(view.isOpen, isFalse);
      expect(inert(_el('before')), isFalse);
    },
  );
}
