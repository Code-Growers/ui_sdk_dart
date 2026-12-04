@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored menubar opens its menus from its triggers', (
    tester,
  ) async {
    final file = SdkMenuController(const [MenuEntry('new', 'New')]);
    final edit = SdkMenuController(const [MenuEntry('copy', 'Copy')]);
    tester.pumpComponent(
      SdkPrimitive(
        definition: menubarPrimitive,
        options: SdkMenubarOptions.declarative(
          id: 'bar',
          entries: [
            MenubarEntry('file', 'File', file),
            MenubarEntry('edit', 'Edit', edit),
          ],
        ),
        builder: (_) => const SdkMenubarPart(),
      ),
    );
    await pumpEventQueue();
    final bar = web.document.querySelector('[role=menubar]')!;
    final triggers = bar.querySelectorAll('[role=menuitem]');
    expect(triggers.length, 2);
    final first = triggers.item(0) as web.HTMLElement;
    first.focus();
    first.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(
          key: 'ArrowDown',
          bubbles: true,
          cancelable: true,
        ),
      ),
    );
    await pumpEventQueue();
    expect(file.open, isTrue);
    expect(first.getAttribute('aria-expanded'), 'true');
    web.document.activeElement!.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(
          key: 'ArrowRight',
          bubbles: true,
          cancelable: true,
        ),
      ),
    );
    await pumpEventQueue();
    expect(edit.open, isTrue);
    expect(file.open, isFalse);
  });
}
