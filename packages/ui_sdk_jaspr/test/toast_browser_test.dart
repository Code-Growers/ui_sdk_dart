@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'a placed toast can receive focus over a modal and Escape does not dismiss the dialog',
    (tester) async {
      final dialog = DialogController<void, void>(), queue = Toaster();
      tester.pumpComponent(
        div([
          SdkDialog(
            id: 'blocking',
            title: 'Details',
            controller: dialog,
            content: (_) => .text('Panel'),
          ),
          SdkToastRegion(id: 'persistent-toasts', toaster: queue, placed: true),
        ]),
      );
      dialog.open();
      await pumpEventQueue();
      final panel = web.document.getElementById('blocking') as web.HTMLElement;
      expect(panel.matches(':modal'), true);
      final id = queue.show('Saved', persistent: true);
      await pumpEventQueue();
      final root = web.document.getElementById('persistent-toasts')!;
      expect(root.matches(':popover-open'), true);
      expect(panel.matches(':popover-open'), true);
      final toast =
          web.document.getElementById('persistent-toasts-$id')
              as web.HTMLElement;
      toast.focus();
      expect(web.document.activeElement, toast);
      toast.dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(bubbles: true, button: 1),
        ),
      );
      expect(dialog.isOpen, true);
      toast.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
        ),
      );
      await pumpEventQueue();
      expect(dialog.isOpen, true);
      expect(panel.matches(':modal'), true);
      dialog.close();
    },
  );

  testClient('stack measurement and inert exit follow CSS animation completion', (
    tester,
  ) async {
    final q = Toaster(), first = q.show('Older', persistent: true);
    q.show('Newer', persistent: true);
    tester.pumpComponent(
      div([
        Component.element(
          tag: 'style',
          children: [
            Component.text(
              '@keyframes toast-out {from{opacity:1}to{opacity:0}} [data-toast]{height:30px} [data-leaving]{animation:toast-out 1s}',
            ),
          ],
        ),
        SdkToastRegion(id: 'alerts', toaster: q),
      ]),
    );
    await pumpEventQueue();
    final root = web.document.getElementById('alerts') as web.HTMLElement;
    final older =
        web.document.getElementById('alerts-$first') as web.HTMLElement;
    expect(root.style.getPropertyValue('--toast-count'), '2');
    expect(older.style.getPropertyValue('--toast-offset'), '30px');
    q.dismiss(first);
    await pumpEventQueue();
    expect(older.isConnected, true);
    expect(older.hasAttribute('inert'), true);
    expect(root.style.getPropertyValue('--toast-count'), '1');
    older.getAnimations().toDart.single.finish();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(older.isConnected, false);
  });
}
