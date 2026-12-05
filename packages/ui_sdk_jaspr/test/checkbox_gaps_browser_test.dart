@TestOn('browser')
library;

import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/testing.dart' show settle;
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

Component _box(CheckboxGroupApi group, String value, {bool disabled = false}) =>
    SdkPrimitive(
      key: ValueKey(value),
      definition: checkboxPrimitive,
      options: SdkCheckboxOptions.declarative(
        group: group,
        value: value,
        disabled: disabled,
      ),
      builder: (instance) {
        final root = instance.parts.root.resolve(null);
        return SdkDomPart(
          slot: 'root',
          tag: 'button',
          id: value,
          attributes: {
            'type': 'button',
            'aria-checked': '${root.on}',
            if (root.disabled) 'disabled': '',
          },
          events: {'click': (event) => root.press(event)},
        );
      },
    );

void main() {
  testClient(
    'focus goes to the first enabled checkbox in the document, not the first to join',
    (tester) async {
      late CheckboxGroupApi api;
      late void Function(void Function()) update;
      var all = false;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkPrimitive(
              definition: checkboxGroupPrimitive,
              options: const SdkCheckboxGroupOptions.declarative(),
              builder: (instance) {
                api = instance.api;
                return SdkDomPart(
                  slot: 'group',
                  tag: 'div',
                  id: 'group',
                  attributes: const {'role': 'group'},
                  children: [
                    // These two mount after 'later', but sit before it.
                    if (all) _box(instance.api, 'disabled', disabled: true),
                    if (all) _box(instance.api, 'earlier'),
                    _box(instance.api, 'later'),
                  ],
                );
              },
            );
          },
        ),
      );
      await settle();
      update(() => all = true);
      await settle();
      api.focus();
      expect(web.document.activeElement?.id, 'earlier');
    },
  );
}
