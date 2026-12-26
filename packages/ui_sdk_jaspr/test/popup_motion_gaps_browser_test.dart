@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show Component;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/layout_box.dart' show layoutAxis;
import 'package:ui_sdk_jaspr/src/popup_geometry.dart'
    show popupContentAnchor, positionPopup;
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

web.HTMLElement _add(String html) {
  final host = web.document.createElement('div') as web.HTMLElement;
  host.innerHTML = html.toJS;
  web.document.body!.append(host);
  addTearDown(() => host.remove());
  return host;
}

web.HTMLStyleElement _css(String text) {
  final style = web.document.createElement('style') as web.HTMLStyleElement
    ..textContent = text;
  web.document.head!.append(style);
  addTearDown(() => style.remove());
  return style;
}

const _anchor = (x: 200.0, y: 150.0, width: 50.0, height: 32.0);

/// Places [popup] below the anchor, then checks the box it measured: the
/// scale left over, and where it sits with its own transforms removed.
void _placesUntransformed(
  web.HTMLElement popup, {
  double scale = 1,
  bool checkPosition = true,
}) {
  final placement = positionPopup(
    popup,
    _anchor,
    side: PopupSide.bottom,
    align: PopupAlign.start,
    gap: 4,
    rtl: false,
  );
  expect(placement.scaleX, closeTo(scale, .01));
  expect(placement.scaleY, closeTo(scale, .01));
  if (!checkPosition) return;
  for (final property in const ['transform', 'translate', 'rotate', 'scale']) {
    popup.style.removeProperty(property);
  }
  final box = popup.getBoundingClientRect();
  expect(box.left, closeTo(200, .8));
  expect(box.top, closeTo(186, .8));
}

web.HTMLElement _popup(String style) =>
    _add('<div id="popup" style="position:fixed;left:0;top:0;margin:0;$style"></div>')
            .querySelector('#popup')!
        as web.HTMLElement;

List<web.CSSTransition> _transitions(web.Element el, String property) => el
    .getAnimations()
    .toDart
    .where((a) => a.isA<web.CSSTransition>())
    .cast<web.CSSTransition>()
    .where((t) => t.transitionProperty == property && t.playState == 'running')
    .toList();

void main() {
  group('position: untransformed box', () {
    test('a box at rest is where it is', () {
      _placesUntransformed(_popup('width:100px;height:50px'));
    });

    test('a box scaling in around its top center moves back by the scale', () {
      _placesUntransformed(
        _popup('width:100px;height:50px;transform-origin:50px 0;scale:.95'),
      );
    });

    test(
      'a scale from a transform matrix counts as its own, and so does its move',
      () {
        _placesUntransformed(
          _popup(
            'width:100px;height:50px;transform-origin:50px 0;transform:matrix(.95,0,0,.95,0,8)',
          ),
        );
      },
    );

    test('a box of an exact size is scaled by any visible difference', () {
      final host = _add(
        '<div style="zoom:1.05"><div id="zoomed" style="position:fixed;left:0;top:0;width:200px;height:15px;transform-origin:0 0"></div></div>',
      );
      _placesUntransformed(
        host.querySelector('#zoomed')! as web.HTMLElement,
        scale: 1.05,
        checkPosition: false,
      );
    });

    test('a box tilted toward the viewer is projected, not scaled', () {
      _placesUntransformed(
        _popup(
          'width:200px;height:120px;transform-origin:100px 0;transform:perspective(600px) rotateX(-20deg)',
        ),
      );
    });

    test("a box with a fractional size isn't scaled", () {
      final popup = _popup(
        'width:100px;height:41.6px;transform-origin:50px 20.8px',
      );
      expect(popup.offsetHeight, 42);
      _placesUntransformed(popup);
    });

    test('a turned box is its own transform, not one scaled around it', () {
      _placesUntransformed(
        _popup('width:100px;height:50px;transform-origin:0 0;rotate:90deg'),
      );
      _placesUntransformed(
        _popup(
          'width:100px;height:50px;transform-origin:0 0;transform:matrix(0,1,-1,0,0,0)',
        ),
      );
    });

    test('a box tilted around x or y is squashed by its own turn, not scaled around it', () {
      for (final rotate in ['x 60deg', '1 0 0 60deg']) {
        _placesUntransformed(
          _popup('width:100px;height:50px;transform-origin:0 0;rotate:$rotate'),
        );
      }
    });

    test('a box sliding in moves back by its translate, in pixels or percent of its size', () {
      _placesUntransformed(_popup('width:100px;height:50px;translate:0px 8px'));
      _placesUntransformed(_popup('width:100px;height:50px;translate:50%'));
    });
  });

  group('position: exact size', () {
    (double, bool) height(String style) {
      final el = _popup(style);
      return layoutAxis(
        web.window.getComputedStyle(el),
        'height',
        'top',
        'bottom',
        el.offsetHeight,
      );
    }

    test('is the border box before offsets round it', () {
      final (exact, isExact) = height('width:200px;height:17.4px');
      expect(exact, closeTo(17.4, .01));
      expect(isExact, isTrue);
      expect(
        height('width:180px;height:40px;padding:.8px 0').$1,
        closeTo(41.6, .01),
      );
      expect(
        height(
          'box-sizing:border-box;width:200px;height:41.6px;padding-top:8px',
        ).$1,
        closeTo(41.6, .01),
      );
    });

    test("is the offsets when styles don't give it", () {
      final host = _add('<span id="inline">Some words</span>');
      final el = host.querySelector('#inline')! as web.HTMLElement;
      final style = web.window.getComputedStyle(el);
      expect(style.width, 'auto');
      expect(layoutAxis(style, 'width', 'left', 'right', el.offsetWidth), (
        el.offsetWidth.toDouble(),
        false,
      ));
    });
  });

  group('animate-in', () {
    test('an enter jumps the transitions its starting style starts, inside the element too', () {
      _css('''
#enter i { transition: opacity 10s linear, color 10s linear; color: rgb(255, 0, 0) }
#enter.hover i { color: rgb(0, 0, 255) }
#enter[data-starting-style] i { opacity: 0 }
''');
      final el =
          _add('<span id="enter"><i>Path</i></span>').querySelector('#enter')!
              as web.HTMLElement;
      final path = el.querySelector('i')!;
      web.window.getComputedStyle(path).color;
      el.classList.add('hover');
      web.window.getComputedStyle(path).color;
      expect(_transitions(path, 'color'), hasLength(1));
      final stop = animateIn(el);
      expect(
        _transitions(path, 'opacity'),
        isEmpty,
        reason: 'The enter jumps to its starting style.',
      );
      expect(web.window.getComputedStyle(path).opacity, '0');
      expect(
        _transitions(path, 'color'),
        hasLength(1),
        reason: 'A transition that was running keeps running.',
      );
      stop();
    });

    test(
      'an enter leaves an element alone while a transition of its own runs',
      () {
        _css('''
#own { display: inline-block; transition: opacity 10s linear, transform 10s linear }
#own.leaving { opacity: 0 }
#own[data-starting-style] { transform: scale(.5) }
''');
        final el =
            _add('<span id="own">Box</span>').querySelector('#own')!
                as web.HTMLElement;
        web.window.getComputedStyle(el).opacity;
        el.classList.add('leaving');
        web.window.getComputedStyle(el).opacity;
        _transitions(el, 'opacity').single.currentTime = 5000.toJS;
        el.classList.remove('leaving');
        final stop = animateIn(el);
        expect(_transitions(el, 'transform'), hasLength(1));
        expect(_transitions(el, 'opacity'), hasLength(1));
        stop();
      },
    );

    test(
      'an enter lets a transition inside ease back from where its exit left it',
      () {
        _css('''
#back i { display: inline-block; transition: opacity 10s linear }
#back.leaving i { opacity: 0 }
''');
        final el =
            _add('<span id="back"><i>Path</i></span>').querySelector('#back')!
                as web.HTMLElement;
        final path = el.querySelector('i')!;
        web.window.getComputedStyle(path).opacity;
        el.classList.add('leaving');
        web.window.getComputedStyle(path).opacity;
        final leaving = _transitions(path, 'opacity').single;
        leaving.currentTime = 5000.toJS;
        el.classList.remove('leaving');
        final stop = animateIn(el);
        final back = _transitions(path, 'opacity');
        expect(back, hasLength(1), reason: 'It eases back.');
        expect(
          double.parse(web.window.getComputedStyle(path).opacity),
          inExclusiveRange(.4, .6),
          reason: 'From where its exit left it.',
        );
        stop();
      },
    );
  });

  group('popup-exit-together', () {
    Future<(DialogController<void, void>, List<bool>)> mountDialog(
      ClientTester tester,
    ) async {
      final c = DialogController<void, void>();
      final completed = <bool>[];
      tester.pumpComponent(
        SdkDialog<void, void>(
          id: 'share',
          title: 'Share',
          trigger: 'Share',
          controller: c,
          onOpenChangeComplete: completed.add,
          content: (_) => span([]),
        ),
      );
      c.open();
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return (c, completed);
    }

    testClient(
      "content whose exit ends first keeps its ending style until the backdrop's ends",
      (tester) async {
        _css('''
#share { transition: opacity 100ms linear }
#share[data-closed] { opacity: 0 }
#share::backdrop { transition: opacity 600ms linear; background: black }
#share[data-closed]::backdrop { opacity: 0 }
''');
        final (c, completed) = await mountDialog(tester);
        final panel =
            web.document.getElementById('share')! as web.HTMLDialogElement;
        completed.clear();
        c.close();
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(completed, isEmpty, reason: "The backdrop's exit still runs.");
        expect(panel.open, isTrue);
        expect(panel.hasAttribute('data-closed'), isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 600));
        expect(completed, [false]);
        expect(panel.open, isFalse);
      },
    );

    testClient(
      "content with no exit keeps its ending style while the backdrop's plays",
      (tester) async {
        _css('''
#share::backdrop { transition: opacity 400ms linear; background: black }
#share[data-closed]::backdrop { opacity: 0 }
''');
        final (c, completed) = await mountDialog(tester);
        final panel =
            web.document.getElementById('share')! as web.HTMLDialogElement;
        completed.clear();
        c.close();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(completed, isEmpty, reason: "The backdrop's exit still runs.");
        expect(panel.open, isTrue);
        expect(panel.hasAttribute('data-closed'), isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 500));
        expect(completed, [false]);
        expect(panel.open, isFalse);
      },
    );
  });

  group('popup-glue: contentAnchor', () {
    test(
      "falls back to the document when the content's root holds no match",
      () {
        final page = _add(
          '<button id="anchor">Outside</button><div id="host"></div>',
        );
        final shadow = page
            .querySelector('#host')!
            .attachShadow(web.ShadowRootInit(mode: 'open'));
        shadow.innerHTML = '<div id="content"></div>'.toJS;
        final content = shadow.getElementById('content')!;
        expect(
          popupContentAnchor(content, '#anchor'),
          web.document.getElementById('anchor'),
        );
        shadow.innerHTML =
            '<button id="anchor">Inside</button><div id="content"></div>'.toJS;
        expect(
          popupContentAnchor(shadow.getElementById('content')!, '#anchor'),
          shadow.getElementById('anchor'),
        );
      },
    );
  });

  group('position: transform origin', () {
    // The origin in screen pixels: the popup's corner plus `--transform-origin`.
    List<double> origin(web.HTMLElement popup) {
      final box = popup.getBoundingClientRect();
      final parts = popup.style
          .getPropertyValue('--transform-origin')
          .split(' ')
          .map((part) => double.parse(part.replaceFirst('px', '')))
          .toList();
      return [box.left + parts[0], box.top + parts[1]];
    }

    test("a popup grows out of its anchor's edge, across its side offset, on "
        'every side', () {
      const anchor = (x: 300.0, y: 300.0, width: 80.0, height: 30.0);
      const viewport = (x: 0.0, y: 0.0, width: 800.0, height: 700.0);
      final edges = <PopupSide, List<double> Function(double)>{
        PopupSide.top: (along) => [300 + 80 * along, 300],
        PopupSide.right: (along) => [380, 300 + 30 * along],
        PopupSide.bottom: (along) => [300 + 80 * along, 330],
        PopupSide.left: (along) => [300, 300 + 30 * along],
      };
      const alignments = {
        PopupAlign.start: 0.0,
        PopupAlign.center: .5,
        PopupAlign.end: 1.0,
      };
      for (final MapEntry(key: side, value: edge) in edges.entries) {
        for (final MapEntry(key: align, value: along) in alignments.entries) {
          final popup = _popup('width:40px;height:20px');
          positionPopup(
            popup,
            anchor,
            side: side,
            align: align,
            gap: 10,
            rtl: false,
            viewport: viewport,
          );
          expect(origin(popup), edge(along), reason: '$side $align');
          popup.parentElement!.remove();
        }
      }
    });

    test('a popup inside its anchor grows from its own edge', () {
      const viewport = (x: 0.0, y: 0.0, width: 400.0, height: 300.0);
      const anchor = (x: 0.0, y: 0.0, width: 400.0, height: 300.0);
      final popup = _popup('width:100px;height:50px');
      positionPopup(
        popup,
        anchor,
        side: PopupSide.bottom,
        align: PopupAlign.start,
        gap: 10,
        rtl: false,
        viewport: viewport,
      );
      expect(popup.hasAttribute('data-inside'), isTrue);
      // Its top edge, not the anchor's bottom edge 300px below.
      expect(origin(popup)[1], popup.getBoundingClientRect().top);
    });
  });

  // Ports of the upstream position spec cases for a popup whose content
  // grows past the room it was given while open.
  group('position: outgrowing its room', () {
    // 58px of room below the anchor and 588px above.
    const viewport = (x: 0.0, y: 0.0, width: 800.0, height: 700.0);
    const anchor = (x: 300.0, y: 600.0, width: 100.0, height: 30.0);
    String rows(int count) => '<div style="height:28px"></div>' * count;
    web.HTMLElement nearBottom(String style, String content) =>
        _add(
              '<div id="grow-popup" style="position:fixed;left:0;top:0;margin:0;'
              'box-sizing:border-box;width:200px;overflow-y:auto;padding:0;border:0;'
              '$style">$content</div>',
            ).querySelector('#grow-popup')!
            as web.HTMLElement;
    ({String? side, double height}) place(
      web.HTMLElement popup, {
      AnchorBox at = anchor,
    }) {
      positionPopup(
        popup,
        at,
        side: PopupSide.bottom,
        align: PopupAlign.start,
        gap: 4,
        padding: 8,
        rtl: false,
        viewport: viewport,
      );
      return (
        side: popup.getAttribute('data-side'),
        height: popup.getBoundingClientRect().height,
      );
    }

    test(
      'a popup that outgrows the room it was given flips as it would open',
      () {
        const style = 'max-height:var(--available-height)';
        final popup = nearBottom(style, rows(1));
        expect(place(popup), (side: 'bottom', height: 28));
        popup.insertAdjacentHTML('beforeend', rows(9).toJS);
        place(popup);
        final grown = place(popup);
        expect(grown, (side: 'top', height: 280));
        expect(popup.getBoundingClientRect().bottom, closeTo(596, 1));
        // The same as a popup that opens with that content.
        popup.parentElement!.remove();
        expect(place(nearBottom(style, rows(10))), grown);
      },
    );

    test(
      'a popup that exactly fills the room it was given flips when it grows',
      () {
        final popup = nearBottom(
          'max-height:var(--available-height)',
          '<div style="height:58px"></div>',
        );
        expect(place(popup), (side: 'bottom', height: 58));
        popup.insertAdjacentHTML('beforeend', rows(5).toJS);
        place(popup);
        expect(place(popup), (side: 'top', height: 198));
      },
    );

    test('a popup capped by its own styles to the room below stays below', () {
      final popup = nearBottom(
        'max-height:min(var(--available-height), 58px)',
        rows(10),
      );
      // Placed as it opens: the first pass writes the room its cap reads.
      place(popup);
      expect(place(popup), (side: 'bottom', height: 58));
      var flips = 0;
      String? last;
      for (var frame = 0; frame < 30; frame++) {
        final placed = place(
          popup,
          at: (x: 300, y: 600 - (frame % 2) * .4, width: 100, height: 30),
        );
        if (last != null && placed.side != last) flips++;
        last = placed.side;
      }
      expect(flips, 0);
      expect(place(popup), (side: 'bottom', height: 58));
    });

    testClient('an open popover flips as its capped content grows', (
      tester,
    ) async {
      _css(
        '#grow-trigger{position:fixed;left:100px;bottom:60px}'
        '#grow{max-height:var(--available-height);overflow-y:auto;'
        'box-sizing:border-box;padding:0;border:0}',
      );
      final c = PopoverController<void, void>();
      tester.pumpComponent(
        SdkPopover<void, void>(
          id: 'grow',
          label: 'Rows',
          trigger: 'Rows',
          controller: c,
          content: (_) => div(id: 'grow-rows', [
            div(attributes: {'style': 'height:28px'}, []),
          ]),
        ),
      );
      c.open();
      for (var i = 0; i < 4; i++) {
        await pumpEventQueue();
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      final panel = web.document.getElementById('grow')!;
      expect(panel.getAttribute('data-side'), 'bottom');
      web.document
          .getElementById('grow-rows')!
          .insertAdjacentHTML('beforeend', rows(12).toJS);
      for (var i = 0; i < 6; i++) {
        await pumpEventQueue();
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      expect(panel.getAttribute('data-side'), 'top');
      final trigger = web.document.getElementById('grow-trigger')!;
      expect(
        panel.getBoundingClientRect().bottom,
        lessThanOrEqualTo(trigger.getBoundingClientRect().top),
      );
    });
  });

  // Ports of the upstream popover and tooltip specs "a class that sets
  // display doesn't show the popup again as its exit animation ends".
  group('exit out of the top layer', () {
    for (final tooltip in [false, true]) {
      final kind = tooltip ? 'tooltip' : 'popover';
      testClient(
        "a class that sets display doesn't show the $kind again as its exit animation ends",
        (tester) async {
          _css(
            '@keyframes fade-out { to { opacity: 0 } } '
            '#shown-out { display: flex } '
            '#shown-out[data-ending-style], #shown-out[data-closed] '
            '{ animation: fade-out 200ms }',
          );
          // Each popup that still shows once the code that took it out of the
          // top layer has run, where the next frame paints it.
          final shown = <String>[];
          final proto = globalContext
              .getProperty<JSObject>('HTMLElement'.toJS)
              .getProperty<JSObject>('prototype'.toJS);
          final hide = proto.getProperty<JSFunction>('hidePopover'.toJS);
          proto.setProperty(
            'hidePopover'.toJS,
            ((web.HTMLElement self) {
              hide.callAsFunction(self);
              scheduleMicrotask(() {
                if (!self.matches(':popover-open') &&
                    self.checkVisibility(
                      web.CheckVisibilityOptions(opacityProperty: true),
                    )) {
                  shown.add(self.id);
                }
              });
            }).toJSCaptureThis,
          );
          addTearDown(() => proto.setProperty('hidePopover'.toJS, hide));
          final Component popup;
          final void Function() open, close;
          if (tooltip) {
            final c = TooltipController<void>(delay: Duration.zero);
            popup = SdkTooltip<void>(
              id: 'shown-out',
              trigger: 'Save',
              message: 'Save the file',
              controller: c,
            );
            open = () => c.open();
            close = () => c.close();
          } else {
            final c = PopoverController<void, void>();
            popup = SdkPopover<void, void>(
              id: 'shown-out',
              label: 'Details',
              trigger: 'Details',
              controller: c,
              content: (_) => span([.text('Body')]),
            );
            open = () => c.open();
            close = () => c.close();
          }
          tester.pumpComponent(popup);
          open();
          for (var i = 0; i < 3; i++) {
            await pumpEventQueue();
            await Future<void>.delayed(const Duration(milliseconds: 16));
          }
          final panel = web.document.getElementById('shown-out')!;
          expect(panel.matches(':popover-open'), isTrue);
          close();
          for (var i = 0; i < 30; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 16));
          }
          final now = web.document.getElementById('shown-out');
          expect(now == null || !now.checkVisibility(), isTrue);
          expect(shown, isEmpty);
        },
      );
    }
  });

  // Ports of the upstream popover spec cases for a removed trigger and a
  // reopen during the exit.
  testClient('an open popover stays where it was when its trigger is removed', (
    tester,
  ) async {
    final c = PopoverController<void, void>();
    tester.pumpComponent(
      div(
        attributes: {'style': 'padding:120px 0 0 90px'},
        [
          SdkPopover<void, void>(
            id: 'p',
            label: 'Options',
            trigger: 'Open',
            controller: c,
            content: (_) => span([.text('Body')]),
          ),
        ],
      ),
    );
    c.open();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final panel = web.document.getElementById('p')!;
    final before = panel.getBoundingClientRect();
    expect(before.top, greaterThan(100));
    web.document.getElementById('p-trigger')!.remove();
    web.window.dispatchEvent(web.Event('resize'));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final after = panel.getBoundingClientRect();
    expect((after.left, after.top), (before.left, before.top));
  });

  testClient('a popover reopened while it transitions out eases back', (
    tester,
  ) async {
    _css('''
#p { transition: opacity 2s linear }
#p[data-closed] { opacity: 0 }
''');
    final c = PopoverController<void, void>();
    tester.pumpComponent(
      SdkPopover<void, void>(
        id: 'p',
        label: 'Options',
        trigger: 'Open',
        controller: c,
        content: (_) => span([.text('Body')]),
      ),
    );
    c.open();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final panel = web.document.getElementById('p')!;
    for (final motion in panel.getAnimations().toDart) {
      motion.finish();
    }
    double opacity() =>
        double.parse(web.window.getComputedStyle(panel).opacity);
    expect(opacity(), 1);
    c.close();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    _transitions(panel, 'opacity').single.currentTime = 1000.toJS;
    final before = opacity();
    expect(before, closeTo(.5, .1));
    c.open();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(opacity(), inInclusiveRange(before - .05, before + .3));
    expect(_transitions(panel, 'opacity'), hasLength(1));
  });
}
