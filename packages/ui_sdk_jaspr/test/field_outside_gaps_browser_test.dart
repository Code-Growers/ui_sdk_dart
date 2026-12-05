@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream field-outside (and the adapters that render with it):
// field parts outside any field render plain, with the same attributes the
// other adapters write.

web.HTMLElement? _el(String id) =>
    web.document.getElementById(id) as web.HTMLElement?;

void main() {
  testClient(
    'a FieldLabel outside a Field is a native label that labels the control it wraps',
    (tester) async {
      Map<String, Object?>? seen;
      tester.pumpComponent(
        SdkPrimitivePart(
          slot: 'label',
          builder: (props) {
            seen = props;
            return SdkDomPart(
              slot: 'label',
              tag: 'label',
              id: 'card',
              children: [
                Component.text('Pro plan'),
                input(id: 'pro', type: InputType.checkbox),
              ],
            );
          },
        ),
      );
      await pumpEventQueue();
      final label = _el('card')! as web.HTMLLabelElement;
      expect(label.getAttribute('data-slot'), 'field-label');
      expect(label.control, _el('pro'));
      expect(seen, containsPair('disabled', false));
      expect(seen, containsPair('invalid', false));
      expect(seen, containsPair('message', ''));
    },
  );

  testClient(
    'a part outside a field shows no field state and writes only its slot',
    (tester) async {
      tester.pumpComponent(
        SdkPrimitivePart(
          slot: 'description',
          builder: (props) => SdkDomPart(
            slot: 'description',
            tag: 'p',
            id: 'desc',
            attributes: {
              if (props['required'] == true) 'data-required': '',
              if (props['disabled'] == true) 'data-disabled': '',
            },
            children: [Component.text('Billed yearly')],
          ),
        ),
      );
      await pumpEventQueue();
      final desc = _el('desc')!;
      expect(desc.getAttribute('data-slot'), 'field-description');
      expect(desc.hasAttribute('data-required'), isFalse);
      expect(desc.hasAttribute('data-disabled'), isFalse);
      expect(desc.hasAttribute('aria-describedby'), isFalse);
    },
  );

  testClient(
    'an error outside a field has no validation behind it, so only a true match shows it',
    (tester) async {
      Component errorPart(String id, Map<String, Object?> properties) =>
          SdkPrimitivePart(
            slot: 'error',
            properties: properties,
            builder: (props) => SdkDomPart(
              slot: 'error',
              tag: 'div',
              id: id,
              children: [Component.text('Taken')],
            ),
          );
      tester.pumpComponent(
        div([
          errorPart('none', const {}),
          errorPart('validity', const {'match': 'valueMissing'}),
          errorPart('shown', const {'match': true}),
          errorPart('attr', const {'match': ''}),
        ]),
      );
      await pumpEventQueue();
      expect(_el('none'), isNull);
      expect(_el('validity'), isNull);
      expect(_el('shown')!.getAttribute('data-slot'), 'field-error');
      expect(_el('attr'), isNotNull);
    },
  );

  testClient('a FieldControl outside a Field renders plain', (tester) async {
    tester.pumpComponent(
      SdkPrimitivePart(
        slot: 'control',
        builder: (_) => SdkDomPart(
          slot: 'control',
          tag: 'input',
          id: 'alone',
          attributes: const {'aria-label': 'Alone'},
        ),
      ),
    );
    await pumpEventQueue();
    final control = _el('alone')!;
    expect(control.getAttribute('data-slot'), 'field-control');
    expect(control.hasAttribute('aria-describedby'), isFalse);
    expect(control.hasAttribute('required'), isFalse);
  });
}
