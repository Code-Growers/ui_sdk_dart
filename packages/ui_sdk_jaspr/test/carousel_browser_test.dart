@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'dart:async';
import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:ui_sdk_jaspr/src/controller_view.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

void main() {
  testClient('external subscriptions follow carousel controller replacement', (
    tester,
  ) async {
    final first = CarouselController(slideCount: 2);
    final second = CarouselController(slideCount: 3);
    final states = <(String, bool, int)>[];
    final stopFirst = first.subscribe(
      () => states.add(('first', first.attached, first.page)),
    );
    final stopSecond = second.subscribe(
      () => states.add(('second', second.attached, second.page)),
    );
    SdkCarousel carousel(CarouselController c) => SdkCarousel(
      id: 'outside',
      label: 'Photos',
      controller: c,
      slideBuilder: (i) => div([.text('Photo $i')]),
    );
    final source = InputController();
    tester.pumpComponent(
      ControllerView(
        controller: source,
        builder: () => switch (source.value) {
          'second' => carousel(second),
          'removed' => div([]),
          _ => carousel(first),
        },
      ),
    );
    await pumpEventQueue();
    expect(states, contains(('first', true, 0)));
    first.step(1);
    await pumpEventQueue();
    expect(states.last, ('first', true, 1));
    source.setValue('second');
    await pumpEventQueue();
    expect(
      states,
      containsAllInOrder([('first', false, 1), ('second', true, 0)]),
    );
    stopFirst();
    stopSecond();
    final count = states.length;
    second.step(1);
    source.setValue('removed');
    await pumpEventQueue();
    expect(states, hasLength(count));
    expect(second.attached, isFalse);
  });

  testClient(
    'viewport Tab stop follows focusable slide content and boundary buttons remain reachable',
    (tester) async {
      final changes = <int>[];
      final c = CarouselController(
        slideCount: 2,
        onPageChange: (e) => changes.add(e.value),
      );
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:200px'},
          [
            SdkCarousel(
              id: 'stops',
              label: 'Slides',
              controller: c,
              showPlay: false,
              slideBuilder: (i) => i == 0
                  ? div(id: 'first-content', [])
                  : button([.text('Offscreen')]),
            ),
          ],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final view = el('stops-viewport');
      expect(view.tabIndex, 0);
      final first =
          web.document.createElement('button') as web.HTMLButtonElement;
      el('first-content').appendChild(first);
      await pumpEventQueue();
      expect(view.tabIndex, -1);
      first.disabled = true;
      await pumpEventQueue();
      expect(view.tabIndex, 0);
      first.disabled = false;
      await pumpEventQueue();
      expect(view.tabIndex, -1);
      final previous = web.document.querySelector(
        '[data-slot="carousel-previous"]',
      ) as web.HTMLButtonElement;
      previous.focus();
      expect(web.document.activeElement, previous);
      expect(previous.getAttribute('aria-disabled'), 'true');
      c.setPlaying(true);
      previous.click();
      expect(changes, isEmpty);
      expect(c.playing, true);
      c.setPlaying(false);
      first.remove();
      await pumpEventQueue();
      expect(view.tabIndex, 0);
    },
  );

  testClient(
    'rotation stops when a keyboard user enters and continues across internal focus changes',
    (tester) async {
      final reasons = <CarouselReason?>[];
      final c = CarouselController(
        slideCount: 2,
        playing: true,
        onPlayingChange: (event) => reasons.add(event.reason),
      );
      tester.pumpComponent(
        div([
          button(id: 'outside', [.text('Before')]),
          SdkCarousel(
            id: 'focus-play',
            label: 'Slides',
            controller: c,
            slideBuilder: (i) => input(id: 'editor-$i'),
          ),
        ]),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final outside = el('outside'), editor = el('editor-0');
      void key(String name, {bool alt = false}) {
        outside.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: name, altKey: alt, bubbles: true),
          ),
        );
      }

      void enter(web.HTMLElement target, web.HTMLElement from) {
        target.dispatchEvent(
          web.FocusEvent(
            'focusin',
            web.FocusEventInit(relatedTarget: from, bubbles: true),
          ),
        );
      }

      key('Alt', alt: true);
      enter(editor, outside);
      expect(c.playing, true);
      key('Tab', alt: true);
      enter(editor, outside);
      expect(c.playing, false);
      expect(reasons, [CarouselReason.focus]);
      c.setPlaying(true);
      enter(el('focus-play-viewport'), editor);
      expect(c.playing, true);
      editor.dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(pointerType: 'mouse', bubbles: true),
        ),
      );
      enter(editor, outside);
      expect(c.playing, true);
      key('Tab');
      web.window.dispatchEvent(web.Event('blur'));
      enter(editor, outside);
      expect(c.playing, true);
      c.setPlaying(false);
    },
  );

  for (final measured in [false, true]) {
    testClient(
      'a responsive static carousel retains slide nodes and resumes after a held touch (measured=$measured)',
      (tester) async {
        final css = web.HTMLStyleElement()
          ..textContent = '[data-slot=carousel-next] { display:flex }';
        web.document.head!.append(css);
        addTearDown(() => css.remove());
        final breakpoint = InputController(initial: 'wide');
        final completed = <int>[];
        final c = CarouselController(
          slideCount: 4,
          variableSize: measured,
          loop: true,
          interval: const Duration(milliseconds: 350),
          onPageChangeComplete: completed.add,
        );
        tester.pumpComponent(
          div(
            id: 'sizing-host',
            attributes: {'style': 'width:940px'},
            [
              ControllerView(
                controller: breakpoint,
                builder: () => div(
                  attributes: {'style': 'width:200px'},
                  [
                    SdkCarousel(
                      id: 'responsive',
                      label: 'Slides',
                      controller: c,
                      disabled: breakpoint.value == 'wide',
                      slideExtent: (_) => 200,
                      slideBuilder: (i) => input(id: 'responsive-input-$i'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
        await pumpEventQueue();
        web.HTMLElement el(String id) =>
            web.document.getElementById(id) as web.HTMLElement;
        final host = el('sizing-host'),
            root = el('responsive'),
            slide = el('responsive-slide-0');
        final field = el('responsive-input-0') as web.HTMLInputElement;
        field.value = 'draft';
        final observer = web.ResizeObserver(
          (() {
            breakpoint.setValue(host.clientWidth >= 900 ? 'wide' : 'narrow');
          }).toJS,
        )..observe(host);
        addTearDown(() => observer.disconnect());
        void expectStatic() {
          expect(c.disabled, true);
          expect(root.hasAttribute('role'), false);
          expect(root.querySelectorAll('[data-slot=carousel-item]').length, 4);
          for (final name in [
            'role',
            'aria-label',
            'aria-roledescription',
            'inert',
            'aria-hidden',
            'data-in-view',
          ]) {
            expect(slide.hasAttribute(name), false, reason: name);
          }
          expect(slide.style.cssText, isEmpty);
          expect(el('responsive-viewport').hasAttribute('tabindex'), false);
          expect(
            (root.querySelector(
              '[data-slot=carousel-next]',
            ) as web.HTMLElement).hidden,
            true,
          );
          expect(
            web.window
                .getComputedStyle(
                  root.querySelector('[data-slot=carousel-next]')!,
                )
                .display,
            'none',
          );
          expect(el('responsive-input-0'), field);
          expect(field.value, 'draft');
        }

        expectStatic();
        host.style.width = '500px';
        await Future<void>.delayed(const Duration(milliseconds: 110));
        expect(c.disabled, false);
        expect(root.getAttribute('role'), 'region');
        c.go(2);
        await Future<void>.delayed(const Duration(milliseconds: 70));
        final view = el('responsive-viewport');
        view.dispatchEvent(web.Event('touchstart'));
        c.setPlaying(true);
        host.style.width = '940px';
        await Future<void>.delayed(const Duration(milliseconds: 450));
        expectStatic();
        expect(c.page, 2);
        expect(completed, isEmpty);
        host.style.width = '500px';
        await Future<void>.delayed(const Duration(milliseconds: 140));
        expect(c.paused, isFalse);
        expect(el('responsive-slide-0'), slide);
        expect(c.page, 2);
        await Future<void>.delayed(const Duration(milliseconds: 350));
        expect(c.page, 3);
        c.setPlaying(false);
      },
    );
  }

  testClient(
    'clicking the exposed edge of an inert slide pages to it without activating its link',
    (tester) async {
      final changes = <CarouselReason?>[],
          activations = <int>[],
          done = Completer<int>();
      final c = CarouselController(
        slideCount: 4,
        variableSize: true,
        onPageChange: (event) => changes.add(event.reason),
        onPageChangeComplete: done.complete,
      );
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:200px'},
          [
            SdkCarousel(
              id: 'peek',
              label: 'Slides',
              controller: c,
              slideExtent: (_) => 165,
              slideBuilder: (i) =>
                  button(onClick: () => activations.add(i), [.text('Read $i')]),
            ),
          ],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final v = web.document.getElementById('peek-viewport')!;
      final slide = web.document.getElementById('peek-slide-1')!;
      expect(slide.hasAttribute('inert'), isTrue);
      final r = v.getBoundingClientRect();
      final x = (r.right - 12).floor(), y = (r.top + 5).floor();
      final hit = web.document.elementFromPoint(x.toDouble(), y.toDouble())!;
      hit.dispatchEvent(
        web.MouseEvent(
          'click',
          web.MouseEventInit(clientX: x, clientY: y, bubbles: true),
        ),
      );
      expect(await done.future, 1);
      expect(changes, [CarouselReason.itemPress]);
      expect(activations, isEmpty);
      (slide.querySelector('button') as web.HTMLButtonElement).click();
      expect(activations, [1]);
      expect(changes, [CarouselReason.itemPress]);
    },
  );

  for (final loop in [false, true]) {
    testClient(
      'progress follows the viewport between pages and updates item CSS (loop=$loop)',
      (tester) async {
        final c = CarouselController(slideCount: 5, dragFree: true, loop: loop);
        tester.pumpComponent(
          div(
            attributes: {'style': 'width:200px'},
            [
              SdkCarousel(
                id: 'progress',
                label: 'Slides',
                controller: c,
                slideExtent: (_) => 200,
                slideBuilder: (i) => .text('Slide $i'),
              ),
            ],
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
        web.HTMLElement el(String id) =>
            web.document.getElementById(id) as web.HTMLElement;
        final v = el('progress-viewport'), root = el('progress');
        expect(c.progress, closeTo(0, .001));
        expect(root.style.getPropertyValue('--carousel-progress'), '0.0000');
        expect(root.style.getPropertyValue('--carousel-interval'), '5000ms');
        v.scrollLeft += 100;
        v.dispatchEvent(web.Event('scroll'));
        expect(c.progress, closeTo(loop ? .1 : .125, .001));
        expect(
          root.style.getPropertyValue('--carousel-progress'),
          loop ? '0.1000' : '0.1250',
        );
        expect(
          el('progress-slide-0').style
              .getPropertyValue('--carousel-item-progress'),
          '-0.5000',
        );
        expect(
          el('progress-slide-1').style
              .getPropertyValue('--carousel-item-progress'),
          '0.5000',
        );
        expect(
          el('progress-slide-2').style
              .getPropertyValue('--carousel-item-progress'),
          '1.0000',
        );
      },
    );
  }

  for (final loop in [false, true]) {
    testClient(
      'a reverse RTL drag crosses the loop seam or stretches a bounded edge (loop=$loop)',
      (tester) async {
        final done = Completer<int>();
        final c = CarouselController(
          slideCount: 4,
          loop: loop,
          onPageChangeComplete: done.complete,
        );
        tester.pumpComponent(
          div(
            attributes: {'dir': 'rtl', 'style': 'width:200px'},
            [
              SdkCarousel(
                id: 'rtl-drag',
                label: 'Slides',
                controller: c,
                slideBuilder: (i) => .text('Slide $i'),
              ),
            ],
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
        final v =
            web.document.getElementById('rtl-drag-viewport') as web.HTMLElement;
        final content = v.firstElementChild as web.HTMLElement;
        void send(web.EventTarget target, String type, int x) =>
            target.dispatchEvent(
              web.PointerEvent(
                type,
                web.PointerEventInit(
                  pointerId: 6,
                  pointerType: 'mouse',
                  isPrimary: true,
                  clientX: x,
                  clientY: 10,
                  bubbles: true,
                ),
              ),
            );
        send(v, 'pointerdown', 165);
        send(web.document, 'pointermove', 30);
        if (!loop) {
          expect(v.scrollLeft, 0);
          expect(content.style.getPropertyValue('translate'), isNotEmpty);
        }
        await Future<void>.delayed(const Duration(milliseconds: 70));
        send(web.document, 'pointerup', 30);
        expect(await done.future, loop ? 3 : 0);
        expect(content.style.getPropertyValue('translate'), isEmpty);
        expect(v.scrollLeft, closeTo(loop ? -200 : 0, 1));
        expect(v.style.scrollSnapType, 'x mandatory');
      },
    );
  }

  for (final free in [false, true]) {
    testClient(
      'mouse and pen drag the viewport, preserve ordinary clicks and spare fields (free=$free)',
      (tester) async {
        final taps = <int>[], completed = <int>[];
        final c = CarouselController(
          slideCount: 5,
          dragFree: free,
          onPageChangeComplete: completed.add,
        );
        tester.pumpComponent(
          div(
            attributes: {'style': 'width:200px'},
            [
              SdkCarousel(
                id: 'drag-pages',
                label: 'Slides',
                controller: c,
                slideExtent: (_) => 200,
                slideBuilder: (i) => div([
                  button(id: 'drag-action-$i', onClick: () => taps.add(i), [
                    .text('Open $i'),
                  ]),
                  input(id: 'drag-field-$i'),
                ]),
              ),
            ],
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
        final view = web.document.getElementById(
          'drag-pages-viewport',
        ) as web.HTMLElement;
        final action = web.document.getElementById('drag-action-0')!;
        final field = web.document.getElementById('drag-field-0')!;
        void pointer(
          web.EventTarget target,
          String type,
          int x, {
          String kind = 'mouse',
        }) {
          target.dispatchEvent(
            web.PointerEvent(
              type,
              web.PointerEventInit(
                pointerId: 7,
                pointerType: kind,
                isPrimary: true,
                clientX: x,
                clientY: 10,
                bubbles: true,
                cancelable: true,
                buttons: type == 'pointerup' ? 0 : 1,
              ),
            ),
          );
        }

        void click() => action.dispatchEvent(
          web.MouseEvent(
            'click',
            web.MouseEventInit(bubbles: true, cancelable: true),
          ),
        );
        pointer(action, 'pointerdown', 180);
        pointer(web.document, 'pointerup', 180);
        click();
        expect(taps, [0]);
        pointer(field, 'pointerdown', 180);
        pointer(web.document, 'pointermove', 30);
        pointer(web.document, 'pointerup', 30);
        expect(view.scrollLeft, 0);
        final kind = free ? 'pen' : 'mouse';
        pointer(action, 'pointerdown', 180, kind: kind);
        pointer(web.document, 'pointermove', 150, kind: kind);
        pointer(web.document, 'pointermove', 45, kind: kind);
        await Future<void>.delayed(const Duration(milliseconds: 70));
        final released = view.scrollLeft;
        expect(released, inInclusiveRange(100, 145));
        expect(view.hasAttribute('data-dragging'), isTrue);
        pointer(web.document, 'pointerup', 45, kind: kind);
        click();
        expect(taps, [0]);
        await Future<void>.delayed(const Duration(milliseconds: 700));
        expect(view.hasAttribute('data-dragging'), isFalse);
        expect(completed, [1]);
        expect(c.page, 1);
        expect(view.scrollLeft, closeTo(free ? released : 200, 1));
      },
    );
  }

  testClient(
    'visible slide geometry controls accessibility and an offscreen focused slide stays available until blur',
    (tester) async {
      final c = CarouselController(
        slideCount: 5,
        variableSize: true,
        dragFree: true,
      );
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:200px'},
          [
            SdkCarousel(
              id: 'visibility',
              label: 'Slides',
              controller: c,
              slideExtent: (i) => i == 2 ? 400 : 100,
              slideBuilder: (i) => a(id: 'visible-link-$i', href: '#slide-$i', [
                .text('Read $i'),
              ]),
            ),
          ],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final view = el('visibility-viewport');
      List<int> visible() => [
        for (var i = 0; i < 5; i++)
          if (el('visibility-slide-$i').hasAttribute('data-in-view')) i,
      ];
      final first = el('visibility-slide-0');
      expect(visible(), [0, 1]);
      expect(el('visibility-slide-2').getAttribute('aria-hidden'), 'true');
      el('visible-link-0').focus();
      view.scrollLeft = 99;
      view.dispatchEvent(web.Event('scroll'));
      expect(visible(), [1]);
      view.scrollLeft = 100;
      view.dispatchEvent(web.Event('scroll'));
      expect(visible(), [1, 2]);
      expect(first.hasAttribute('inert'), isFalse);
      expect(first.hasAttribute('aria-hidden'), isFalse);
      el('visible-link-1').focus();
      await pumpEventQueue();
      expect(first.hasAttribute('inert'), isTrue);
      expect(first.getAttribute('aria-hidden'), 'true');
      expect(el('visibility-slide-2').hasAttribute('inert'), isFalse);
      expect(web.document.activeElement, el('visible-link-1'));
    },
  );

  testClient(
    'carousel content accepts grid styling and exposes its live region to its controls',
    (tester) async {
      final landed = Completer<void>();
      final c = CarouselController(
        slideCount: 3,
        onPageChangeComplete: (_) => landed.complete(),
      );
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:180px'},
          [
            SdkCarousel(
              id: 'layout',
              label: 'Slides',
              controller: c,
              slideBuilder: (i) => .text('Slide $i'),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('layout')!;
      web.HTMLElement part(String name) =>
          root.querySelector('[data-slot=carousel-$name]') as web.HTMLElement;
      final content = part('content');
      expect(web.window.getComputedStyle(content).display, 'flex');
      expect(content.getAttribute('aria-live'), 'polite');
      expect(content.getAttribute('aria-atomic'), 'false');
      for (final name in ['content', 'viewport', 'item']) {
        expect(part(name).getAttribute('data-orientation'), 'horizontal');
      }
      for (final name in ['previous', 'next', 'play-toggle']) {
        expect(part(name).getAttribute('aria-controls'), content.id);
      }
      expect(part('previous').getAttribute('aria-disabled'), 'true');
      final sheet = web.document.createElement('style') as web.HTMLStyleElement;
      sheet.textContent = '#layout [data-slot=carousel-content]{--carousel-display:grid;grid-auto-flow:column;grid-auto-columns:100%}';
      web.document.head!.appendChild(sheet);
      addTearDown(() => sheet.remove());
      expect(web.window.getComputedStyle(content).display, 'grid');
      part('next').click();
      await landed.future;
      expect(
        web.document
            .getElementById('layout-slide-1')!
            .getBoundingClientRect()
            .left,
        closeTo(part('viewport').getBoundingClientRect().left, 1),
      );
      expect(
        root.querySelector('[data-slot=carousel-indicator][data-selected]')!.id,
        'layout-indicator-1',
      );
      part('play-toggle').click();
      await pumpEventQueue();
      expect(content.getAttribute('aria-live'), 'off');
      expect(part('play-toggle').hasAttribute('data-playing'), isTrue);
      c.setPlaying(false);
    },
  );

  testClient(
    'slide links page by keyboard and transfer focus while fields and composites keep their keys',
    (tester) async {
      final changes = <int>[];
      final c = CarouselController(
        slideCount: 3,
        onPageChange: (e) => changes.add(e.value),
      );
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:200px'},
          [
            SdkCarousel(
              id: 'key-pages',
              label: 'Slides',
              controller: c,
              slideBuilder: (i) => div([
                a(id: 'key-link-$i', href: '#slide-$i', [
                  .text('Read slide $i'),
                ]),
                input(id: 'key-input-$i'),
                div(
                  attributes: {'role': 'toolbar'},
                  [
                    button(id: 'key-tool-$i', [.text('Tool')]),
                  ],
                ),
              ]),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      bool press(
        web.HTMLElement target,
        String key, {
        bool shift = false,
        bool prevented = false,
      }) {
        final event = web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: key,
            bubbles: true,
            cancelable: true,
            shiftKey: shift,
          ),
        );
        if (prevented) event.preventDefault();
        target.dispatchEvent(event);
        return event.defaultPrevented;
      }

      final link = el('key-link-0');
      link.focus();
      expect(press(link, 'ArrowLeft'), isTrue);
      expect(press(link, 'ArrowRight', shift: true), isFalse);
      press(link, 'ArrowRight', prevented: true);
      expect(press(el('key-input-0'), 'End'), isFalse);
      expect(press(el('key-tool-0'), 'ArrowRight'), isFalse);
      expect(changes, isEmpty);
      expect(press(link, 'ArrowRight'), isTrue);
      await pumpEventQueue();
      expect(changes, [1]);
      expect(web.document.activeElement, el('key-pages-slide-1'));
      expect(press(el('key-pages-slide-1'), 'Home'), isTrue);
      await pumpEventQueue();
      expect(web.document.activeElement, el('key-pages-slide-0'));
      expect(changes, [1, 0]);
    },
  );

  for (final measured in [false, true]) {
    testClient(
      'seven Next presses animate forward around five slides (measured=$measured)',
      (tester) async {
        final completed = <int>[], landed = Completer<void>();
        final c = CarouselController(
          slideCount: 5,
          variableSize: measured,
          loop: true,
          onPageChangeComplete: (page) {
            completed.add(page);
            if (!landed.isCompleted) landed.complete();
          },
        );
        tester.pumpComponent(
          div(
            attributes: {'style': 'width:160px'},
            [
              SdkCarousel(
                id: 'circle',
                label: 'Slides',
                controller: c,
                slideExtent: (i) => 140.0 + i * 10,
                slideBuilder: (i) => .text('Slide $i'),
              ),
            ],
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
        final view = web.document.getElementById('circle-viewport')!;
        final nodes = [
          for (var i = 0; i < 5; i++)
            web.document.getElementById('circle-slide-$i')!,
        ];
        final next =
            web.document
                    .getElementById('circle')!
                    .querySelectorAll('button')
                    .item(2)
                as web.HTMLButtonElement;
        var last = 0.0, distance = 0.0, backward = 0.0, intermediate = 0;
        void sample() {
          final edge = view.getBoundingClientRect().left + .1;
          for (final (i, node) in nodes.indexed) {
            final r = node.getBoundingClientRect();
            if (r.left > edge || r.right <= edge) continue;
            final value = i + (edge - r.left) / r.width;
            final delta = (value - last + 2.5) % 5 - 2.5;
            if (delta < 0) backward -= delta;
            distance += delta;
            if ((value - value.round()).abs() > .02) intermediate++;
            last = value;
            return;
          }
        }

        final timer = Timer.periodic(
          const Duration(milliseconds: 16),
          (_) => sample(),
        );
        addTearDown(timer.cancel);
        for (var i = 0; i < 7; i++) {
          next.click();
          await Future<void>.delayed(const Duration(milliseconds: 70));
        }
        await landed.future;
        sample();
        timer.cancel();
        expect(completed, [2]);
        expect(intermediate, greaterThan(5));
        expect(distance, closeTo(7, .03));
        expect(backward, lessThan(.10));
        for (final (i, node) in nodes.indexed) {
          expect(web.document.getElementById('circle-slide-$i'), node);
        }
      },
    );
  }

  testClient('touch catches a moving page until the last release', (
    tester,
  ) async {
    final completed = <int>[], landed = Completer<void>();
    final c = CarouselController(
      slideCount: 6,
      onPageChangeComplete: (page) {
        completed.add(page);
        if (!landed.isCompleted) landed.complete();
      },
    );
    tester.pumpComponent(
      div(
        attributes: {'style': 'width:200px'},
        [
          SdkCarousel(
            id: 'catch-page',
            label: 'Slides',
            controller: c,
            slideBuilder: (i) => .text('Slide $i'),
          ),
        ],
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final view =
        web.document.getElementById('catch-page-viewport') as web.HTMLElement;
    final caught = Completer<double>();
    final listener = ((web.Event _) {
      if (!caught.isCompleted &&
          view.scrollLeft > 10 &&
          view.scrollLeft < 900) {
        final offset = view.scrollLeft;
        view.dispatchEvent(web.Event('touchstart'));
        caught.complete(offset);
      }
    }).toJS;
    view.addEventListener('scroll', listener);
    addTearDown(() => view.removeEventListener('scroll', listener));
    c.go(5);
    final offset = await caught.future;
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(view.scrollLeft, closeTo(offset, 1));
    expect(view.style.scrollSnapType, 'none');
    expect(completed, isEmpty);
    view.dispatchEvent(web.Event('touchstart'));
    final end = web.Event('touchend');
    end.setProperty('touches'.toJS, [JSObject()].toJS);
    view.dispatchEvent(end);
    expect(completed, isEmpty);
    final release = web.Event('touchcancel');
    release.setProperty('touches'.toJS, <JSObject>[].toJS);
    view.dispatchEvent(release);
    await landed.future;
    final nearest = (offset / 200).round();
    expect(completed, [nearest]);
    expect(c.page, nearest);
    expect(view.scrollLeft, closeTo(nearest * 200, 1));
    expect(view.style.scrollSnapType, 'x mandatory');
  });

  testClient('a wheel catches a spring and settles with the scroll reason', (
    tester,
  ) async {
    final reasons = <CarouselReason>[];
    final controller = CarouselController(
      slideCount: 5,
      onPageChange: (change) => reasons.add(change.reason),
    );
    tester.pumpComponent(
      div(
        attributes: {'style': 'width:200px'},
        [
          SdkCarousel(
            id: 'wheel-spring',
            label: 'Slides',
            controller: controller,
            slideBuilder: (i) => .text('Slide $i'),
          ),
        ],
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final viewport =
        web.document.getElementById('wheel-spring-viewport') as web.HTMLElement;
    controller.go(4);
    await pumpEventQueue();
    viewport.dispatchEvent(
      web.WheelEvent('wheel', web.WheelEventInit(deltaX: 120, bubbles: true)),
    );
    viewport.scrollLeft = 205;
    viewport.dispatchEvent(web.Event('scroll'));
    viewport.dispatchEvent(web.Event('scrollend'));
    expect(controller.page, 4);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(controller.page, 1);
    expect(reasons.last, CarouselReason.scroll);
  });

  testClient(
    'programmatic motion passes through intermediate offsets, retargets, and honors reduced motion',
    (tester) async {
      final mediaKey = 'matchMedia'.toJS;
      final original = globalContext.getProperty<JSFunction>(mediaKey);
      addTearDown(() => globalContext.setProperty(mediaKey, original));
      var reduced = false;
      globalContext.setProperty(
        mediaKey,
        ((JSString query) => original.callAsFunction(
          globalContext,
          query.toDart == '(prefers-reduced-motion: reduce)'
              ? (reduced ? 'all' : 'not all').toJS
              : query,
        )).toJS,
      );
      final events = <int>[], landed = Completer<void>();
      final c = CarouselController(
        slideCount: 5,
        onPageChangeComplete: (page) {
          events.add(page);
          if (!landed.isCompleted) landed.complete();
        },
      );
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:200px'},
          [
            SdkCarousel(
              id: 'spring',
              label: 'Slides',
              controller: c,
              slideBuilder: (i) => .text('Slide $i'),
            ),
          ],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final view =
          web.document.getElementById('spring-viewport') as web.HTMLElement;
      view.style.scrollBehavior = 'smooth';
      final moving = Completer<double>();
      final listener = ((web.Event _) {
        if (!moving.isCompleted && view.scrollLeft > 0) {
          moving.complete(view.scrollLeft);
        }
      }).toJS;
      view.addEventListener('scroll', listener);
      addTearDown(() => view.removeEventListener('scroll', listener));
      c.go(3);
      expect(await moving.future, lessThan(600));
      expect(events, isEmpty);
      c.go(1);
      await landed.future;
      expect(events, [1]);
      expect(view.scrollLeft, closeTo(200, 1));
      expect(view.style.scrollSnapType, 'x mandatory');
      reduced = true;
      c.go(4);
      await pumpEventQueue();
      expect(view.scrollLeft, closeTo(800, 1));
      expect(events, [1, 4]);
    },
  );

  testClient(
    'touch hold pauses autoplay with dragging disabled and releases only its own pause',
    (tester) async {
      final c = CarouselController(slideCount: 3, drag: false, playing: true);
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:200px'},
          [
            SdkCarousel(
              id: 'holding',
              label: 'Slides',
              controller: c,
              slideBuilder: (i) => .text('Slide $i'),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final view = web.document.getElementById('holding-viewport')!;
      c.pause(CarouselPause.offscreen, false);
      c.pause(CarouselPause.hidden, false);
      view.dispatchEvent(web.Event('touchstart'));
      expect((c.playing, c.paused), (true, true));
      c.pause(CarouselPause.drag, true);
      final cancel = web.Event('touchcancel');
      cancel.setProperty('touches'.toJS, <JSObject>[].toJS);
      view.dispatchEvent(cancel);
      expect(c.paused, isTrue);
      c.pause(CarouselPause.drag, false);
      expect(c.paused, isFalse);
      c.setPlaying(false);
    },
  );

  testClient(
    'only the final requested page completes and replacing the controller discards pending callbacks',
    (tester) async {
      final results = <int>[], replacementResults = <int>[];
      final landed = Completer<void>(), replacementLanded = Completer<void>();
      final first = CarouselController(
        slideCount: 5,
        onPageChangeComplete: (page) {
          results.add(page);
          if (!landed.isCompleted) landed.complete();
        },
      );
      final second = CarouselController(
        slideCount: 5,
        initial: 1,
        onPageChangeComplete: (page) {
          replacementResults.add(page);
          if (!replacementLanded.isCompleted) replacementLanded.complete();
        },
      );
      final source = InputController();
      tester.pumpComponent(
        ControllerView(
          controller: source,
          builder: () => div(
            attributes: {'style': 'width:160px'},
            [
              SdkCarousel(
                id: 'rapid',
                label: 'Slides',
                controller: source.value.isEmpty ? first : second,
                slideBuilder: (i) => .text('Slide $i'),
              ),
            ],
          ),
        ),
      );
      await pumpEventQueue();
      first.go(2);
      first.go(3);
      first.go(2);
      await landed.future;
      expect(results, [2]);
      first.go(4);
      source.setValue('replacement');
      await pumpEventQueue();
      expect(results, [2]);
      expect(replacementResults, isEmpty);
      final track =
          web.document.getElementById('rapid-viewport') as web.HTMLElement;
      expect(track.scrollLeft, closeTo(160, 1));
      second.go(0);
      await replacementLanded.future;
      expect(replacementResults, [0]);
    },
  );

  for (final native in [true, false]) {
    testClient(
      'carousel waits for finger release and reports one settled page (native scrollend=$native)',
      (tester) async {
        if (!native) {
          final reflect = globalContext.getProperty<JSObject>('Reflect'.toJS);
          final has = reflect.getProperty<JSFunction>('has'.toJS);
          addTearDown(() => reflect.setProperty('has'.toJS, has));
          reflect.setProperty(
            'has'.toJS,
            ((JSObject object, JSAny key) {
              if (key.isA<JSString>() &&
                  (key as JSString).toDart == 'onscrollend') {
                return false.toJS;
              }
              return has.callAsFunction(reflect, object, key) as JSBoolean;
            }).toJS,
          );
        }
        final completed = <int>[], reasons = <CarouselReason?>[];
        final c = CarouselController(
          slideCount: 4,
          onPageChangeComplete: completed.add,
          onPageChange: (event) => reasons.add(event.reason),
        );
        tester.pumpComponent(
          div(
            attributes: {'style': 'width:200px'},
            [
              SdkCarousel(
                id: 'rest',
                label: 'Slides',
                controller: c,
                slideBuilder: (i) => .text('Slide $i'),
              ),
            ],
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
        final view =
            web.document.getElementById('rest-viewport') as web.HTMLElement;
        view.dispatchEvent(web.Event('touchstart'));
        view.scrollLeft = view.clientWidth.toDouble();
        view.dispatchEvent(web.Event('scroll'));
        if (native) view.dispatchEvent(web.Event('scrollend'));
        await Future<void>.delayed(const Duration(milliseconds: 180));
        expect(c.page, 0);
        expect(completed, isEmpty);
        final partial = web.Event('touchend');
        partial.setProperty('touches'.toJS, [JSObject()].toJS);
        view.dispatchEvent(partial);
        expect(c.page, 0);
        final end = web.Event(native ? 'touchend' : 'touchcancel');
        end.setProperty('touches'.toJS, <JSObject>[].toJS);
        view.dispatchEvent(end);
        // A fling can start on lift even after a scrollend under the finger.
        expect(c.page, 0);
        await Future<void>.delayed(const Duration(milliseconds: 180));
        expect(c.page, 1);
        expect(completed, [1]);
        view.dispatchEvent(web.Event('scrollend'));
        await pumpEventQueue();
        expect(completed, [1]);
        expect(reasons, [CarouselReason.swipe]);
        view.scrollLeft = view.clientWidth * 3.0;
        view.dispatchEvent(web.Event('scroll'));
        if (native) view.dispatchEvent(web.Event('scrollend'));
        await Future<void>.delayed(const Duration(milliseconds: 180));
        expect(c.page, 3);
        expect(completed, [1, 3]);
        expect(reasons, [CarouselReason.swipe, CarouselReason.scroll]);
      },
    );
  }

  testClient(
    'a resize scroll arriving before its observer keeps the current loop slide',
    (tester) async {
      // Defer observation so the scroll settlement sees the new viewport first.
      final observer = globalContext.getProperty<JSObject>(
        'ResizeObserver'.toJS,
      );
      final prototype = observer.getProperty<JSObject>('prototype'.toJS);
      final key = 'observe'.toJS,
          original = prototype.getProperty<JSFunction>('observe'.toJS);
      prototype.setProperty(key, ((JSAny? _) {}).toJS);
      addTearDown(() => prototype.setProperty(key, original));
      final changes = <int>[], landed = Completer<void>();
      final c = CarouselController(
        slideCount: 4,
        loop: true,
        onPageChange: (event) => changes.add(event.value),
        onPageChangeComplete: (_) => landed.complete(),
      );
      tester.pumpComponent(
        div(
          id: 'resize-wrap',
          attributes: {'style': 'width:360px'},
          [
            SdkCarousel(
              id: 'resize-loop',
              label: 'Slides',
              controller: c,
              slideBuilder: (i) => span([.text('Card $i')]),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      c.step(1);
      await landed.future;
      final viewport = web.document.getElementById(
        'resize-loop-viewport',
      ) as web.HTMLElement;
      final slide = web.document.getElementById('resize-loop-slide-1')!;
      expect(viewport.scrollLeft, closeTo(360, 1));
      viewport.style.scrollSnapType = 'none';
      (web.document.getElementById(
        'resize-wrap',
      ) as web.HTMLElement).style.width = '180px';
      viewport.scrollLeft = 360;
      viewport.dispatchEvent(web.Event('scroll'));
      viewport.dispatchEvent(web.Event('scrollend'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(c.page, 1);
      expect(changes, [1]);
      expect(viewport.scrollLeft, closeTo(180, 1));
      expect(
        slide.getBoundingClientRect().left,
        closeTo(viewport.getBoundingClientRect().left, 1),
      );
    },
  );

  for (final measured in [false, true]) {
    testClient(
      'hidden loop slides leave paging and keep their original nodes (measured=$measured)',
      (tester) async {
        var landed = Completer<void>();
        final c = CarouselController(
          slideCount: 5,
          variableSize: measured,
          onPageChangeComplete: (_) {
            if (!landed.isCompleted) landed.complete();
          },
          loop: true,
        );
        tester.pumpComponent(
          div(
            attributes: {'style': 'width:120px'},
            [
              SdkCarousel(
                id: 'hidden',
                label: 'Slides',
                controller: c,
                slideExtent: (_) => 120,
                slideBuilder: (i) => span([.text('Card $i')]),
              ),
            ],
          ),
        );
        Future<void> settle() async =>
            Future<void>.delayed(const Duration(milliseconds: 200));
        await settle();
        final viewport =
            web.document.getElementById('hidden-viewport') as web.HTMLElement;
        web.HTMLElement slide(int i) =>
            web.document.getElementById('hidden-slide-$i') as web.HTMLElement;
        final hidden = slide(1);
        landed = Completer<void>();
        c.step(-1);
        await landed.future;
        expect(c.slidesOnPage(c.page), [4]);
        hidden.setAttribute('hidden', '');
        await settle();
        expect(c.visibleSlideCount, 4);
        expect(c.pageCount, 4);
        expect(slide(2).getAttribute('aria-label'), '2 of 4');
        expect(slide(4).getAttribute('aria-label'), '4 of 4');
        expect(web.window.getComputedStyle(hidden).order, '0');
        expect(hidden.hasAttribute('data-active'), isFalse);
        landed = Completer<void>();
        c.go(0);
        await landed.future;
        landed = Completer<void>();
        c.step(1);
        await landed.future;
        expect(slide(2).hasAttribute('data-active'), isTrue);
        expect(
          slide(2).getBoundingClientRect().left,
          closeTo(viewport.getBoundingClientRect().left, 1),
        );
        hidden.removeAttribute('hidden');
        await settle();
        expect(slide(1), hidden);
        expect(c.slidesOnPage(c.page), [2]);
        expect(slide(1).getAttribute('aria-label'), '2 of 5');
        slide(3).style.display = 'none';
        await settle();
        expect(c.visibleSlideCount, 4);
        expect(slide(3).style.display, 'none');
        c.setVisibleSlides([0, 1, 3]);
        await settle();
        expect(c.visibleSlideCount, 2);
        expect(slide(1), hidden);
        c.setVisibleSlides([0, 1, 2, 3, 4]);
        await settle();
        expect(c.visibleSlideCount, 4);
        expect(slide(3).style.display, 'none');
        expect(slide(4).getAttribute('aria-label'), '4 of 4');
      },
    );
  }

  for (final free in [false, true]) {
    testClient(
      'variable slide widths can wrap without duplicating any slide (free drag $free)',
      (tester) async {
        final c = CarouselController(
          slideCount: 5,
          dragFree: free,
          variableSize: true,
          loop: true,
        );
        tester.pumpComponent(
          div(
            attributes: {'style': 'width:120px'},
            [
              SdkCarousel(
                id: 'variable-loop',
                label: 'Slides',
                controller: c,
                slideExtent: (i) => [100.0, 110, 120, 90, 110][i].toDouble(),
                slideBuilder: (i) => span([.text('$i')]),
              ),
            ],
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 180));
        final v = web.document.getElementById(
          'variable-loop-viewport',
        ) as web.HTMLElement;
        expect(c.rotatesMeasuredTrack, true);
        expect(v.scrollLeft, closeTo(c.offsetFor(120), 1));
        v.scrollLeft -= free ? 90 : 110;
        await Future<void>.delayed(const Duration(milliseconds: 240));
        expect(c.page, 4);
        expect(v.querySelectorAll('[data-slot=carousel-item]').length, 5);
        final last = web.document.getElementById('variable-loop-slide-4')!;
        expect(
          last.getBoundingClientRect().left,
          closeTo(v.getBoundingClientRect().left - (free ? 20 : 0), 1),
        );
      },
    );
  }
  testClient(
    'looping a native track keeps the original slide nodes during a backwards swipe from the beginning',
    (tester) async {
      final c = CarouselController(slideCount: 4, loop: true);
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:240px'},
          [
            SdkCarousel(
              id: 'loop',
              label: 'Slides',
              controller: c,
              slideBuilder: (i) => span([.text('$i')]),
            ),
          ],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));
      final v = web.document.getElementById('loop-viewport') as web.HTMLElement;
      final last = web.document.getElementById('loop-slide-3')!;
      expect(v.scrollLeft, closeTo(240, 1));
      v.scrollLeft = 0;
      await Future<void>.delayed(const Duration(milliseconds: 220));
      expect(c.page, 3);
      expect(v.scrollLeft, closeTo(240, 1));
      expect(web.document.getElementById('loop-slide-3'), last);
      expect(
        last.getBoundingClientRect().left,
        closeTo(v.getBoundingClientRect().left, 1),
      );
      v.scrollLeft = 480;
      await Future<void>.delayed(const Duration(milliseconds: 220));
      expect(c.page, 0);
    },
  );
  testClient(
    'unequal slides regroup on resize and indicators focus the measured page',
    (tester) async {
      final landed = Completer<int>();
      final c = CarouselController(
        slideCount: 4,
        perPage: null,
        onPageChangeComplete: landed.complete,
      );
      tester.pumpComponent(
        div(
          id: 'wrap',
          attributes: {'style': 'width:250px'},
          [
            SdkCarousel(
              id: 'art',
              controller: c,
              label: 'Slides',
              slideExtent: (i) => [80.0, 130, 140, 110][i].toDouble(),
              slideBuilder: (i) => span([.text('$i')]),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(c.pageCount, 2);
      final button =
          web.document.getElementById('art-indicator-0') as web.HTMLElement;
      button.focus();
      button.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'End', bubbles: true),
        ),
      );
      await pumpEventQueue();
      expect(c.page, 1);
      expect(web.document.activeElement?.id, 'art-indicator-1');
      expect(await landed.future, 1);
      expect(
        (web.document.getElementById(
          'art-viewport',
        ) as web.HTMLElement).scrollLeft,
        closeTo(210, 1),
      );
      (web.document.getElementById('wrap') as web.HTMLElement).style.width =
          '150px';
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(c.pageCount, 4);
    },
  );

  testClient(
    'a centered loop with slides under half the viewport wide starts on the first slide',
    (tester) async {
      final changes = <int>[];
      final c = CarouselController(
        slideCount: 6,
        loop: true,
        align: CarouselAlign.center,
        variableSize: true,
        onPageChange: (change) => changes.add(change.value),
      );
      tester.pumpComponent(
        div(
          attributes: {'style': 'width:500px'},
          [
            SdkCarousel(
              id: 'centered',
              label: 'Slides',
              controller: c,
              showPlay: false,
              slideExtent: (_) => 200,
              slideBuilder: (i) => div([.text('Slide $i')]),
            ),
          ],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final view = web.document
          .getElementById('centered-viewport')!
          .getBoundingClientRect();
      final first = web.document
          .getElementById('centered-slide-0')!
          .getBoundingClientRect();
      expect(c.page, 0);
      expect(changes, isEmpty);
      expect(first.left, greaterThanOrEqualTo(view.left - .5));
      expect(first.right, lessThanOrEqualTo(view.right + .5));
      expect(
        (first.left + first.width / 2) - (view.left + view.width / 2),
        closeTo(0, 1),
      );
    },
  );
}
