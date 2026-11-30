@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'a native modal pauses page shortcuts while its mounted bindings stay active',
    (tester) async {
      final page = SdkShortcutRegistry(), modal = SdkShortcutRegistry();
      var calls = 0, dialogs = 0;
      page.register(ShortcutBinding('j', () => calls++));
      modal.register(ShortcutBinding('j', () => dialogs++));
      tester.pumpComponent(
        SdkShortcutHost(
          registry: page,
          child: div([
            Component.element(
              tag: 'dialog',
              id: 'layer',
              children: [
                SdkShortcutHost(
                  registry: modal,
                  child: button(id: 'inner', [.text('Inner')]),
                ),
              ],
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      final dialog =
          web.document.getElementById('layer') as web.HTMLDialogElement;
      dialog.showModal();
      web.document.activeElement!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'j', bubbles: true, cancelable: true),
        ),
      );
      expect(calls, 0);
      expect(dialogs, 1);
      dialog.close();
      web.document.body!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'j', bubbles: true, cancelable: true),
        ),
      );
      expect(calls, 1);
      expect(dialogs, 1);
    },
  );

  testClient(
    'registered command runs from the page but plain keys preserve typing',
    (tester) async {
      var hits = 0;
      final registry = SdkShortcutRegistry();
      final commands = CommandController(
        const [CommandItem('log', 'View log', shortcut: 'j')],
        onAction: (_) {
          hits++;
        },
      );
      final stop = commands.registerShortcuts(registry);
      tester.pumpComponent(
        SdkShortcutHost(
          registry: registry,
          child: input(id: 'editor'),
        ),
      );
      await pumpEventQueue();
      web.KeyboardEvent press() => web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'j', bubbles: true, cancelable: true),
      );
      web.document.getElementById('editor')!.dispatchEvent(press());
      expect(hits, 0);
      final event = press();
      web.document.body!.dispatchEvent(event);
      expect(event.defaultPrevented, true);
      expect(hits, 1);
      stop();
      web.document.body!.dispatchEvent(press());
      expect(hits, 1);
    },
  );
}
