@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

void main() {
  for (final isMenu in [false, true]) {
    for (final (sheet, returnFocus) in [
      (false, true),
      (true, true),
      (false, false),
      (true, false),
    ]) {
      testClient(
        'removing an open popup honors final focus (menu=$isMenu, sheet=$sheet, return=$returnFocus)',
        (tester) async {
          final menu = SdkMenuController(const [MenuEntry('one', 'One')]);
          final date = DatePickerController();
          final presentation = sheet
              ? PopupPresentation.sheet
              : PopupPresentation.popover;
          var visible = true;
          late void Function() remove;
          tester.pumpComponent(
            StatefulBuilder(
              builder: (_, setState) {
                remove = () => setState(() => visible = false);
                return div([
                  button(id: 'destination', [.text('Destination')]),
                  if (visible && isMenu)
                    SdkMenu(
                      id: 'p',
                      label: 'Options',
                      controller: menu,
                      presentation: presentation,
                      returnFocus: returnFocus,
                      finalFocusSelector: '#destination',
                    )
                  else if (visible)
                    SdkDatePicker(
                      id: 'p',
                      label: 'Day',
                      controller: date,
                      presentation: presentation,
                      returnFocus: returnFocus,
                      finalFocusSelector: '#destination',
                    ),
                ]);
              },
            ),
          );
          await pumpEventQueue();
          if (isMenu) {
            menu.setOpen(true);
          } else {
            date.setOpen(true);
          }
          await pumpEventQueue();
          expect(web.document.activeElement, isNot(web.document.body));
          remove();
          await pumpEventQueue();
          expect(web.document.activeElement?.id == 'destination', returnFocus);
        },
      );
      testClient(
        'menu and date picker honor the final focus policy (menu=$isMenu, sheet=$sheet, return=$returnFocus)',
        (tester) async {
          final menu = SdkMenuController(const [MenuEntry('one', 'One')]);
          final date = DatePickerController(today: DateTime.utc(2026, 1, 1));
          final destination = web.HTMLButtonElement();
          web.HTMLElement? chosen;
          final target = PopupFocusTarget.resolve(() => chosen);
          final presentation = sheet
              ? PopupPresentation.sheet
              : PopupPresentation.popover;
          tester.pumpComponent(
            div([
              div(id: 'outside', []),
              if (isMenu)
                SdkMenu(
                  id: 'p',
                  label: 'Options',
                  controller: menu,
                  presentation: presentation,
                  returnFocus: returnFocus,
                  finalFocusTarget: target,
                )
              else
                SdkDatePicker(
                  id: 'p',
                  label: 'Date',
                  controller: date,
                  presentation: presentation,
                  returnFocus: returnFocus,
                  finalFocusTarget: target,
                ),
            ]),
          );
          await pumpEventQueue();
          final outside =
              web.document
                  .getElementById('outside')!
                  .attachShadow(web.ShadowRootInit(mode: 'open'))
                ..appendChild(destination);
          final trigger =
              web.document.getElementById('p-trigger') as web.HTMLElement;
          trigger.focus();
          trigger.click();
          await pumpEventQueue();
          chosen = destination;
          if (isMenu) {
            expect(menu.open, isTrue);
            menu.setOpen(false, reason: MenuReason.escape);
          } else {
            expect(date.isOpen, isTrue);
            date.setOpen(false, reason: DatePopupReason.escapeKey);
          }
          await pumpEventQueue();
          expect(outside.activeElement, returnFocus ? destination : isNull);
        },
      );
    }
  }
  for (final moveFocus in [false, true]) {
    testClient(
      'a close action removes the newly focused row (focus moved=$moveFocus)',
      (tester) async {
        final dialog = DialogController<void, void>();
        late void Function() remove;
        var visible = true;
        tester.pumpComponent(
          StatefulBuilder(
            builder: (_, setState) {
              remove = () => setState(() => visible = false);
              return div([
                if (visible)
                  div(key: ValueKey('row'), [
                    SdkDialogTrigger<void, void>(
                      id: 'owner',
                      dialogId: 'p',
                      controller: dialog,
                      label: 'Delete',
                    ),
                  ]),
                button(id: 'next', [.text('Next row')]),
                input(id: 'external'),
                SdkDialog<void, void>(
                  id: 'p',
                  title: 'Delete row?',
                  controller: dialog,
                  content: (_) => input(id: 'confirm'),
                ),
              ]);
            },
          ),
        );
        await pumpEventQueue();
        final trigger = web.document.getElementById('owner') as web.HTMLElement;
        trigger.focus();
        trigger.click();
        await pumpEventQueue();
        var returned = false;
        final panel = web.document.getElementById('p') as web.HTMLDialogElement;
        final observer = web.MutationObserver(
          (() {
            if (panel.open || !visible) return;
            returned = web.document.activeElement == trigger;
            remove();
            if (moveFocus) {
              (web.document.getElementById('external') as web.HTMLElement)
                  .focus();
            }
          }).toJS,
        );
        observer.observe(panel, web.MutationObserverInit(attributes: true));
        addTearDown(() => observer.disconnect());
        dialog.close();
        await pumpEventQueue();
        expect(returned, isTrue);
        expect(trigger.isConnected, isFalse);
        expect(web.document.activeElement?.id, moveFocus ? 'external' : 'next');
      },
    );
  }
  for (final popover in [false, true]) {
    for (final after in [true, false]) {
      testClient(
        'removing the detached trigger row restores its neighbour (popover=$popover, following=$after)',
        (tester) async {
          final dialog = DialogController<void, void>();
          final preview = PopoverController<void, void>();
          late void Function() remove;
          var visible = true;
          tester.pumpComponent(
            StatefulBuilder(
              builder: (_, setState) {
                remove = () => setState(() => visible = false);
                return div([
                  div([
                    button(id: 'previous', [.text('Previous')]),
                    if (visible)
                      div(key: ValueKey('row'), [
                        if (popover)
                          SdkPopoverTrigger<void, void>(
                            id: 'owner',
                            popoverId: 'p',
                            controller: preview,
                            child: .text('Inspect'),
                          )
                        else
                          SdkDialogTrigger<void, void>(
                            id: 'owner',
                            dialogId: 'p',
                            controller: dialog,
                            label: 'Inspect',
                          ),
                      ]),
                    if (after) button(id: 'next', [.text('Next')]),
                  ]),
                  if (popover)
                    SdkPopover<void, void>(
                      id: 'p',
                      label: 'Preview',
                      trigger: 'Primary',
                      controller: preview,
                      initialFocusSelector: '#editor',
                      content: (_) => input(id: 'editor'),
                    )
                  else
                    SdkDialog<void, void>(
                      id: 'p',
                      title: 'Preview',
                      trigger: 'Primary',
                      controller: dialog,
                      content: (_) => input(id: 'editor'),
                    ),
                ]);
              },
            ),
          );
          await pumpEventQueue();
          final trigger =
              web.document.getElementById('owner') as web.HTMLElement;
          trigger.focus();
          trigger.click();
          await pumpEventQueue();
          remove();
          await pumpEventQueue();
          if (popover) {
            preview.close();
          } else {
            dialog.close();
          }
          await pumpEventQueue();
          expect(web.document.activeElement?.id, after ? 'next' : 'previous');
        },
      );
    }
  }
  for (final kind in [
    'dialog',
    'popover',
    'menu',
    'select',
    'virtual select',
    'date picker',
  ]) {
    testClient(
      'closing a $kind with a disabled trigger focuses the next control',
      (tester) async {
        final dialog = DialogController<void, void>();
        final popover = PopoverController<void, void>();
        final menu = SdkMenuController(const [MenuEntry('one', 'One')]);
        final date = DatePickerController(today: DateTime.utc(2026, 1, 1));
        final select = SelectController(const [SelectOption('one', 'One')]);
        tester.pumpComponent(
          div([
            button(id: 'before', [.text('Before')]),
            div(id: 'portal', []),
            fieldset(id: 'group', [
              switch (kind) {
                'dialog' => SdkDialog<void, void>(
                  id: 'p',
                  container: '#portal',
                  title: 'Preview',
                  trigger: 'Open',
                  controller: dialog,
                  content: (_) => input(id: 'editor'),
                ),
                'popover' => SdkPopover<void, void>(
                  id: 'p',
                  container: '#portal',
                  label: 'Preview',
                  trigger: 'Open',
                  controller: popover,
                  initialFocusSelector: '#editor',
                  content: (_) => input(id: 'editor'),
                ),
                'menu' => SdkMenu(
                  id: 'p',
                  container: '#portal',
                  label: 'Preview',
                  controller: menu,
                ),
                'date picker' => SdkDatePicker(
                  id: 'p',
                  container: '#portal',
                  label: 'Date',
                  controller: date,
                ),
                _ => SdkSelect(
                  id: 'p',
                  container: '#portal',
                  label: 'Preview',
                  placeholder: 'Open',
                  virtualFocus: kind == 'virtual select',
                  controller: select,
                ),
              },
            ]),
            button(disabled: true, [.text('Unavailable')]),
            button(id: 'after', [.text('After')]),
          ]),
        );
        await pumpEventQueue();
        final trigger =
            web.document.getElementById('p-trigger') as web.HTMLButtonElement;
        trigger.focus();
        trigger.click();
        await pumpEventQueue();
        if (kind.endsWith('select')) expect(select.isOpen, isTrue);
        (web.document.getElementById(
          'group',
        ) as web.HTMLFieldSetElement).disabled = true;
        switch (kind) {
          case 'dialog':
            expect(dialog.isOpen, isTrue);
            dialog.close();
          case 'popover':
            expect(popover.isOpen, isTrue);
            popover.close();
          case 'menu':
            expect(menu.open, isTrue);
            menu.setOpen(false, reason: MenuReason.escape);
          case 'date picker':
            expect(date.isOpen, isTrue);
            date.setOpen(false, reason: DatePopupReason.escapeKey);
          case 'select':
          case 'virtual select':
            select.dismiss(reason: PopupReason.escapeKey);
        }
        await pumpEventQueue();
        expect(web.document.activeElement?.id, 'after');
      },
    );
  }
}
