@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream busy-click.test.ts. The release happened at once, but its
// handler runs 300ms later, on a page busy rendering what the press opened,
// and lands on what now covers the trigger. A synthetic event's timeStamp is
// when it was made, so making the release with the press and dispatching it
// late reproduces that.
const settle = Duration(milliseconds: 20);

web.PointerEvent pointer(String type, web.Element at) {
  final r = at.getBoundingClientRect();
  return web.PointerEvent(
    type,
    web.PointerEventInit(
      pointerId: 1,
      pointerType: 'mouse',
      isPrimary: true,
      button: 0,
      buttons: type == 'pointerup' ? 0 : 1,
      clientX: r.left.round() + 4,
      clientY: r.top.round() + 4,
      bubbles: true,
      cancelable: true,
      composed: true,
    ),
  );
}

Future<void> clickOnBusyPage(
  web.Element trigger,
  web.Element Function() covering,
) async {
  final down = pointer('pointerdown', trigger);
  final up = pointer('pointerup', trigger);
  trigger.dispatchEvent(down);
  await Future<void>.delayed(const Duration(milliseconds: 300));
  covering().dispatchEvent(up);
}

void main() {
  testClient('a click on a busy page keeps the menu it opened', (tester) async {
    final c = SdkMenuController(const [MenuEntry('new', 'New')]);
    tester.pumpComponent(SdkMenu(id: 'file', label: 'File', controller: c));
    await Future<void>.delayed(settle);
    await clickOnBusyPage(
      web.document.getElementById('file-trigger')!,
      () => web.document.body!,
    );
    await Future<void>.delayed(settle);
    expect(c.open, true);
  });

  testClient(
    "a click on a busy page doesn't choose the option that opened under it",
    (tester) async {
      final c = SelectController(const [SelectOption('a', 'A')]);
      tester.pumpComponent(
        SdkSelect(
          id: 's',
          label: 'Letter',
          placeholder: 'Choose',
          controller: c,
        ),
      );
      await Future<void>.delayed(settle);
      await clickOnBusyPage(
        web.document.getElementById('s-trigger')!,
        () => web.document.querySelector('[data-select-option="a"]')!,
      );
      await Future<void>.delayed(settle);
      expect(c.isOpen, true);
      expect(c.selected, isNull);
    },
  );
}
