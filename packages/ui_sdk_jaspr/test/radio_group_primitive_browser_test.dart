@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// An authored radio with its hidden form input and indicator.
class _Radio extends StatelessComponent {
  const _Radio(this.value, this.label, {this.disabled = false});
  final String value, label;
  final bool disabled;
  @override
  Component build(BuildContext context) {
    final parts = radioGroupPrimitive.of(context).parts;
    final view = parts.root.resolve(value);
    final input = parts.input.resolve(value);
    final indicator = parts.indicator.resolve(RadioIndicatorProps(value));
    return span([
      SdkPrimitivePart(
        slot: 'root',
        properties: {'value': value, 'disabled': disabled},
        builder: (_) => button(
          id: value,
          attributes: {
            'type': 'button',
            'role': 'radio',
            'aria-checked': '${view.checked}',
            'tabindex': view.tabStop ? '0' : '-1',
            if (view.disabled) 'aria-disabled': 'true',
          },
          events: {
            'click': (event) => view.press(event),
            'keydown': (event) {
              final e = event as web.KeyboardEvent;
              final rtl =
                  web.window
                      .getComputedStyle(e.currentTarget as web.Element)
                      .direction ==
                  'rtl';
              if (view.navigate(e.key, rtl: rtl)) e.preventDefault();
            },
          },
          [
            if (indicator.present) span(id: '$value-dot', const []),
            Component.text(label),
          ],
        ),
      ),
      SdkPrimitivePart(
        slot: 'input',
        properties: {'value': value},
        builder: (_) => Component.element(
          tag: 'input',
          id: '$value-input',
          attributes: {
            'type': 'radio',
            'hidden': '',
            'value': input.value,
            if (input.name case final name?) 'name': name,
            if (input.checked) 'checked': '',
            if (input.disabled) 'disabled': '',
          },
        ),
      ),
    ]);
  }
}

void main() {
  testClient(
    'authored radios rove, select, submit, reset and follow their fieldset',
    (tester) async {
      final size = RadioController<String>(['s', 'm', 'l'], defaultValue: 'm');
      late void Function(void Function()) update;
      var locked = false, rtl = false;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return form(id: 'form', [
              fieldset(id: 'fields', disabled: locked, [
                SdkPrimitive(
                  definition: radioGroupPrimitive,
                  options: SdkRadioGroupOptions(controller: size, name: 'size'),
                  builder: (instance) => SdkDomPart(
                    slot: 'group',
                    tag: 'div',
                    id: 'group',
                    attributes: {'role': 'radiogroup', if (rtl) 'dir': 'rtl'},
                    children: const [
                      _Radio('s', 'Small', disabled: true),
                      _Radio('m', 'Medium'),
                      _Radio('l', 'Large'),
                    ],
                  ),
                ),
              ]),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      web.Element? active() => web.document.activeElement;
      void key(String key) => active()!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
        ),
      );
      String? submitted() =>
          web.FormData(el('form') as web.HTMLFormElement).get('size')
              as String?;
      List<String> stops() {
        final nodes = el('group').querySelectorAll('[tabindex="0"]');
        return [
          for (var i = 0; i < nodes.length; i++)
            (nodes.item(i) as web.Element).id,
        ];
      }

      expect(stops(), ['m']);
      expect(submitted(), 'm');
      expect(web.document.getElementById('m-dot'), isNotNull);
      final changes = <String>[];
      el('group').addEventListener(
        'change',
        ((web.Event e) => changes.add(
          (e.target as web.HTMLInputElement).value,
        )).toJS,
      );

      el('m').focus();
      key('ArrowDown');
      await pumpEventQueue();
      expect(active(), el('l'));
      expect(size.value, 'l');
      expect(stops(), ['l']);
      expect(submitted(), 'l');
      // The disabled radio is skipped when the group loops.
      key('ArrowRight');
      await pumpEventQueue();
      expect((active(), size.value), (el('m'), 'm'));
      el('s').click();
      el('l').click();
      await pumpEventQueue();
      expect(size.value, 'l');
      expect(changes, ['l', 'm', 'l']);

      update(() => rtl = true);
      await pumpEventQueue();
      el('l').focus();
      key('ArrowLeft');
      await pumpEventQueue();
      expect(size.value, 'm');

      (el('form') as web.HTMLFormElement).reset();
      await pumpEventQueue();
      expect(size.value, 'm');
      size.syncValue('l');
      await pumpEventQueue();
      (el('form') as web.HTMLFormElement).reset();
      await pumpEventQueue();
      expect(size.value, 'm');
      expect((el('m-input') as web.HTMLInputElement).checked, isTrue);
      expect((el('l-input') as web.HTMLInputElement).checked, isFalse);

      el('l').focus();
      size.focus();
      await pumpEventQueue();
      expect(active(), el('m'));

      update(() => locked = true);
      await pumpEventQueue();
      expect(stops(), isEmpty);
      el('l').click();
      await pumpEventQueue();
      expect(size.value, 'm');
    },
  );
}
