@TestOn('vm')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testServer(
    'typed checkboxes and switches render their state without retaining listeners',
    (tester) async {
      final terms = CheckboxController(initial: CheckState.mixed);
      tester.pumpComponent(
        div([
          SdkPrimitive(
            definition: checkboxPrimitive,
            options: SdkCheckboxOptions(controller: terms, name: 'terms'),
            builder: (instance) {
              final root = instance.parts.root.resolve(null);
              final input = instance.parts.input.resolve(null);
              return Component.fragment([
                SdkDomPart(
                  slot: 'root',
                  tag: 'button',
                  id: 'terms',
                  attributes: {
                    'aria-checked': root.mixed ? 'mixed' : '${root.on}',
                  },
                ),
                SdkDomPart(
                  slot: 'input',
                  tag: 'input',
                  id: 'terms-input',
                  attributes: {
                    'type': 'checkbox',
                    'name': input.name!,
                    if (input.on) 'checked': '',
                  },
                ),
              ]);
            },
          ),
          SdkPrimitive(
            definition: switchPrimitive,
            options: const SdkSwitchOptions.declarative(defaultChecked: true),
            builder: (instance) => SdkDomPart(
              slot: 'root',
              tag: 'button',
              id: 'alerts',
              attributes: {
                'aria-checked': '${instance.parts.root.resolve(null).on}',
              },
            ),
          ),
        ]),
      );
      for (var i = 0; i < 2; i++) {
        final document = (await tester.request('/')).document!;
        expect(
          document.getElementById('terms')!.attributes['aria-checked'],
          'mixed',
        );
        expect(
          document.getElementById('terms-input')!.attributes['checked'],
          isNull,
        );
        expect(
          document.getElementById('alerts')!.attributes['aria-checked'],
          'true',
        );
        await pumpEventQueue();
        expect(terms.hasListeners, isFalse);
      }
    },
  );
}
