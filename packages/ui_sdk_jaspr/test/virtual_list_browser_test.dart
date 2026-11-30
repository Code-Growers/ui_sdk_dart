@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'virtual rows reveal an offscreen find result and retain focused rows',
    (tester) async {
      final v = Virtualizer(
        keys: List.generate(80, (i) => 'k$i'),
        estimate: (_) => 24,
        overscan: 1,
      );
      tester.pumpComponent(
        SdkVirtualList(
          id: 'rows',
          label: 'Rows',
          controller: v,
          extent: 96,
          findable: (i) => 'Row $i',
          itemBuilder: (r) => button(
            id: 'button-${r.index}',
            attributes: {'style': 'display:block;height:24px'},
            [.text('Row ${r.index}')],
          ),
        ),
      );
      await pumpEventQueue();
      expect(
        web.document.querySelectorAll('[data-virtual-key]').length,
        lessThan(10),
      );
      (web.document.getElementById('button-0') as web.HTMLButtonElement)
          .focus();
      final stub =
          web.document.querySelectorAll('#rows [hidden="until-found"]').item(50)
              as web.HTMLElement;
      final match = stub.textContent;
      stub.dispatchEvent(web.Event('beforematch'));
      await pumpEventQueue();
      final row = web.document.querySelector('#rows [data-found]');
      expect(row?.textContent, match);
      expect(web.document.activeElement?.id, 'button-0');
      expect(
        (web.document.getElementById('rows') as web.HTMLElement).scrollTop,
        greaterThan(0),
      );
      v.dispose();
    },
  );
}
