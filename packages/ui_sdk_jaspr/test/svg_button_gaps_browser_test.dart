@TestOn('browser')
library;

import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Port of upstream svg-button-keys.test.ts on SdkButton(svg: true).
void main() {
  testClient('Enter and Space press a button rendered as an SVG element', (
    tester,
  ) async {
    var pressed = 0;
    tester.pumpComponent(
      Component.element(
        tag: 'svg',
        attributes: {'width': '20', 'height': '20'},
        children: [
          SdkButton(
            tag: 'g',
            svg: true,
            attributes: {'id': 'node', 'aria-label': 'Node'},
            action: () => pressed++,
            builder: (_) => Component.element(
              tag: 'rect',
              attributes: {'width': '10', 'height': '10'},
            ),
          ),
        ],
      ),
    );
    await pumpEventQueue();
    final el = web.document.getElementById('node')!;
    expect(el.namespaceURI, 'http://www.w3.org/2000/svg');
    expect(el.parentElement!.tagName.toLowerCase(), 'svg');
    expect(el.getAttribute('role'), 'button');
    expect(el.getAttribute('tabindex'), '0');
    void key(String type, String key) => el.dispatchEvent(
      web.KeyboardEvent(
        type,
        web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
      ),
    );
    key('keydown', 'Enter');
    key('keydown', ' ');
    key('keyup', ' ');
    await pumpEventQueue();
    expect(pressed, 2);
  });
}
