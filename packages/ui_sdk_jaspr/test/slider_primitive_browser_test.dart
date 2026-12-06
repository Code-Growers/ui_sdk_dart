@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// A range slider rendered entirely from authored parts.
Component _slider(SliderParts parts, int thumbs) {
  final control = parts.control.resolve(null);
  final indicator = parts.indicator.resolve(null);
  return SdkDomPart(
    slot: 'root',
    tag: 'div',
    id: 'root',
    attributes: {if (parts.root.resolve(null).disabled) 'data-disabled': ''},
    children: [
      SdkDomPart(
        slot: 'control',
        tag: 'div',
        id: 'control',
        attributes: const {
          'style':
              'position:relative;width:200px;height:20px;touch-action:none',
        },
        events: {
          'pointerdown': (event) {
            final e = event as web.PointerEvent;
            final thumb = (e.target as web.Element).getAttribute('data-index');
            control.press(
              e.clientX.toDouble(),
              e.clientY.toDouble(),
              thumb: thumb == null ? null : int.parse(thumb),
            );
          },
          'pointermove': (event) {
            final e = event as web.PointerEvent;
            control.move(e.clientX.toDouble(), e.clientY.toDouble());
          },
          'pointerup': (_) => control.release(),
        },
        children: [
          SdkDomPart(
            slot: 'track',
            tag: 'div',
            id: 'track',
            attributes: {
              'style': 'position:absolute;inset:0',
              'data-start': '${indicator.start}',
            },
          ),
          for (var i = 0; i < thumbs; i++)
            SdkPrimitivePart(
              slot: 'thumb',
              properties: {'index': i},
              builder: (_) {
                final thumb = parts.thumb.resolve(i);
                return div(
                  attributes: {
                    'data-index': '$i',
                    if (thumb.dragging) 'data-dragging': '',
                  },
                  [
                    SdkPrimitivePart(
                      slot: 'thumb-input',
                      properties: {'index': i},
                      builder: (_) {
                        final view = parts.thumbInput.resolve(i);
                        return input(
                          id: 'thumb-$i',
                          type: InputType.range,
                          value: '${view.value}',
                          disabled: view.disabled,
                          attributes: {
                            'min': '${view.min}',
                            'max': '${view.max}',
                            'step': '${view.step}',
                            'aria-valuetext': view.valueText,
                          },
                          events: {
                            'keydown': (event) {
                              final e = event as web.KeyboardEvent;
                              if (thumb.key(e.key, shift: e.shiftKey)) {
                                e.preventDefault();
                              }
                            },
                            'keyup': (_) => thumb.keyUp(),
                          },
                        );
                      },
                    ),
                  ],
                );
              },
            ),
        ],
      ),
      SdkDomPart(
        slot: 'value',
        tag: 'output',
        id: 'value',
        children: [Component.text(parts.value.resolve(null).text)],
      ),
      Builder(
        builder: (_) {
          final view = parts.input.resolve(null);
          return SdkDomPart(
            slot: 'input',
            tag: 'input',
            id: 'hidden',
            attributes: {
              'type': 'hidden',
              if (view.name case final name?) 'name': name,
              'value': view.value,
              if (view.disabled) 'disabled': '',
            },
          );
        },
      ),
    ],
  );
}

void main() {
  testClient(
    'authored slider parts drag, step, submit, reset and follow their fieldset',
    (tester) async {
      final commits = <List<double>>[];
      late void Function(void Function()) update;
      var locked = false;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return form(id: 'form', [
              fieldset(disabled: locked, [
                SdkPrimitive(
                  definition: sliderPrimitive,
                  options: SdkSliderOptions.declarative(
                    defaultValue: const [20, 80],
                    step: 10,
                    name: 'price',
                    onValueCommit: (change) => commits.add(change.value),
                  ),
                  builder: (instance) => _slider(instance.parts, 2),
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
          web.FormData(el('form') as web.HTMLFormElement).get('price')
              as String?;
      final box = el('control').getBoundingClientRect();
      void pointer(String type, double fraction) => el('control').dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            bubbles: true,
            clientX: (box.left + box.width * fraction).round(),
            clientY: (box.top + 5).round(),
            pointerId: 1,
            isPrimary: true,
          ),
        ),
      );
      final events = <String>[];
      for (final name in ['input', 'change']) {
        el('hidden')
            .addEventListener(name, ((web.Event _) => events.add(name)).toJS);
      }

      expect(submitted(), '20/80');
      expect(el('value').textContent, '20 – 80');

      // A track press moves the nearest thumb and focuses it.
      pointer('pointerdown', 0.68);
      await pumpEventQueue();
      expect(web.document.activeElement, el('thumb-1'));
      pointer('pointermove', 0.91);
      pointer('pointerup', 0.91);
      await pumpEventQueue();
      expect(commits, [
        [20, 90],
      ]);
      expect(submitted(), '20/90');
      // The press and the move each report input; the release commits.
      expect(events, ['input', 'input', 'change']);
      expect((el('thumb-1') as web.HTMLInputElement).value, '90');

      // Keys step the focused thumb and commit on release.
      el('thumb-0').focus();
      el('thumb-0').dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'End', bubbles: true, cancelable: true),
        ),
      );
      el('thumb-0').dispatchEvent(
        web.KeyboardEvent('keyup', web.KeyboardEventInit(key: 'End')),
      );
      await pumpEventQueue();
      expect(submitted(), '90/90');
      expect(commits.last, [90, 90]);
      expect(el('thumb-1').getAttribute('min'), '90');

      (el('form') as web.HTMLFormElement).reset();
      await pumpEventQueue();
      expect(submitted(), '20/80');
      expect(el('value').textContent, '20 – 80');

      update(() => locked = true);
      await pumpEventQueue();
      expect(el('root').hasAttribute('data-disabled'), isTrue);
      pointer('pointerdown', 0.5);
      await pumpEventQueue();
      expect(el('value').textContent, '20 – 80');
    },
  );

  for (final alignment in SliderThumbAlignment.values) {
    testClient('authored slider parts map presses for ${alignment.name} '
        'thumb alignment', (tester) async {
      late SliderApi api;
      tester.pumpComponent(
        SdkPrimitive(
          definition: sliderPrimitive,
          options: SdkSliderOptions.declarative(thumbAlignment: alignment),
          builder: (instance) {
            api = instance.api;
            final parts = instance.parts;
            final control = parts.control.resolve(null);
            return SdkDomPart(
              slot: 'control',
              tag: 'div',
              id: 'control',
              attributes: const {
                'style': 'position:relative;width:200px;height:20px',
              },
              events: {
                'pointerdown': (event) {
                  final e = event as web.PointerEvent;
                  control.press(e.clientX.toDouble(), e.clientY.toDouble());
                },
                'pointerup': (_) => control.release(),
              },
              children: [
                SdkPrimitivePart(
                  slot: 'thumb',
                  properties: const {'index': 0},
                  builder: (_) => div(
                    attributes: {
                      'data-alignment': parts.thumb
                          .resolve(0)
                          .thumbAlignment
                          .name,
                      'style': 'position:absolute;width:20px;height:20px',
                    },
                    const [],
                  ),
                ),
              ],
            );
          },
        ),
      );
      await pumpEventQueue();
      final control = web.document.getElementById('control')!;
      final box = control.getBoundingClientRect();
      Future<double> press(double x) async {
        for (final type in ['pointerdown', 'pointerup']) {
          control.dispatchEvent(
            web.PointerEvent(
              type,
              web.PointerEventInit(
                bubbles: true,
                clientX: (box.left + x).round(),
                clientY: (box.top + 5).round(),
                pointerId: 1,
                isPrimary: true,
              ),
            ),
          );
        }
        await pumpEventQueue();
        return api.values.single;
      }

      expect(
        web.document
            .querySelector('[data-alignment]')!
            .getAttribute('data-alignment'),
        alignment.name,
      );
      // An edge-aligned 20 pixel thumb's center travels from 10 to 190.
      final edge = alignment == SliderThumbAlignment.edge;
      expect(await press(190), edge ? 100 : 95);
      expect(await press(10), edge ? 0 : 5);
      expect(await press(46), edge ? 20 : 23);
    });
  }
}
