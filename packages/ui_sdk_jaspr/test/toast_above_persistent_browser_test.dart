@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/dialog_layer.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

/// Ports of upstream toast-above-persistent.test.ts: the placed toast region
/// stays above another persistent layer, like a floating window an app keeps
/// usable while modals open, whether that window was shown before or after it
/// was bound.
Future<void> settle() async {
  for (var i = 0; i < 4; i++) {
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }
}

void main() {
  Future<(web.HTMLElement, web.HTMLElement)> mount(ClientTester tester) async {
    final queue = Toaster();
    tester.pumpComponent(
      SdkToastRegion(id: 'toasts', toaster: queue, placed: true),
    );
    queue.show('Saved', persistent: true);
    await settle();
    final region = web.document.getElementById('toasts') as web.HTMLElement;
    expect(region.matches(':popover-open'), isTrue);
    // A floating window over the whole page, in the top layer.
    final win = web.document.createElement('div') as web.HTMLElement
      ..setAttribute('popover', 'manual')
      ..setAttribute(
        'style',
        'position:fixed;inset:0;width:100vw;height:100vh;margin:0;'
            'max-width:none;max-height:none;border:0;background:white',
      );
    web.document.body!.append(win);
    addTearDown(() => win.remove());
    return (region, win);
  }

  bool regionOnTop(web.HTMLElement region) {
    final toast =
        region.querySelector('[data-slot=toast-root]')! as web.HTMLElement;
    final box = toast.getBoundingClientRect();
    final hit = web.document.elementFromPoint(
      box.left + box.width / 2,
      box.top + box.height / 2,
    );
    return hit != null && region.contains(hit);
  }

  testClient(
    'the toast region stays above a persistent window shown after it',
    (tester) async {
      final (region, win) = await mount(tester);
      win.showPopover();
      addTearDown(DialogLayer.keepPersistent(win));
      await settle();
      expect(regionOnTop(region), isTrue);
    },
  );

  testClient(
    'the toast region stays above a persistent window bound, then shown',
    (tester) async {
      final (region, win) = await mount(tester);
      addTearDown(DialogLayer.keepPersistent(win));
      win.showPopover();
      await settle();
      expect(regionOnTop(region), isTrue);
    },
  );
}
