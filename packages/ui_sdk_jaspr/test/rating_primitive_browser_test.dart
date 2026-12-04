@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Half-star radios and hidden inputs rendered from authored parts.
Component _rating(RatingParts parts, int max) => SdkDomPart(
  slot: 'root',
  tag: 'div',
  id: 'root',
  attributes: {'role': 'radiogroup'},
  events: {'pointerleave': (_) => parts.root.resolve(null).leave()},
  children: [
    for (var i = 1; i <= max; i++)
      SdkPrimitivePart(
        slot: 'item',
        properties: {'index': i},
        builder: (_) {
          final star = parts.item.resolve(i);
          return span(
            id: 'star-$i',
            attributes: {'data-fill': '${star.fill}'},
            [
              for (final score in star.scores) ...[
                SdkPrimitivePart(
                  slot: 'radio',
                  properties: {'value': ratingFormValue(score)},
                  builder: (_) {
                    final view = parts.radio.resolve(score);
                    return button(
                      id: 'r-${view.value}',
                      attributes: {
                        'type': 'button',
                        'role': 'radio',
                        'aria-label': view.label,
                        'aria-checked': '${view.checked}',
                        'tabindex': view.tabStop ? '0' : '-1',
                      },
                      events: {
                        'click': (event) => view.press(event),
                        'pointerenter': (_) => view.hover(),
                        'keydown': (event) {
                          final e = event as web.KeyboardEvent;
                          if (view.navigate(e.key)) e.preventDefault();
                        },
                      },
                      const [],
                    );
                  },
                ),
                SdkPrimitivePart(
                  slot: 'input',
                  properties: {'value': ratingFormValue(score)},
                  builder: (_) {
                    final input = parts.input.resolve(score);
                    return Component.element(
                      tag: 'input',
                      id: 'i-${input.value}',
                      attributes: {
                        'type': 'radio',
                        'hidden': '',
                        'value': input.value,
                        if (input.name case final name?) 'name': name,
                        if (input.checked) 'checked': '',
                        if (input.disabled) 'disabled': '',
                      },
                    );
                  },
                ),
              ],
            ],
          );
        },
      ),
  ],
);

void main() {
  testClient(
    'authored rating radios preview, rove, submit, reset and follow their fieldset',
    (tester) async {
      late void Function(void Function()) update;
      var locked = false;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return form(id: 'form', [
              fieldset(disabled: locked, [
                SdkPrimitive(
                  definition: ratingPrimitive,
                  options: const SdkRatingOptions.declarative(
                    defaultValue: 1,
                    max: 3,
                    step: 0.5,
                    name: 'score',
                  ),
                  builder: (instance) => _rating(instance.parts, 3),
                ),
              ]),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      String? submitted() =>
          web.FormData(el('form') as web.HTMLFormElement).get('score')
              as String?;
      void key(String key) => web.document.activeElement!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
        ),
      );
      // Compiled to JavaScript, whole doubles print without a decimal point.
      double fill(int star) =>
          double.parse(el('star-$star').getAttribute('data-fill')!);
      final changes = <String>[];
      el('root').addEventListener(
        'change',
        ((web.Event e) => changes.add(
          (e.target as web.HTMLInputElement).value,
        )).toJS,
      );

      expect(submitted(), '1');
      expect(el('r-1').getAttribute('tabindex'), '0');
      el('r-2.5').dispatchEvent(web.PointerEvent('pointerenter'));
      await pumpEventQueue();
      expect(fill(3), 0.5);
      el('root').dispatchEvent(web.PointerEvent('pointerleave'));
      await pumpEventQueue();
      expect(fill(3), 0);

      el('r-1').focus();
      key('ArrowRight');
      await pumpEventQueue();
      expect(web.document.activeElement, el('r-1.5'));
      expect(submitted(), '1.5');
      el('r-3').click();
      await pumpEventQueue();
      expect(submitted(), '3');
      expect(changes, ['1.5', '3']);

      (el('form') as web.HTMLFormElement).reset();
      await pumpEventQueue();
      expect(submitted(), '1');
      expect(el('r-1').getAttribute('aria-checked'), 'true');

      update(() => locked = true);
      await pumpEventQueue();
      expect(el('r-1').getAttribute('tabindex'), '-1');
      el('r-2').click();
      await pumpEventQueue();
      expect(
        submitted(),
        isNull,
        reason: 'A disabled fieldset submits nothing.',
      );
    },
  );
}
