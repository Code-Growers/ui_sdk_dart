@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored toast region lists toasts, pauses and focuses by '
      'shortcut', (tester) async {
    final toaster = Toaster();
    tester.pumpComponent(
      div([
        button(id: 'outside', [Component.text('Outside')]),
        SdkPrimitive(
          definition: toastRegionPrimitive,
          options: SdkToastRegionOptions(toaster: toaster),
          builder: (instance) {
            final parts = instance.parts;
            final region = parts.region.resolve(null);
            return SdkDomPart(
              slot: 'region',
              tag: 'section',
              id: 'region',
              attributes: {
                if (!region.empty) 'aria-label': region.label,
                if (region.expanded) 'data-expanded': '',
              },
              children: [
                for (final item in parts.list.resolve(null).items)
                  SdkDomPart(
                    slot: 'root',
                    tag: 'div',
                    id: item.toast.id,
                    children: [
                      Component.text(
                        parts.title.resolve(item.toast.id).text ?? '',
                      ),
                      SdkDomPart(
                        slot: 'close',
                        tag: 'button',
                        id: '${item.toast.id}-close',
                        attributes: const {'type': 'button'},
                        events: {
                          'click': (_) =>
                              parts.close.resolve(item.toast.id).press(),
                        },
                      ),
                    ],
                  ),
              ],
            );
          },
        ),
      ]),
    );
    toaster.show('Saved', id: 'saved', persistent: true);
    await pumpEventQueue();
    web.HTMLElement el(String id) =>
        web.document.getElementById(id) as web.HTMLElement;
    expect(el('saved').textContent, 'Saved');

    el('region').dispatchEvent(web.PointerEvent('pointerenter'));
    await pumpEventQueue();
    expect(el('region').hasAttribute('data-expanded'), isTrue);
    el('region').dispatchEvent(web.PointerEvent('pointerleave'));

    el('outside').focus();
    final f6 = web.KeyboardEvent(
      'keydown',
      web.KeyboardEventInit(key: 'F6', cancelable: true, bubbles: true),
    );
    web.document.dispatchEvent(f6);
    await pumpEventQueue();
    expect(f6.defaultPrevented, isTrue);
    expect(web.document.activeElement, el('saved-close'));
    web.document.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'F6', cancelable: true, bubbles: true),
      ),
    );
    expect(web.document.activeElement, el('outside'));

    el('saved-close').click();
    await pumpEventQueue();
    expect(toaster.entries, isEmpty);
  });
}
