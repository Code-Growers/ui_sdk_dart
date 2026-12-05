@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:jaspr/dom.dart';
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
}
