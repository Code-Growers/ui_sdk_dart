@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// An authored checkbox that belongs to [group].
Component _box(CheckboxGroupApi group, String value, {bool parent = false}) =>
    SdkPrimitive(
      definition: checkboxPrimitive,
      options: SdkCheckboxOptions.declarative(
        group: group,
        value: value,
        parent: parent,
      ),
      builder: (instance) {
        final root = instance.parts.root.resolve(null);
        final input = instance.parts.input.resolve(null);
        return Component.fragment([
          SdkDomPart(
            slot: 'root',
            tag: 'button',
            id: value,
            attributes: {
              'type': 'button',
              'aria-checked': root.mixed ? 'mixed' : '${root.on}',
              if (root.disabled) 'disabled': '',
            },
            events: {'click': (event) => root.press(event)},
          ),
          if (!parent)
            SdkDomPart(
              slot: 'input',
              tag: 'input',
              id: '$value-input',
              attributes: {
                'type': 'checkbox',
                'hidden': '',
                if (input.name case final name?) 'name': name,
                'value': input.value,
                if (input.on) 'checked': '',
                if (input.disabled) 'disabled': '',
              },
            ),
        ]);
      },
    );

void main() {
  testClient(
    'authored grouped checkboxes submit, reset and follow their parent and fieldset',
    (tester) async {
      final changes = <List<String>>[];
      late void Function(void Function()) update;
      var locked = false;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return form(id: 'form', [
              fieldset(disabled: locked, [
                SdkPrimitive(
                  definition: checkboxGroupPrimitive,
                  options: SdkCheckboxGroupOptions.declarative(
                    defaultValue: const ['apple'],
                    name: 'fruit',
                    required: true,
                    onValueChange: (change) => changes.add(change.value),
                  ),
                  builder: (instance) {
                    final group = instance.parts.group.resolve(null);
                    final proxy = instance.parts.groupInput.resolve(null);
                    return SdkDomPart(
                      slot: 'group',
                      tag: 'div',
                      id: 'group',
                      attributes: {
                        'role': 'group',
                        if (group.disabled) 'aria-disabled': 'true',
                      },
                      children: [
                        _box(instance.api, 'all', parent: true),
                        _box(instance.api, 'apple'),
                        _box(instance.api, 'pear'),
                        SdkDomPart(
                          slot: 'group-input',
                          tag: 'input',
                          id: 'proxy',
                          attributes: {
                            'type': 'checkbox',
                            'hidden': '',
                            if (proxy.checked) 'checked': '',
                            if (proxy.required) 'required': '',
                          },
                        ),
                      ],
                    );
                  },
                ),
              ]),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      List<String> submitted() => [
        for (final value in web.FormData(
          el('form') as web.HTMLFormElement,
        ).getAll('fruit').toDart)
          (value as JSString).toDart,
      ];
      bool proxyChecked() => (el('proxy') as web.HTMLInputElement).checked;

      expect(el('all').getAttribute('aria-checked'), 'mixed');
      expect(el('apple').getAttribute('aria-checked'), 'true');
      expect(submitted(), ['apple']);

      el('pear').click();
      await pumpEventQueue();
      expect(submitted(), ['apple', 'pear']);
      expect(el('all').getAttribute('aria-checked'), 'true');

      el('all').click();
      await pumpEventQueue();
      expect(changes.last, isEmpty);
      expect(el('apple').getAttribute('aria-checked'), 'false');
      expect(submitted(), isEmpty);
      expect(proxyChecked(), isFalse);
      expect(
        (el('form') as web.HTMLFormElement).checkValidity(),
        isFalse,
        reason: 'A required group needs a value.',
      );

      el('all').click();
      await pumpEventQueue();
      expect(submitted(), ['apple', 'pear']);
      expect(proxyChecked(), isTrue);

      (el('form') as web.HTMLFormElement).reset();
      await pumpEventQueue();
      expect(changes.last, ['apple']);
      expect(submitted(), ['apple']);
      expect(el('pear').getAttribute('aria-checked'), 'false');
      expect(el('all').getAttribute('aria-checked'), 'mixed');

      update(() => locked = true);
      await pumpEventQueue();
      expect(el('group').getAttribute('aria-disabled'), 'true');
      expect(el('pear').hasAttribute('disabled'), isTrue);
      expect(el('all').hasAttribute('disabled'), isTrue);
    },
  );
}
