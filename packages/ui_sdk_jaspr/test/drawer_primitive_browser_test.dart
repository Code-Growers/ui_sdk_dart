@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'an authored drawer opens to its snap point, resizes and returns focus',
    (tester) async {
      tester.pumpComponent(
        SdkPrimitive(
          definition: drawerPrimitive,
          options: const SdkDrawerOptions.declarative(
            id: 'sheet',
            snapPoints: [DrawerSnap.pixels(120), DrawerSnap.pixels(240)],
            driver: DrawerDriver.pointer,
          ),
          builder: (instance) {
            final parts = instance.parts;
            const props = DialogTriggerProps(id: 'open');
            final handle = parts.handle.resolve(null);
            return div([
              SdkDomPart(
                slot: 'trigger',
                tag: 'button',
                id: 'open',
                attributes: const {'type': 'button'},
                events: {'click': (_) => parts.trigger.resolve(props).press()},
                children: [Component.text('Open')],
              ),
              SdkDrawerPart(
                handle: false,
                children: [
                  SdkPrimitivePart(
                    slot: 'title',
                    builder: (_) => h2(id: parts.title.resolve(null).id, [
                      Component.text('Filters'),
                    ]),
                  ),
                  SdkDomPart(
                    slot: 'handle',
                    tag: 'button',
                    id: 'grow',
                    attributes: {
                      'type': 'button',
                      'aria-controls': handle.controls,
                    },
                    events: {'click': (_) => handle.press()},
                    children: [Component.text('Resize')],
                  ),
                  SdkDomPart(
                    slot: 'close',
                    tag: 'button',
                    id: 'close',
                    attributes: const {'type': 'button'},
                    events: {
                      'click': (_) =>
                          parts.close.resolve(const DialogCloseProps()).press(),
                    },
                    children: [Component.text('Done')],
                  ),
                ],
              ),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      el('open').focus();
      el('open').click();
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final panel = el('sheet');
      expect(panel.matches('[open]'), isTrue);
      expect(panel.getAttribute('data-slot'), 'drawer-content');
      expect(panel.getAttribute('aria-labelledby'), 'sheet-title');
      expect(
        panel.querySelector('[data-slot="drawer-handle"]'),
        isNull,
        reason: 'The authored handle replaces the built-in one.',
      );
      expect(panel.style.height, '120px');

      el('grow').click();
      await pumpEventQueue();
      expect(panel.style.height, '240px');

      el('close').click();
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(panel.matches('[open]'), isFalse);
      expect(web.document.activeElement, el('open'));
    },
  );
}
