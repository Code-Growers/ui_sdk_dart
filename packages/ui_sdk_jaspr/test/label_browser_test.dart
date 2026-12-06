@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'label names a range group while each native thumb keeps its own name',
    (tester) async {
      tester.pumpComponent(
        div([
          SdkLabel(
            id: 'price-label',
            controlId: 'range',
            child: .text('Price'),
          ),
          SdkSlider(
            id: 'range',
            controller: SliderController(initial: [20, 80]),
            thumbLabel: (i) => i == 0 ? 'Minimum' : 'Maximum',
          ),
        ]),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('range')!,
          first = root.querySelector('input[type=range]')!;
      expect(root.getAttribute('aria-labelledby'), 'price-label');
      expect(first.getAttribute('aria-label'), 'Minimum');
      (web.document.getElementById('price-label') as web.HTMLElement).click();
      expect(web.document.activeElement, first);
    },
  );

  testClient(
    'external labels follow a replaced control, respect explicit names and activate once',
    (tester) async {
      int presses = 0;
      tester.pumpComponent(
        div([
          SdkLabel(id: 'first', controlId: 'target', child: .text('Enable')),
          SdkLabel(
            id: 'second',
            controlId: 'target',
            child: .text('notifications'),
          ),
          div(
            id: 'target',
            attributes: {'role': 'switch', 'tabindex': '0'},
            events: {'click': (_) => presses++},
            [],
          ),
        ]),
      );
      await pumpEventQueue();
      final target = web.document.getElementById('target') as web.HTMLElement;
      expect(target.getAttribute('aria-labelledby'), 'first second');
      (web.document.getElementById('first') as web.HTMLElement).click();
      expect(presses, 1);
      expect(web.document.activeElement, target);
      target.setAttribute('aria-label', 'Override');
      await pumpEventQueue();
      expect(target.hasAttribute('aria-labelledby'), false);
      target.removeAttribute('aria-label');
      await pumpEventQueue();
      expect(target.getAttribute('aria-labelledby'), 'first second');
      target.setAttribute('aria-labelledby', 'author');
      await pumpEventQueue();
      expect(target.getAttribute('aria-labelledby'), 'author');
      final replacement = web.document.createElement('div')
        ..id = 'target'
        ..setAttribute('role', 'switch');
      target.replaceWith(replacement);
      await pumpEventQueue();
      expect(replacement.getAttribute('aria-labelledby'), 'first second');
    },
  );
}
