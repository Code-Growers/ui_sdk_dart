@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('a dialog opened as a menu closes remembers the menu trigger', (
    tester,
  ) async {
    final menu = SdkMenuController(const [MenuEntry('one', 'One')]);
    final dialog = DialogController<void, void>();
    tester.pumpComponent(
      div([
        SdkMenu(id: 'commands', label: 'Actions', controller: menu),
        SdkDialog<void, void>(
          id: 'next',
          title: 'Preview',
          controller: dialog,
          content: (_) => input(id: 'editor'),
        ),
      ]),
    );
    await pumpEventQueue();
    final trigger =
        web.document.getElementById('commands-trigger') as web.HTMLElement;
    trigger.focus();
    trigger.click();
    await pumpEventQueue();
    expect(web.document.activeElement?.id, 'commands-entry-one');
    menu.setOpen(false, reason: MenuReason.item);
    dialog.open();
    await pumpEventQueue();
    expect(web.document.activeElement?.id, 'editor');
    dialog.close();
    await pumpEventQueue();
    expect(web.document.activeElement, trigger);
  });

  testClient(
    'reopening a previous layer finishes the focus search when its original target is hidden',
    (tester) async {
      final a = DialogController<void, void>(),
          b = DialogController<void, void>();
      tester.pumpComponent(
        div([
          input(id: 'origin'),
          SdkDialog<void, void>(
            id: 'a',
            title: 'First',
            trigger: 'First',
            controller: a,
            content: (_) => input(id: 'a-input'),
          ),
          SdkDialog<void, void>(
            id: 'b',
            title: 'Second',
            trigger: 'Second',
            controller: b,
            content: (_) => input(id: 'b-input'),
          ),
        ]),
      );
      await pumpEventQueue();
      final origin = web.document.getElementById('origin') as web.HTMLElement;
      origin.focus();
      a.open();
      await pumpEventQueue();
      b.open();
      await pumpEventQueue();
      a.close();
      await pumpEventQueue();
      a.open();
      await pumpEventQueue();
      origin.setAttribute('hidden', '');
      a.close();
      await pumpEventQueue();
      b.close();
      await pumpEventQueue();
      expect(web.document.activeElement?.id, anyOf('a-trigger', 'b-trigger'));
    },
  );
  for (final firstKind in [
    'dialog',
    'popover',
    'menu',
    'select',
    'date picker',
  ]) {
    for (final initial in [false, true]) {
      testClient(
        'two succeeding dialogs inherit the focus target of a $firstKind (initial=$initial)',
        (tester) async {
          final first = DialogController<void, void>(initialOpen: initial),
              middle = DialogController<void, void>(),
              last = DialogController<void, void>();
          final preview = PopoverController<void, void>(initialOpen: initial);
          final menu = SdkMenuController(const [
            MenuEntry('one', 'One'),
          ], initialOpen: initial);
          final select = SelectController(const [
            SelectOption('one', 'One'),
          ], initialOpen: initial);
          final date = DatePickerController(
            today: DateTime.utc(2026, 1, 1),
            initialOpen: initial,
          );
          var mounted = !initial;
          late void Function() mount;
          tester.pumpComponent(
            StatefulBuilder(
              builder: (_, setState) {
                mount = () => setState(() => mounted = true);
                return div([
                  input(id: 'origin'),
                  if (mounted)
                    switch (firstKind) {
                      'popover' => SdkPopover<void, void>(
                        id: 'first',
                        label: 'Preview',
                        trigger: 'Preview',
                        controller: preview,
                        initialFocusSelector: '#inside',
                        content: (_) => input(id: 'inside'),
                      ),
                      'menu' => SdkMenu(
                        id: 'first',
                        label: 'Menu',
                        controller: menu,
                      ),
                      'select' => SdkSelect(
                        id: 'first',
                        label: 'Fruit',
                        placeholder: 'Choose',
                        controller: select,
                        virtualFocus: false,
                      ),
                      'date picker' => SdkDatePicker(
                        id: 'first',
                        label: 'Date',
                        controller: date,
                      ),
                      _ => SdkDialog<void, void>(
                        id: 'first',
                        title: 'Preview',
                        trigger: 'Preview',
                        controller: first,
                        content: (_) => input(id: 'inside'),
                      ),
                    },
                  SdkDialog<void, void>(
                    id: 'middle',
                    title: 'Second',
                    controller: middle,
                    content: (_) => input(id: 'second'),
                  ),
                  SdkDialog<void, void>(
                    id: 'last',
                    title: 'Third',
                    controller: last,
                    content: (_) => input(id: 'third'),
                  ),
                ]);
              },
            ),
          );
          await pumpEventQueue();
          final origin =
              web.document.getElementById('origin') as web.HTMLElement;
          origin.focus();
          if (initial) {
            mount();
          } else {
            switch (firstKind) {
              case 'popover':
                preview.open();
              case 'menu':
                menu.setOpen(true);
              case 'select':
                select.open();
              case 'date picker':
                date.setOpen(true);
              default:
                first.open();
            }
          }
          await pumpEventQueue();
          if (initial && web.document.activeElement == origin) {
            // A popup that initially preserves focus can still open the next dialog.
            (web.document.querySelector(
              '#inside, #first-entry-one',
            ) as web.HTMLElement?)?.focus();
          }
          expect(web.document.activeElement, isNot(origin));
          middle.open();
          await pumpEventQueue();
          expect(web.document.activeElement?.id, 'second');
          last.open();
          await pumpEventQueue();
          expect(web.document.activeElement?.id, 'third');
          switch (firstKind) {
            case 'popover':
              preview.close();
            case 'menu':
              menu.setOpen(false);
            case 'select':
              select.dismiss();
            case 'date picker':
              date.setOpen(false);
            default:
              first.close();
          }
          await pumpEventQueue();
          middle.close();
          await pumpEventQueue();
          expect(web.document.activeElement?.id, 'third');
          last.close();
          await pumpEventQueue();
          expect(web.document.activeElement, origin);
        },
      );
    }
  }
}
