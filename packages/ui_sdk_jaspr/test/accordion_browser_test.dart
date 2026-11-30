@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'accordion respects per-trigger disabling, inherited state, mounted panels and imperative focus',
    (tester) async {
      final c = AccordionController(['a', 'b']);
      tester.pumpComponent(
        fieldset(id: 'set', [
          SdkAccordion(
            id: 'sections',
            controller: c,
            triggerBuilder: (key, _) => span([.text(key)]),
            panelBuilder: (key) => span([.text('body $key')]),
            triggerDisabled: (v) => v == 'a',
            findItemInPage: (v) => v == 'a',
          ),
        ]),
      );
      await pumpEventQueue();
      final a =
          web.document.getElementById('sections-a-trigger')
              as web.HTMLButtonElement;
      final b =
          web.document.getElementById('sections-b-trigger')
              as web.HTMLButtonElement;
      c.focus('a');
      expect(web.document.activeElement, a);
      a.click();
      expect(c.value, isEmpty);
      web.document
          .getElementById('sections-a-panel')!
          .dispatchEvent(web.Event('beforematch'));
      await pumpEventQueue();
      expect(c.value, ['a']);
      expect(web.document.getElementById('sections-b-panel'), isNull);
      (web.document.getElementById('set') as web.HTMLFieldSetElement).disabled =
          true;
      await pumpEventQueue();
      expect(b.getAttribute('aria-disabled'), 'true');
      b.click();
      expect(c.value, ['a']);
    },
  );
}
