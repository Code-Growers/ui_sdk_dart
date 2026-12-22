@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:ui_sdk_jaspr/src/popup_geometry.dart';
import 'package:universal_web/web.dart' as web;

import 'remount.dart';

class _PortalFixture extends StatefulComponent {
  const _PortalFixture();
  @override
  State<_PortalFixture> createState() => _FixtureState();
}

class _FixtureState extends State<_PortalFixture> {
  bool visible = true;
  String target = '#one';
  final c = CheckboxController();
  final registry = ObservationRegistry();
  @override
  Component build(BuildContext context) => div([
    div(id: 'one', [
      span([.text('Original')]),
    ]),
    div(id: 'two', []),
    button(id: 'move', onClick: () => setState(() => target = '#two'), []),
    button(id: 'remove', onClick: () => setState(() => visible = false), []),
    if (visible)
      SdkObservationScope(
        registry: registry,
        child: SdkPortal(
          container: target,
          child: SdkCheckbox(
            id: 'remote',
            controller: c,
            child: .text('Remote'),
          ),
        ),
      ),
    button(id: 'inspect', onClick: () => c.toggle(), [.text('Inspect')]),
    span(id: 'sibling', [.text('Local')]),
  ]);
}

void main() {
  testClient('portalled popover follows its detached trigger in tab order', (
    tester,
  ) async {
    final c = PopoverController<void, void>();
    tester.pumpComponent(
      div([
        div(id: 'portals', []),
        SdkPopover<void, void>(
          id: 'preview',
          label: 'Preview',
          trigger: 'Show',
          controller: c,
          container: '#portals',
          initialFocus: PopoverFocus.none,
          content: (_) => div(id: 'preview-host', []),
        ),
        button(id: 'before', [.text('Before owner')]),
        SdkPopoverTrigger<void, void>(
          id: 'owner',
          popoverId: 'preview',
          controller: c,
          child: .text('Show preview'),
        ),
        button(disabled: true, [.text('Disabled')]),
        div(id: 'after-host', []),
      ]),
    );
    await pumpEventQueue();
    web.HTMLElement el(String id) =>
        web.document.getElementById(id) as web.HTMLElement;
    final owner = el('owner');
    owner.focus();
    owner.click();
    await pumpEventQueue();
    expect(el('portals').contains(el('preview')), isTrue);
    final content = el('preview-host')
        .attachShadow(web.ShadowRootInit(mode: 'open'));
    final first = web.HTMLButtonElement()..textContent = 'First';
    final last = web.HTMLButtonElement()..textContent = 'Last';
    content.appendChild(first);
    content.appendChild(last);
    final after = el('after-host')
        .attachShadow(web.ShadowRootInit(mode: 'open'));
    final field = web.HTMLInputElement();
    after.appendChild(field);
    bool tab(web.HTMLElement from, {bool back = false}) {
      final event = web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(
          key: 'Tab',
          shiftKey: back,
          bubbles: true,
          cancelable: true,
          composed: true,
        ),
      );
      from.dispatchEvent(event);
      return event.defaultPrevented;
    }

    expect(tab(owner), isTrue);
    expect(content.activeElement, first);
    expect(tab(first), isFalse);
    expect(tab(first, back: true), isTrue);
    expect(web.document.activeElement, owner);
    expect(c.isOpen, isTrue);
    last.focus();
    expect(tab(last), isTrue);
    expect(after.activeElement, field);
    if (!web.document.hasFocus()) {
      field.dispatchEvent(
        web.FocusEvent(
          'focusin',
          web.FocusEventInit(bubbles: true, composed: true),
        ),
      );
    }
    expect(c.isOpen, isFalse);
  });
  for (final detached in [false, true]) {
    testClient(
      'portalled nonmodal dialog tabs back to its opener (detached=$detached)',
      (tester) async {
        final c = DialogController<void, void>();
        tester.pumpComponent(
          div([
            div(id: 'portals', []),
            SdkDialog<void, void>(
              id: 'inspector',
              title: 'Inspector',
              controller: c,
              modal: false,
              container: '#portals',
              content: (_) => button(id: 'field', [.text('Field')]),
            ),
            if (detached)
              SdkDialogTrigger<void, void>(
                id: 'owner',
                dialogId: 'inspector',
                label: 'Inspect',
                controller: c,
              )
            else
              button(id: 'owner', [.text('Selection')]),
            button(id: 'after-owner', [.text('Following control')]),
          ]),
        );
        await pumpEventQueue();
        web.HTMLElement el(String id) =>
            web.document.getElementById(id) as web.HTMLElement;
        final owner = el('owner');
        owner.focus();
        if (detached) {
          owner.click();
        } else {
          c.open();
        }
        await pumpEventQueue();
        bool tab(web.HTMLElement from, {bool back = false}) {
          final e = web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(
              key: 'Tab',
              shiftKey: back,
              bubbles: true,
              cancelable: true,
            ),
          );
          from.dispatchEvent(e);
          return e.defaultPrevented;
        }

        final first = el('field');
        first.focus();
        expect(tab(first, back: true), isTrue);
        expect(web.document.activeElement, owner);
        expect(tab(owner), detached);
        if (detached) expect(web.document.activeElement, first);
        final close = el(
          'inspector',
        ).querySelector('[data-dialog-close]') as web.HTMLElement;
        close.focus();
        expect(tab(close), isTrue);
        expect(web.document.activeElement, el('after-owner'));
        expect(c.isOpen, isTrue);
        c.close();
      },
    );
  }
  for (final (parentPortal, childContainer) in [
    (false, null),
    (true, null),
    (false, '#popups'),
    (true, '#popups'),
    (false, 'body'),
    (true, 'body'),
  ]) {
    testClient(
      'initially open nested dialogs keep the child on top (parent portal=$parentPortal, child portal=$childContainer)',
      (tester) async {
        final parent = DialogController<void, void>()..open();
        final child = DialogController<void, void>()..open();
        tester.pumpComponent(
          div([
            div(id: 'popups', []),
            SdkDialog(
              id: 'parent',
              controller: parent,
              title: 'Parent',
              container: parentPortal ? '#popups' : null,
              content: (_) => SdkDialog(
                id: 'child',
                controller: child,
                title: 'Child',
                container: childContainer,
                initialFocusSelector: '#done',
                content: (_) => button(id: 'done', [.text('Done')]),
              ),
            ),
          ]),
        );
        await pumpEventQueue();
        final panel =
            web.document.getElementById('child') as web.HTMLDialogElement;
        expect(child.isOpen, isTrue);
        expect(parent.isOpen, isTrue);
        expect(panel.matches(':modal'), isTrue);
        expect(web.document.activeElement?.id, 'done');
        final box = panel.getBoundingClientRect();
        expect(
          web.document
              .elementFromPoint(
                box.left + box.width / 2,
                box.top + box.height / 2,
              )
              ?.closest('dialog')
              ?.id,
          'child',
        );
        if (parentPortal) {
          expect(web.document.querySelector('#popups #parent'), isNotNull);
        }
        if (childContainer != null) {
          expect(
            panel.closest('[data-portal-host]')?.parentElement,
            web.document.querySelector(childContainer),
          );
        }
        final escape = web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
        );
        web.document.activeElement!.dispatchEvent(escape);
        expect(escape.defaultPrevented, isTrue);
        await pumpEventQueue();
        expect(child.isOpen, isFalse);
        expect(parent.isOpen, isTrue);
      },
    );
  }

  testClient(
    'an initially visible tooltip warms its neighbor and a separate group stays cold',
    (tester) async {
      final group = TooltipGroup();
      final initial = TooltipController<void>(group: group, initialOpen: true);
      final neighbor = TooltipController<void>(
        group: group,
        delay: const Duration(seconds: 10),
      );
      final separate = TooltipController<void>(
        group: TooltipGroup(),
        delay: const Duration(seconds: 10),
      );
      tester.pumpComponent(
        div([
          for (final (name, controller) in [
            ('one', initial),
            ('two', neighbor),
            ('three', separate),
          ])
            SdkTooltip(
              id: name,
              trigger: name,
              message: 'Hint $name',
              controller: controller,
            ),
        ]),
      );
      await pumpEventQueue();
      void pointer(String id, String type) => web.document
          .getElementById('$id-trigger')!
          .dispatchEvent(
            web.PointerEvent(type, web.PointerEventInit(pointerType: 'mouse')),
          );
      pointer('two', 'pointerenter');
      expect(neighbor.isOpen, isTrue);
      expect(initial.isOpen, isFalse);
      await pumpEventQueue();
      expect(
        web.document.getElementById('two')!.hasAttribute('data-instant'),
        isTrue,
      );
      pointer('three', 'pointerenter');
      expect(separate.isOpen, isFalse);
      pointer('three', 'pointerleave');
      tester.remount(div([]));
      await pumpEventQueue();
    },
  );

  testClient(
    'virtual bounds position the panel through imperative payload changes',
    (tester) async {
      final c = PopoverController<String, void>();
      tester.pumpComponent(
        SdkPopover(
          id: 'virtual-popup',
          trigger: 'Open',
          label: 'Details',
          controller: c,
          align: PopupAlign.start,
          gap: 0,
          content: (value) => .text(value ?? ''),
        ),
      );
      await pumpEventQueue();
      c.open(payload: 'first', anchor: (x: 120, y: 80, width: 10, height: 15));
      await pumpEventQueue();
      final panel =
          web.document.getElementById('virtual-popup') as web.HTMLElement;
      expect(panel.getBoundingClientRect().left, closeTo(120, 1));
      expect(panel.getBoundingClientRect().top, closeTo(95, 1));
      c.open(
        payload: 'second',
        anchor: (x: 150, y: 100, width: 25, height: 20),
      );
      await pumpEventQueue();
      expect(panel.getBoundingClientRect().left, closeTo(150, 1));
      expect(panel.getBoundingClientRect().top, closeTo(120, 1));
      c.close();
      tester.remount(div([]));
      await pumpEventQueue();
    },
  );

  testClient(
    'a rendered anchor reports each disappearance once and keeps its last position on veto',
    (tester) async {
      var veto = true;
      final reasons = <PopupReason>[];
      final c = PopoverController<void, void>(
        onOpenChange: (event) {
          if (event.reason != PopupReason.anchorHidden) return;
          reasons.add(event.reason);
          if (veto) event.cancel();
        },
      );
      tester.pumpComponent(
        div([
          div(id: 'anchor-wrapper', [
            div(
              id: 'contents-anchor',
              attributes: {'style': 'display:contents'},
              [
                div(
                  attributes: {
                    'style': 'position:fixed;left:80px;top:70px;width:70px;height:30px',
                  },
                  [],
                ),
              ],
            ),
          ]),
          SdkPopover(
            id: 'hidden-anchor-popup',
            trigger: 'Open',
            label: 'Popover',
            initialFocus: PopoverFocus.none,
            controller: c,
            anchorElement: () =>
                web.document.getElementById('contents-anchor')
                    as web.HTMLElement?,
            align: PopupAlign.start,
            content: (_) => .text('Content'),
          ),
        ]),
      );
      await pumpEventQueue();
      final result = c.open();
      await pumpEventQueue();
      final panel =
          web.document.getElementById('hidden-anchor-popup') as web.HTMLElement;
      final parent =
          web.document.getElementById('anchor-wrapper') as web.HTMLElement;
      expect(panel.getBoundingClientRect().left, closeTo(80, 1));
      parent.style.display = 'none';
      await pumpEventQueue();
      expect(reasons, [PopupReason.anchorHidden]);
      expect(c.isOpen, true);
      expect(panel.getBoundingClientRect().left, closeTo(80, 1));
      parent.style.color = 'black';
      await pumpEventQueue();
      expect(reasons.length, 1);
      parent.style.display = '';
      await pumpEventQueue();
      veto = false;
      parent.style.display = 'none';
      await pumpEventQueue();
      expect(c.isOpen, false);
      expect((await result)!.reason, PopupReason.anchorHidden);
      expect(reasons.length, 2);
    },
  );
  testClient(
    'placement removes popup transforms inside a scaled containing block',
    (tester) async {
      const transform = 'rotate(23deg) scale(.8)';
      tester.pumpComponent(
        div(
          attributes: {
            'style': 'position:fixed;left:35px;top:55px;width:350px;height:250px;transform:scale(1.25);transform-origin:0 0',
          },
          [
            div(
              id: 'transformed-popup',
              attributes: {
                'style': 'position:fixed;width:80px;height:40px;transform-origin:14px 8px',
              },
              [],
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final panel =
          web.document.getElementById('transformed-popup') as web.HTMLElement;
      const anchor = (x: 200.0, y: 150.0, width: 50.0, height: 32.0);
      for (var attempt = 0; attempt < 3; attempt++) {
        panel.style.transform = transform;
        panel.style.setProperty('translate', '25% -5px');
        panel.style.setProperty('rotate', '5deg');
        final placement = positionPopup(
          panel,
          anchor,
          side: PopupSide.bottom,
          align: PopupAlign.start,
          gap: 4,
          rtl: false,
        );
        expect(placement.scaleX, closeTo(1.25, .01));
        expect(placement.scaleY, closeTo(1.25, .01));
        expect(panel.getAttribute('data-align'), 'start');
        expect(
          double.parse(
            panel.style.getPropertyValue('--anchor-width').replaceAll('px', ''),
          ),
          closeTo(40, .02),
        );
        panel.style.transform = 'none';
        panel.style.removeProperty('translate');
        panel.style.removeProperty('rotate');
        final position = panel.getBoundingClientRect();
        expect(position.left, closeTo(200, .8));
        expect(position.top, closeTo(187, .8));
      }
    },
  );

  testClient(
    'portalled select receives pointer selection and tooltip uses an independent anchor',
    (tester) async {
      final select = SelectController(const [SelectOption('yes', 'Yes')]);
      final hint = TooltipController<void>(shortcutHint: 'mod+s');
      tester.pumpComponent(
        div([
          div(id: 'overlay-target', []),
          div(
            id: 'anchor',
            attributes: {
              'style':
                  'position:fixed;top:150px;left:180px;width:90px;height:20px',
            },
            [],
          ),
          SdkSelect(
            id: 'pick',
            label: 'Pick',
            placeholder: 'Choose',
            controller: select,
            container: '#overlay-target',
          ),
          SdkTooltip(
            id: 'tip',
            trigger: 'Save',
            message: 'Save changes',
            controller: hint,
            showShortcut: true,
            container: '#overlay-target',
            anchorElement: () =>
                web.document.getElementById('anchor') as web.HTMLElement?,
            arrow: span([.text('^')]),
          ),
        ]),
      );
      await pumpEventQueue();
      select.open();
      await pumpEventQueue();
      final target = web.document.getElementById('overlay-target')!;
      final option = target.querySelector('[role=option]') as web.HTMLElement;
      option.dispatchEvent(
        web.PointerEvent('pointerdown', web.PointerEventInit(bubbles: true)),
      );
      option.click();
      await pumpEventQueue();
      expect(select.selected, 'yes');
      hint.open();
      await pumpEventQueue();
      final popup = target.querySelector('#tip') as web.HTMLElement;
      expect(popup.matches(':popover-open'), true);
      expect(
        popup.querySelector('[data-slot=tooltip-shortcut]')!.textContent,
        isNotEmpty,
      );
      expect(popup.style.getPropertyValue('--arrow-offset'), isNotEmpty);
      expect(
        popup
            .querySelector('[data-slot=tooltip-arrow]')!
            .getAttribute('data-side'),
        'top',
      );
      expect(popup.getBoundingClientRect().bottom, closeTo(146, 1));
    },
  );

  testClient(
    'moving a portal retains the focused shadow editor unless its sibling takes focus',
    (tester) async {
      String? destination;
      late void Function(String?) move;
      web.HTMLInputElement? takeFocus;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            move = (target) => setState(() => destination = target);
            return div([
              div(id: 'one', []),
              div(id: 'two', []),
              SdkPortal(
                container: destination,
                onMount: () => takeFocus?.focus(),
                child: Component.fragment([
                  span([.text('Label')]),
                  div(id: 'host', []),
                ]),
              ),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      final host = web.document.getElementById('host')!;
      final shadow = host.attachShadow(web.ShadowRootInit(mode: 'open'));
      final editor = web.HTMLInputElement(), sibling = web.HTMLInputElement();
      shadow.appendChild(editor);
      shadow.appendChild(sibling);
      editor.focus();
      for (final target in ['#one', '#two', null]) {
        move(target);
        await pumpEventQueue();
        expect(web.document.getElementById('host'), host);
        expect(shadow.activeElement, editor);
      }
      takeFocus = sibling;
      move('#one');
      await pumpEventQueue();
      expect(shadow.activeElement, sibling);
    },
  );

  testClient(
    'a portal moves live controls between containers and removes only its own nodes',
    (tester) async {
      tester.pumpComponent(const _PortalFixture());
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id)! as web.HTMLElement;
      final remote = el('remote');
      expect(el('one').contains(remote), true);
      el('inspect').click();
      await pumpEventQueue();
      expect(remote.getAttribute('aria-checked'), 'true');
      el('move').click();
      await pumpEventQueue();
      expect(el('two').contains(remote), true);
      expect(el('one').textContent, 'Original');
      el('remove').click();
      await pumpEventQueue();
      expect(el('two').children.length, 0);
      expect(web.document.getElementById('remote'), isNull);
      expect(el('sibling').textContent, 'Local');
    },
  );
}
