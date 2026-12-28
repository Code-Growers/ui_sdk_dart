@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Authored root and hidden input parts for a checkbox or switch.
List<Component> _control<T>(
  String id,
  CheckRootState<T> root,
  CheckInputState input,
  Component indicator,
) => [
  SdkDomPart(
    slot: 'root',
    tag: 'button',
    id: id,
    attributes: {
      'type': 'button',
      'aria-checked': root.mixed ? 'mixed' : '${root.on}',
      if (root.disabled) 'disabled': '',
      if (root.readOnly) 'aria-readonly': 'true',
    },
    events: {'click': (event) => root.press(event)},
    children: [indicator],
  ),
  SdkDomPart(
    slot: 'input',
    tag: 'input',
    id: '$id-input',
    attributes: {
      'type': 'checkbox',
      'hidden': '',
      if (input.name case final name?) 'name': name,
      'value': input.value,
      if (input.on) 'checked': '',
      if (input.disabled) 'disabled': '',
    },
  ),
];

void main() {
  testClient(
    'authored checkbox and switch parts submit, reset and follow their fieldset',
    (tester) async {
      final terms = CheckboxController(initial: CheckState.mixed);
      terms.setDefault(CheckState.mixed);
      late void Function(void Function()) update;
      var locked = false;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return form(id: 'form', [
              fieldset(id: 'fields', disabled: locked, [
                SdkPrimitive(
                  definition: checkboxPrimitive,
                  options: SdkCheckboxOptions(
                    controller: terms,
                    name: 'terms',
                    value: 'yes',
                  ),
                  builder: (instance) => Component.fragment(
                    _control(
                      'terms',
                      instance.parts.root.resolve(null),
                      instance.parts.input.resolve(null),
                      SdkPrimitivePart(
                        slot: 'indicator',
                        properties: const {'keepMounted': false},
                        builder: (props) {
                          final view = instance.parts.indicator.resolve(
                            props['keepMounted'] == true,
                          );
                          return view.present
                              ? span(id: 'mark', [
                                  .text(view.mixed ? '-' : 'x'),
                                ])
                              : span(const []);
                        },
                      ),
                    ),
                  ),
                ),
              ]),
              SdkPrimitive(
                definition: switchPrimitive,
                options: const SdkSwitchOptions.declarative(
                  name: 'alerts',
                  defaultChecked: true,
                ),
                builder: (instance) {
                  final thumb = instance.parts.thumb.resolve(null);
                  return Component.fragment(
                    _control(
                      'alerts',
                      instance.parts.root.resolve(null),
                      instance.parts.input.resolve(null),
                      SdkDomPart(
                        slot: 'thumb',
                        tag: 'span',
                        id: 'thumb',
                        attributes: {if (thumb.on) 'data-checked': ''},
                      ),
                    ),
                  );
                },
              ),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      web.HTMLInputElement field(String id) =>
          el('$id-input') as web.HTMLInputElement;
      String? submitted(String name) =>
          web.FormData(el('form') as web.HTMLFormElement).get(name) as String?;

      expect(el('terms').getAttribute('aria-checked'), 'mixed');
      expect(el('mark').textContent, '-');
      expect(field('terms').indeterminate, isTrue);
      expect(submitted('alerts'), 'on');
      expect(el('thumb').hasAttribute('data-checked'), isTrue);

      final changes = <String>[];
      field('terms').addEventListener(
        'change',
        ((web.Event _) => changes.add('change')).toJS,
      );
      el('terms').click();
      await pumpEventQueue();
      expect(terms.value, CheckState.checked);
      expect(el('terms').getAttribute('aria-checked'), 'true');
      expect(field('terms').indeterminate, isFalse);
      expect(submitted('terms'), 'yes');
      expect(changes, ['change']);

      el('alerts').click();
      await pumpEventQueue();
      expect(el('thumb').hasAttribute('data-checked'), isFalse);
      expect(submitted('alerts'), isNull);

      (el('form') as web.HTMLFormElement).reset();
      await pumpEventQueue();
      expect(terms.value, CheckState.mixed);
      expect(field('terms').indeterminate, isTrue);
      expect(el('alerts').getAttribute('aria-checked'), 'true');
      expect(field('alerts').checked, isTrue);

      terms.focus();
      await pumpEventQueue();
      expect(web.document.activeElement, el('terms'));

      update(() => locked = true);
      await pumpEventQueue();
      expect(el('terms').hasAttribute('disabled'), isTrue);
      el('terms').click();
      await pumpEventQueue();
      expect(terms.value, CheckState.mixed);
    },
  );

  testClient(
    "a checkbox or switch rendered as an <input> warns, and a button doesn't",
    (tester) async {
      final warnings = <String>[];
      SdkDevtools.output = warnings.add;
      addTearDown(() => SdkDevtools.output = null);
      Component root(String tag) => SdkDomPart(
        slot: 'root',
        tag: tag,
        attributes: const {'aria-label': 'Terms'},
      );
      Component checkbox(String tag) => SdkPrimitive(
        definition: checkboxPrimitive,
        options: SdkCheckboxOptions(controller: CheckboxController()),
        builder: (_) => root(tag),
      );
      tester.pumpComponent(
        div([
          checkbox('input'),
          SdkPrimitive(
            definition: switchPrimitive,
            options: SdkSwitchOptions(controller: SwitchController()),
            builder: (_) => root('input'),
          ),
          checkbox('button'),
        ]),
      );
      await pumpEventQueue();
      expect(warnings.where((message) => message.contains('<input>')), [
        contains("not the checkbox's"),
        contains("not the switch's"),
      ]);
    },
  );
}
