@TestOn('vm')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testServer(
    'server requests generate stable distinct values for unnamed items',
    (tester) async {
      final controller = AccordionController([]);
      tester.pumpComponent(
        SdkPrimitive(
          definition: accordionPrimitive,
          options: AccordionOptions(controller: controller),
          builder: (instance) => div([
            for (final disabled in [false, true])
              SdkPrimitivePart(
                slot: 'item',
                properties: {'disabled': disabled},
                builder: (_) => SdkPrimitivePart(
                  slot: 'trigger',
                  builder: (props) {
                    expect(elements(instance.context, 'item'), isEmpty);
                    final key = props['value'] as String;
                    final trigger = instance.parts.trigger.resolve(
                      AccordionTriggerProps(key),
                    );
                    return button(
                      attributes: {
                        'data-value': key,
                        'aria-disabled': '${trigger.disabled}',
                      },
                      [.text('Details')],
                    );
                  },
                ),
              ),
          ]),
        ),
      );
      Future<List<String?>> values() async {
        final result = await tester.request('/');
        expect(result.statusCode, 200);
        expect(controller.items, isEmpty);
        expect(controller.hasListeners, isFalse);
        final buttons = result.document!.querySelectorAll('button');
        expect(buttons.map((b) => b.attributes['aria-disabled']), [
          'false',
          'true',
        ]);
        return buttons.map((b) => b.attributes['data-value']).toList();
      }

      final first = await values();
      expect(first.toSet(), hasLength(2));
      expect(first, everyElement(isNotEmpty));
      expect(await values(), first);
    },
  );
}
