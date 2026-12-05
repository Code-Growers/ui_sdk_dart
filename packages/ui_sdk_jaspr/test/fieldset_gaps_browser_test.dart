@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/testing.dart' show settle;
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'a button moved out of a disabled fieldset is enabled without binding again',
    (tester) async {
      var actions = 0;
      tester.pumpComponent(
        fieldset(id: 'set', disabled: true, [
          div(id: 'wrapper', [
            SdkButton(
              tag: 'span',
              attributes: const {'id': 'save'},
              builder: (_) => .text('Save'),
              action: () => actions++,
            ),
          ]),
        ]),
      );
      await settle();
      web.HTMLElement save() =>
          web.document.getElementById('save') as web.HTMLElement;
      bool disabled() => save().hasAttribute('data-disabled');
      expect(disabled(), isTrue);
      save().click();
      expect(actions, 0);
      web.document.body!.append(web.document.getElementById('wrapper')!);
      await settle();
      expect(disabled(), isFalse);
      save().click();
      await settle();
      expect(actions, 1);
    },
  );
}
