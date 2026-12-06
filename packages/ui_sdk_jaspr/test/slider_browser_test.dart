@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show StatefulBuilder, StateSetter;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

Future<void> nextFrame() {
  final frame = Completer<void>();
  web.window.requestAnimationFrame(((num _) => frame.complete()).toJS);
  return frame.future;
}

void main() {
  testClient(
    'stacked thumbs follow the active and last changed thumb in paint order',
    (tester) async {
      final c = SliderController(initial: [50, 50]);
      final css = web.HTMLStyleElement()
        ..textContent = """
      #range {width:200px}
      #range [data-slot="slider-track"] {height:40px}
      #range [data-thumb] {width:20px;height:20px}
    """;
      web.document.head!.append(css);
      addTearDown(() => css.remove());
      tester.pumpComponent(
        SdkSlider(id: 'range', controller: c, thumbLabel: (i) => 'Level $i'),
      );
      await pumpEventQueue();
      final rect = web.document
          .getElementById('range')!
          .getBoundingClientRect();
      final x = rect.left.round() + 100, y = rect.top.round() + 20;
      web.Element top() => web.document.elementFromPoint(x, y)!;
      void send(String type, int dx) => top().dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            button: 0,
            pointerId: 3,
            clientX: x + dx,
            clientY: y,
          ),
        ),
      );
      expect(top().getAttribute('data-index'), '1');
      send('pointerdown', 0);
      await pumpEventQueue();
      expect(top().getAttribute('data-index'), '0');
      expect(top().hasAttribute('data-dragging'), isTrue);
      send('pointermove', -20);
      await nextFrame();
      send('pointermove', 0);
      send('pointerup', 0);
      await pumpEventQueue();
      expect(c.values, [50, 50]);
      expect(top().getAttribute('data-index'), '0');
      expect(top().hasAttribute('data-dragging'), isFalse);
      expect(
        web.document.querySelector('[data-index]')!.getAttribute('data-index'),
        '0',
      );
    },
  );

  for (final lock in ['read-only', 'disabled', 'fieldset']) {
    testClient('becoming $lock settles a drag before release', (tester) async {
      final commits = <SliderChange>[];
      final c = SliderController(initial: [20], onCommit: commits.add);
      late StateSetter update;
      var locked = false;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return fieldset(id: 'controls', [
              div(
                attributes: {'style': 'width:200px'},
                [
                  SdkSlider(
                    id: 'level',
                    controller: c,
                    thumbLabel: (_) => 'Level',
                    disabled: locked && lock == 'disabled',
                    readOnly: locked && lock == 'read-only',
                    required: true,
                    showValue: true,
                  ),
                ],
              ),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('level')!;
      final rect = root.getBoundingClientRect();
      void send(String type, int offset) => root.dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            button: 0,
            pointerId: 5,
            clientX: rect.left.round() + offset,
          ),
        ),
      );
      void setLock(bool enabled) {
        if (lock == 'fieldset') {
          web.document
              .getElementById('controls')!
              .toggleAttribute('disabled', enabled);
        } else {
          update(() => locked = enabled);
        }
      }

      send('pointerdown', 100);
      send('pointermove', 120);
      await nextFrame();
      await pumpEventQueue();
      final slots = [
        root,
        for (final name in ['control', 'track', 'indicator', 'thumb', 'value'])
          root.querySelector('[data-slot="slider-$name"]')!,
      ];
      for (final slot in slots) {
        expect(slot.getAttribute('data-orientation'), 'horizontal');
        expect(slot.hasAttribute('data-required'), isTrue);
        expect(slot.hasAttribute('data-dragging'), isTrue);
      }
      setLock(true);
      await pumpEventQueue();
      expect(commits.single.value, [60]);
      expect(commits.single.reason, SliderReason.drag);
      for (final slot in slots) {
        expect(slot.hasAttribute('data-dragging'), isFalse);
        expect(
          slot.hasAttribute(
            lock == 'read-only' ? 'data-readonly' : 'data-disabled',
          ),
          isTrue,
        );
      }
      setLock(false);
      await pumpEventQueue();
      send('pointermove', 150);
      send('pointerup', 150);
      expect(c.values, [60]);
      expect(commits, hasLength(1));
      send('pointerdown', 100);
      send('pointerup', 100);
      expect(commits.last.value, [50]);
      expect(commits, hasLength(2));
    });
  }

  for (final alignment in SliderThumbAlignment.values) {
    for (final direction in ['ltr', 'rtl', 'vertical']) {
      testClient('$direction slider with ${alignment.name} thumb alignment', (
        tester,
      ) async {
        final c = SliderController(initial: [0]);
        final vertical = direction == 'vertical';
        final reverse = vertical || direction == 'rtl';
        final edge = alignment == SliderThumbAlignment.edge;
        tester.pumpComponent(
          SdkSlider(
            id: 'level',
            controller: c,
            thumbLabel: (_) => 'Level',
            thumbAlignment: alignment,
            showValue: true,
            vertical: vertical,
            rtl: direction == 'rtl',
          ),
        );
        await pumpEventQueue();
        final root = web.document.getElementById('level') as web.HTMLElement;
        final track =
            root.querySelector('[data-slot="slider-track"]') as web.HTMLElement;
        final thumb = root.querySelector('[data-thumb="0"]') as web.HTMLElement;
        final css = web.HTMLStyleElement()
          ..textContent =
              """
            #level { width: ${vertical ? 40 : 200}px }
            #level [data-slot="slider-track"] { height: ${vertical ? 200 : 40}px }
            #level [data-thumb] { width: 40px; height: 40px }
          """;
        web.document.head!.append(css);
        addTearDown(() => css.remove());
        final rect = track.getBoundingClientRect();
        double offset() {
          final bounds = thumb.getBoundingClientRect();
          if (vertical) return rect.bottom - bounds.top - bounds.height / 2;
          if (reverse) return rect.right - bounds.left - bounds.width / 2;
          return bounds.left + bounds.width / 2 - rect.left;
        }

        void send(web.Element node, String type, int distance) {
          final coordinate = reverse ? 200 - distance : distance;
          node.dispatchEvent(
            web.PointerEvent(
              type,
              web.PointerEventInit(
                bubbles: true,
                cancelable: true,
                button: 0,
                pointerId: 2,
                clientX: rect.left.round() + (vertical ? 20 : coordinate),
                clientY: rect.top.round() + (vertical ? coordinate : 20),
              ),
            ),
          );
        }

        expect(offset(), closeTo(edge ? 20 : 0, .1));
        send(track, 'pointerdown', edge ? 60 : 50);
        send(track, 'pointerup', edge ? 60 : 50);
        await pumpEventQueue();
        expect(c.valueAt(0), 25);
        expect(offset(), closeTo(edge ? 60 : 50, .1));
        send(thumb, 'pointerdown', edge ? 65 : 55);
        send(track, 'pointermove', 105);
        send(track, 'pointerup', 105);
        expect(c.valueAt(0), 50);
        c.syncValues([100]);
        await pumpEventQueue();
        expect(offset(), closeTo(edge ? 180 : 200, .1));
      });
    }
  }

  for (final alignment in SliderThumbAlignment.values) {
    testClient('section direction and language with ${alignment.name} thumbs', (
      tester,
    ) async {
      final inherited = SliderController(initial: [2.5], max: 10, step: .5);
      final overridden = SliderController(initial: [2.5], max: 10, step: .5);
      tester.pumpComponent(
        div(
          id: 'section',
          attributes: {'dir': 'rtl', 'lang': 'de'},
          [
            for (final (id, controller) in [
              ('inherited', inherited),
              ('overridden', overridden),
            ])
              SdkSlider(
                id: id,
                controller: controller,
                thumbLabel: (_) => 'Level',
                thumbAlignment: alignment,
                showValue: true,
                name: id,
                rtl: id == 'overridden' ? false : null,
                locale: id == 'overridden' ? 'en' : null,
              ),
          ],
        ),
      );
      await pumpEventQueue();
      final section = web.document.getElementById('section')!;
      final css = web.HTMLStyleElement()
        ..textContent = """
        #section [data-slider] {width:200px}
        #section [data-slot="slider-track"] {height:40px}
        #section [data-thumb] {width:40px;height:40px}
      """;
      web.document.head!.append(css);
      addTearDown(() => css.remove());
      double center(String id) {
        final root = web.document.getElementById(id)!;
        final thumb = root
            .querySelector('[data-thumb]')!
            .getBoundingClientRect();
        return thumb.left + thumb.width / 2 - root.getBoundingClientRect().left;
      }

      final offset = alignment == SliderThumbAlignment.edge ? 60 : 50;
      expect(center('inherited'), closeTo(200 - offset, .1));
      expect(center('overridden'), closeTo(offset, .1));
      for (final (id, spoken) in [
        ('inherited', '2,5'),
        ('overridden', '2.5'),
      ]) {
        final root = web.document.getElementById(id)!;
        final input = root.querySelector('input[type=range]')!;
        expect(input.getAttribute('aria-valuetext'), spoken);
        expect(root.querySelector('output')!.textContent, spoken);
        expect(
          (root.querySelector(
            'input[type=hidden]',
          ) as web.HTMLInputElement).value,
          '2.5',
        );
        for (final type in ['keydown', 'keyup']) {
          input.dispatchEvent(
            web.KeyboardEvent(
              type,
              web.KeyboardEventInit(key: 'ArrowLeft', bubbles: true),
            ),
          );
        }
      }
      expect(inherited.values, [3]);
      expect(overridden.values, [2]);
      inherited.syncValues([2.5]);
      section.setAttribute('dir', 'ltr');
      await pumpEventQueue();
      expect(center('inherited'), closeTo(offset, .1));
      final input = section.querySelector('input[type=range]')!;
      input.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'ArrowLeft', bubbles: true),
        ),
      );
      expect(inherited.values, [2]);
    });
  }

  testClient('currency range formats its output and each thumb', (
    tester,
  ) async {
    tester.pumpComponent(
      SdkSlider(
        id: 'cost',
        name: 'cost',
        controller: SliderController(initial: [3, 4.25], step: .01),
        thumbLabel: (i) => 'Cost $i',
        showValue: true,
        locale: 'en',
        formatOptions: const NumberInputFormat(
          style: NumberInputStyle.currency,
          currency: 'USD',
        ),
      ),
    );
    await pumpEventQueue();
    final root = web.document.getElementById('cost')!;
    expect(root.querySelector('output')!.textContent, r'$3.00 – $4.25');
    expect(
      root
          .querySelector('[data-index="1"] input')!
          .getAttribute('aria-valuetext'),
      r'$4.25',
    );
    expect(
      (root.querySelector('[type=hidden]') as web.HTMLInputElement).value,
      '3/4.25',
    );
  });

  testClient('pointer motion starts at the pressed thumb value', (
    tester,
  ) async {
    final writes = <SliderChange>[];
    final c = SliderController(initial: [40, 50], onChange: writes.add);
    tester.pumpComponent(
      div(
        attributes: {'style': 'width:200px'},
        [SdkSlider(id: 'range', controller: c, thumbLabel: (i) => 'Thumb $i')],
      ),
    );
    await pumpEventQueue();
    final root = web.document.getElementById('range') as web.HTMLElement;
    final thumb = root.querySelector('[data-thumb="0"]')!;
    final rect = root.getBoundingClientRect();
    void send(web.Element node, String type, double fraction) =>
        node.dispatchEvent(
          web.PointerEvent(
            type,
            web.PointerEventInit(
              bubbles: true,
              cancelable: true,
              pointerType: 'mouse',
              buttons: type == 'pointerup' ? 0 : 1,
              pointerId: 1,
              button: 0,
              clientX: (rect.x + fraction * rect.width).round(),
            ),
          ),
        );
    send(thumb, 'pointerdown', .47);
    expect(writes, isEmpty);
    await pumpEventQueue();
    expect(root.querySelectorAll('[data-index][data-dragging]').length, 1);
    expect(thumb.hasAttribute('data-dragging'), isTrue);
    send(root, 'pointermove', .51);
    send(root, 'pointerup', .51);
    expect(c.values, [44, 50]);
    expect(writes.single.thumb, 0);
  });

  testClient(
    'range follows the primary pointer outside its root and flushes once on release',
    (tester) async {
      final writes = <SliderChange>[], commits = <SliderChange>[];
      final c = SliderController(
        initial: [25],
        onChange: writes.add,
        onCommit: commits.add,
      );
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:200px'},
          [SdkSlider(id: 'range', controller: c, thumbLabel: (_) => 'Value')],
        ),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('range')!;
      final rect = root.getBoundingClientRect();
      web.PointerEvent event(
        String type,
        int x, {
        int id = 1,
        bool primary = true,
      }) => web.PointerEvent(
        type,
        web.PointerEventInit(
          pointerType: 'touch',
          isPrimary: primary,
          pointerId: id,
          clientX: rect.left.round() + x,
          button: 0,
          buttons: 1,
          bubbles: true,
          cancelable: true,
        ),
      );
      root.dispatchEvent(event('pointerdown', 100, primary: false));
      expect(writes, isEmpty);
      final down = event('pointerdown', 50);
      root.dispatchEvent(down);
      expect(isDragPress(down), true);
      web.document.dispatchEvent(event('pointermove', 120));
      web.document.dispatchEvent(event('pointermove', 200, id: 2));
      web.document.dispatchEvent(event('pointermove', 140));
      expect(writes, isEmpty);
      web.document.dispatchEvent(event('pointerup', 140));
      expect(writes.single.value, [70]);
      expect(commits.single.value, [70]);
      expect(root.dispatchEvent(event('click', 140)), false);
      expect(root.dispatchEvent(event('click', 140)), true);
    },
  );

  testClient(
    'Escape restores the range and consumes only the canceled release click',
    (tester) async {
      var clicks = 0, escaped = 0;
      final commits = <SliderChange>[];
      final c = SliderController(initial: [50], onCommit: commits.add);
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:200px'},
          events: {'click': (_) => clicks++, 'keydown': (_) => escaped++},
          [SdkSlider(id: 'volume', controller: c, thumbLabel: (_) => 'Volume')],
        ),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('volume') as web.HTMLElement;
      final thumb =
          web.document.getElementById('volume-thumb-0') as web.HTMLInputElement;
      final rect = root.getBoundingClientRect();
      void pointer(String type, double fraction) => root.dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            pointerId: 7,
            pointerType: 'mouse',
            buttons: type == 'pointerup' ? 0 : 1,
            button: 0,
            clientX: (rect.x + fraction * rect.width).round(),
          ),
        ),
      );
      pointer('pointerdown', .5);
      pointer('pointermove', .75);
      await nextFrame();
      expect(c.values, [75]);
      final escape = web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
      );
      thumb.dispatchEvent(escape);
      expect(escape.defaultPrevented, isTrue);
      expect(escaped, 0);
      pointer('pointerup', .75);
      void click() => root.dispatchEvent(
        web.MouseEvent(
          'click',
          web.MouseEventInit(bubbles: true, cancelable: true),
        ),
      );
      click();
      expect((c.valueAt(0), thumb.value, clicks), (50.0, '50', 0));
      expect(commits, isEmpty);
      click();
      expect(clicks, 1);
      pointer('pointerdown', .75);
      pointer('pointercancel', .75);
      expect(commits.single.value, [75]);
    },
  );

  testClient(
    'native range adjustment, external form reset and disabled fieldset',
    (tester) async {
      final changes = <SliderChange>[];
      final controller = SliderController(
        initial: [20, 80],
        onCommit: changes.add,
      );
      tester.pumpComponent(
        div([
          form(id: 'prices', []),
          fieldset(id: 'group', [
            SdkSlider(
              id: 'price',
              controller: controller,
              thumbInputId: 'minimum',
              thumbLabel: (i) => 'Price $i',
              name: 'range',
              form: 'prices',
              showValue: true,
            ),
          ]),
        ]),
      );
      await pumpEventQueue();
      final first =
          web.document.getElementById('minimum') as web.HTMLInputElement;
      final formElement =
          web.document.getElementById('prices') as web.HTMLFormElement;
      final hidden = web.document.querySelector(
        'input[name=range]',
      ) as web.HTMLInputElement;
      expect(first.type, 'range');
      first.value = '35';
      first.dispatchEvent(web.Event('input'));
      await pumpEventQueue();
      expect(controller.values, [35, 80]);
      expect(changes.single.reason, SliderReason.accessibilityAdjust);
      expect(hidden.value, '35/80');
      expect(web.document.querySelector('output')!.textContent, '35 – 80');
      formElement.reset();
      await pumpEventQueue();
      expect(controller.values, [20, 80]);
      expect(first.value, '20');
      expect(hidden.value, '20/80');
      web.document.getElementById('group')!.setAttribute('disabled', '');
      first.value = '45';
      first.dispatchEvent(web.Event('input'));
      expect(controller.values, [20, 80]);
      expect(first.value, '20');
    },
  );

  testClient('only the edited slider bubbles form events through its proxy', (
    tester,
  ) async {
    var veto = false;
    late SliderController c;
    c = SliderController(
      initial: [20, 80],
      controlled: true,
      onChange: (event) {
        c.syncValues(event.value);
        if (veto) event.cancel();
      },
    );
    tester.pumpComponent(
      form(
        id: 'sliders',
        attributes: {'style': 'width:200px'},
        [
          for (final id in ['price', 'mirror'])
            SdkSlider(
              id: id,
              controller: c,
              name: id,
              thumbLabel: (i) => 'Price $i',
            ),
        ],
      ),
    );
    await pumpEventQueue();
    final formNode = web.document.getElementById('sliders')!;
    final thumb =
        web.document.getElementById('price-thumb-0') as web.HTMLInputElement;
    final events = <(String, String, String, bool)>[];
    for (final type in ['input', 'change']) {
      formNode.addEventListener(
        type,
        ((web.Event event) {
          final field = event.target as web.HTMLInputElement;
          events.add((event.type, field.name, field.value, event.composed));
        }).toJS,
      );
    }
    void key(String type) => thumb.dispatchEvent(
      web.KeyboardEvent(
        type,
        web.KeyboardEventInit(bubbles: true, key: 'ArrowRight'),
      ),
    );
    for (final type in ['keydown', 'keydown', 'keyup']) {
      key(type);
      await pumpEventQueue();
    }
    expect(events, [
      ('input', 'price', '21/80', true),
      ('input', 'price', '22/80', true),
      ('change', 'price', '22/80', false),
    ]);
    events.clear();
    veto = true;
    key('keydown');
    key('keyup');
    await pumpEventQueue();
    expect(events, isEmpty);
    veto = false;

    final root = web.document.getElementById('price') as web.HTMLElement;
    final rect = root.getBoundingClientRect();
    void pointer(String type, int x) => root.dispatchEvent(
      web.PointerEvent(
        type,
        web.PointerEventInit(
          button: 0,
          pointerId: 7,
          bubbles: true,
          clientX: rect.left.round() + x,
        ),
      ),
    );
    pointer('pointerdown', 60);
    await pumpEventQueue();
    pointer('pointermove', 80);
    await nextFrame();
    await pumpEventQueue();
    pointer('pointerup', 80);
    await pumpEventQueue();
    expect(events, [
      ('input', 'price', '30/80', true),
      ('input', 'price', '40/80', true),
      ('change', 'price', '40/80', false),
    ]);

    events.clear();
    pointer('pointerdown', 60);
    await pumpEventQueue();
    thumb.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'Escape', bubbles: true),
      ),
    );
    pointer('pointerup', 60);
    await pumpEventQueue();
    expect(events, [
      ('input', 'price', '30/80', true),
      ('input', 'price', '40/80', true),
    ]);

    events.clear();
    thumb.value = '49';
    for (final type in ['input', 'change']) {
      thumb.dispatchEvent(web.Event(type, web.EventInit(bubbles: true)));
    }
    await pumpEventQueue();
    expect(events, [('input', '', '49', false), ('change', '', '49', false)]);
    expect(c.values, [49, 80]);
    events.clear();
    c.setValues([1, 90]);
    c.restoreFormValue('3/85');
    await pumpEventQueue();
    expect(events, isEmpty);
  });

  testClient(
    'controlled slider reset uses its explicit default only when accepted',
    (tester) async {
      final requests = <SliderChange>[];
      var veto = true;
      late SliderController withDefault;
      withDefault = SliderController(
        initial: [10, 90],
        controlled: true,
        defaultValues: [12.5, 50],
        onChange: (e) {
          requests.add(e);
          withDefault.syncValues(e.value);
          if (veto) e.cancel();
        },
      );
      final noDefault = SliderController(
        initial: [10, 90],
        controlled: true,
        onChange: requests.add,
      );
      tester.pumpComponent(
        div([
          form(id: 'f', []),
          SdkSlider(
            id: 'a',
            name: 'a',
            form: 'f',
            controller: noDefault,
            thumbLabel: (i) => 'A $i',
          ),
          SdkSlider(
            id: 'b',
            name: 'b',
            form: 'f',
            controller: withDefault,
            thumbLabel: (i) => 'B $i',
          ),
        ]),
      );
      await pumpEventQueue();
      final formNode = web.document.getElementById('f') as web.HTMLFormElement;
      String? submitted(String name) =>
          (web.FormData(formNode).get(name) as JSString?)?.toDart;
      withDefault.syncValues([20, 70]);
      noDefault.syncValues([20, 70]);
      await pumpEventQueue();
      formNode.reset();
      await pumpEventQueue();
      expect(requests.length, 1);
      expect(requests.single.reason, SliderReason.reset);
      expect(submitted('a'), '20/70');
      expect(submitted('b'), '20/70');
      veto = false;
      formNode.reset();
      await pumpEventQueue();
      expect(requests.length, 2);
      expect(withDefault.values, [12.5, 50]);
      expect(submitted('a'), '20/70');
      expect(submitted('b'), '12.5/50');
    },
  );
}
