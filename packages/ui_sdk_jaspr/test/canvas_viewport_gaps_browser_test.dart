@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show StatefulBuilder;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'focus_fixture.dart';

/// Ports of the pinned upstream canvas-blocks.test.ts `createViewport
/// bindFindable` cases the Jaspr canvas viewport carries out.

const _rest = 100000;

Future<void> _frame() {
  final next = Completer<void>();
  web.window.requestAnimationFrame(((num _) => next.complete()).toJS);
  return next.future;
}

void _scrollTo(web.HTMLElement el, num left, num top) {
  el.scrollLeft = left;
  el.scrollTop = top;
  el.dispatchEvent(web.Event('scroll'));
}

String _transform(web.HTMLElement pane) =>
    (pane.querySelector('[data-slot=canvas-world]')! as web.HTMLElement)
        .style
        .transform
        .replaceAll(' ', '')
        // Firefox leaves out a translate's y when it's 0.
        .replaceAllMapped(
          RegExp(r'translate\(([^,)]+)\)'),
          (m) => 'translate(${m[1]},0px)',
        );

web.HTMLElement _pane() =>
    web.document.getElementById('find-canvas')! as web.HTMLElement;

Future<void> _until(bool Function() done) async {
  for (var i = 0; !done() && i < 100; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late web.HTMLStyleElement css;
  setUp(() {
    css = web.document.createElement('style') as web.HTMLStyleElement;
    css.textContent = '#find-canvas { width:240px; height:120px; }';
    web.document.head!.appendChild(css);
  });
  tearDown(() => css.remove());

  testClient(
    'reports a pan as find-in-page, or as focus-in when focus moved into the pane',
    (tester) async {
      final seen = <ViewportReason>[];
      final c = CanvasViewportController(
        onChange: (event) => seen.add(event.reason),
      );
      tester.pumpComponent(
        SdkCanvasViewport(
          id: 'find-canvas',
          label: 'Board',
          findable: true,
          controller: c,
          child: button(id: 'node', [.text('Node')]),
        ),
      );
      await pumpEventQueue();
      final pane = _pane();
      await _until(() => pane.scrollTop == _rest);
      _scrollTo(pane, _rest - 500, _rest);
      expect(seen, [ViewportReason.findInPage]);
      expect((c.view.x, c.view.y, c.view.zoom), (500, 0, 1));
      focusOn(web.document.getElementById('node')! as web.HTMLElement);
      _scrollTo(pane, _rest + 200, _rest);
      expect(seen, [ViewportReason.findInPage, ViewportReason.focusIn]);
      await _frame();
      _scrollTo(pane, _rest, _rest + 300);
      expect(seen, [
        ViewportReason.findInPage,
        ViewportReason.focusIn,
        ViewportReason.findInPage,
      ]);
    },
  );

  testClient(
    "a pane bound while hidden rests once it shows, and a lost rest doesn't pan",
    (tester) async {
      final c = CanvasViewportController();
      tester.pumpComponent(
        div(
          id: 'closed-tab',
          attributes: {'style': 'display:none'},
          [
            SdkCanvasViewport(
              id: 'find-canvas',
              label: 'Board',
              findable: true,
              controller: c,
              child: div([]),
            ),
          ],
        ),
      );
      await pumpEventQueue();
      await _frame();
      final pane = _pane();
      expect([pane.scrollLeft, pane.scrollTop], [0, 0]);
      // While it can't scroll, the world isn't offset, so nothing is lost if
      // it shows without a resize.
      expect(_transform(pane), contains('translate(0px,0px)'));
      (web.document.getElementById('closed-tab')! as web.HTMLElement).style
          .removeProperty('display');
      await _until(() => pane.scrollTop == _rest);
      expect([pane.scrollLeft, pane.scrollTop], [_rest, _rest]);
      expect(_transform(pane), contains('translate(${_rest}px,${_rest}px)'));
      // Hidden and shown again, the browser forgot the scroll; a scroll
      // event then finds it at the origin.
      _scrollTo(pane, 0, 0);
      expect((c.view.x, c.view.y, c.view.zoom), (0, 0, 1));
      expect([pane.scrollLeft, pane.scrollTop], [_rest, _rest]);
    },
  );

  testClient('unbinding before the next frame leaves the pane unbound', (
    tester,
  ) async {
    final c = CanvasViewportController();
    late void Function() unbind;
    var findable = true;
    tester.pumpComponent(
      StatefulBuilder(
        builder: (_, setState) {
          unbind = () => setState(() => findable = false);
          return SdkCanvasViewport(
            id: 'find-canvas',
            label: 'Board',
            findable: findable,
            controller: c,
            child: div([]),
          );
        },
      ),
    );
    await pumpEventQueue();
    final pane = _pane();
    await _until(() => pane.scrollTop == _rest);
    _scrollTo(pane, _rest + 300, _rest);
    unbind();
    await pumpEventQueue();
    await _frame();
    expect(pane.querySelector('[aria-hidden="true"]'), isNull);
    expect([pane.scrollLeft, pane.scrollTop], [0, 0]);
    expect(_transform(pane), contains('translate(-300px,0px)'));
  });

  testClient(
    'a scroll clamped because the spacer went missing puts it back without panning',
    (tester) async {
      final c = CanvasViewportController();
      tester.pumpComponent(
        SdkCanvasViewport(
          id: 'find-canvas',
          label: 'Board',
          findable: true,
          controller: c,
          child: div([]),
        ),
      );
      await pumpEventQueue();
      final pane = _pane();
      await _until(() => pane.scrollTop == _rest);
      // Like a script taking the surface's spacer out.
      pane.querySelector('[aria-hidden="true"]')!.remove();
      _scrollTo(pane, 0, 0);
      expect((c.view.x, c.view.y, c.view.zoom), (0, 0, 1));
      expect(pane.querySelector(':scope > [aria-hidden="true"]'), isNotNull);
      expect([pane.scrollLeft, pane.scrollTop], [_rest, _rest]);
    },
  );
}
