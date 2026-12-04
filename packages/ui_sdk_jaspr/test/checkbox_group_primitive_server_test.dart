@TestOn('vm')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testServer(
    'a typed checkbox group renders its parent state without retaining listeners',
    (tester) async {
      final controller = CheckboxGroupController(
        const [CheckboxChoice('a', 'A'), CheckboxChoice('b', 'B')],
        initial: const ['b'],
      );
      Component box(
        CheckboxGroupApi group,
        String value, {
        bool parent = false,
      }) => SdkPrimitive(
        definition: checkboxPrimitive,
        options: SdkCheckboxOptions.declarative(
          group: group,
          value: value,
          parent: parent,
        ),
        builder: (instance) {
          final view = instance.parts.root.resolve(null);
          return button(
            id: value,
            attributes: {
              'role': 'checkbox',
              'aria-checked': view.mixed ? 'mixed' : '${view.on}',
            },
            [.text(value)],
          );
        },
      );
      tester.pumpComponent(
        SdkPrimitive(
          definition: checkboxGroupPrimitive,
          options: SdkCheckboxGroupOptions(controller: controller),
          builder: (instance) => div([
            box(instance.api, 'all', parent: true),
            box(instance.api, 'a'),
            box(instance.api, 'b'),
          ]),
        ),
      );
      for (var i = 0; i < 2; i++) {
        final document = (await tester.request('/')).document!;
        expect(
          document
              .querySelectorAll('[role=checkbox]')
              .map((e) => e.attributes['aria-checked']),
          ['mixed', 'false', 'true'],
        );
        await pumpEventQueue();
        expect(controller.hasListeners, isFalse);
      }
    },
  );
}
