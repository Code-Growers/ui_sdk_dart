@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/testing.dart' show settle;
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'a native label around a group names it, and leaves a native control to the browser',
    (tester) async {
      tester.pumpComponent(
        div([
          SdkLabel(
            id: 'plan',
            child: span([
              .text('Plan '),
              div(attributes: {'role': 'radiogroup'}, []),
            ]),
          ),
          SdkLabel(
            id: 'terms',
            child: span([.text('Terms '), input(type: InputType.checkbox)]),
          ),
        ]),
      );
      await settle();
      final plan = web.document.getElementById('plan')!,
          terms = web.document.getElementById('terms')!;
      expect(
        plan
            .querySelector('[role=radiogroup]')!
            .getAttribute('aria-labelledby'),
        'plan',
      );
      expect(
        terms.querySelector('input')!.hasAttribute('aria-labelledby'),
        isFalse,
      );
    },
  );

  testClient(
    "a label names its control again once the control's id or role comes back",
    (tester) async {
      tester.pumpComponent(
        div([
          SdkLabel(id: 'plan', controlId: 'plans', child: .text('Plan')),
          div(id: 'plans', attributes: {'role': 'radiogroup'}, []),
        ]),
      );
      await settle();
      final group = web.document.getElementById('plans')!;
      expect(group.getAttribute('aria-labelledby'), 'plan');
      group.id = 'other';
      await settle();
      expect(group.hasAttribute('aria-labelledby'), isFalse);
      group.id = 'plans';
      await settle();
      expect(group.getAttribute('aria-labelledby'), 'plan');
      group.removeAttribute('role');
      await settle();
      expect(group.hasAttribute('aria-labelledby'), isFalse);
      group.setAttribute('role', 'radiogroup');
      await settle();
      expect(group.getAttribute('aria-labelledby'), 'plan');
    },
  );
}
