@TestOn('vm')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testServer(
    'a typed radio group renders one tab stop without retaining listeners',
    (tester) async {
      final controller = RadioController<String>(['a', 'b', 'c']);
      Component radio(String value, {bool disabled = false}) =>
          SdkPrimitivePart(
            slot: 'root',
            properties: {'value': value, 'disabled': disabled},
            builder: (_) => Builder(
              builder: (context) {
                final view = radioGroupPrimitive
                    .of(context)
                    .parts
                    .root
                    .resolve(value);
                return button(
                  id: value,
                  attributes: {
                    'role': 'radio',
                    'aria-checked': '${view.checked}',
                    'tabindex': view.tabStop ? '0' : '-1',
                  },
                  [.text(value)],
                );
              },
            ),
          );
      tester.pumpComponent(
        SdkPrimitive(
          definition: radioGroupPrimitive,
          options: SdkRadioGroupOptions(controller: controller),
          builder: (_) =>
              div([radio('a', disabled: true), radio('b'), radio('c')]),
        ),
      );
      for (var i = 0; i < 2; i++) {
        final document = (await tester.request('/')).document!;
        expect(
          document
              .querySelectorAll('[role=radio]')
              .map((e) => e.attributes['tabindex']),
          ['-1', '0', '-1'],
        );
        await pumpEventQueue();
        expect(controller.hasListeners, isFalse);
      }
    },
  );
}
