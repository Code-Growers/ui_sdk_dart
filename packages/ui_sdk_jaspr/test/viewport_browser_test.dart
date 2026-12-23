@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

import 'viewport_fixture.dart';

@JS('Object.defineProperty')
external JSObject _define(
  JSObject object,
  JSString property,
  JSObject descriptor,
);

void _property(JSObject object, String property, Object? value) {
  _define(
    object,
    property.toJS,
    {'configurable': true, 'value': value}.jsify()! as JSObject,
  );
}

void main() {
  late web.HTMLIFrameElement frame;
  late web.Window view;
  late web.Document doc;
  late web.HTMLElement host;
  setUp(() {
    frame = web.HTMLIFrameElement();
    web.document.body!.appendChild(frame);
    view = frame.contentWindow!;
    doc = frame.contentDocument!;
    host = doc.createElement('div') as web.HTMLElement;
    doc.body!.appendChild(host);
    emulateTouch(view);
    _property(view, 'innerHeight', 800);
  });
  tearDown(() => frame.remove());

  void size({
    num height = 800,
    num width = 400,
    num top = 0,
    num left = 0,
    num scale = 1,
    String event = 'resize',
  }) {
    final visual = view.visualViewport!;
    for (final entry in {
      'height': height,
      'width': width,
      'offsetTop': top,
      'offsetLeft': left,
      'scale': scale,
    }.entries) {
      _property(visual, entry.key, entry.value);
    }
    visual.dispatchEvent(web.Event(event));
  }

  test('tracks panned and resized keyboards, shares the focused baseline and cleans up', () {
    size();
    final changes = <ViewportState>[];
    final stop = bindViewport(host, onChange: changes.add);
    addTearDown(stop);
    expect(changes.single.height, 800);
    expect(changes.single.safeArea, (top: 0, right: 0, bottom: 0, left: 0));
    final input = doc.createElement('input') as web.HTMLElement;
    host.appendChild(input);
    input.focus();
    size(height: 500, top: 24, left: 6);
    final open = changes.last;
    expect(
      (open.keyboard, open.keyboardInset, open.offsetTop, open.offsetLeft),
      (300, 276, 24, 6),
    );
    expect(host.hasAttribute('data-keyboard'), isTrue);
    expect(host.style.getPropertyValue('--keyboard-inset'), '276px');
    final count = changes.length;
    size(height: 500, top: 24, left: 6, event: 'scroll');
    expect(changes, hasLength(count));
    final peer = doc.createElement('aside') as web.HTMLElement;
    host.appendChild(peer);
    final second = <ViewportState>[];
    final leave = bindViewport(peer, onChange: second.add);
    addTearDown(leave);
    expect(second.single, open);
    // Some mobile browsers resize the layout viewport along with the keyboard.
    _property(view, 'innerHeight', 500);
    size(height: 500);
    expect((second.last.keyboard, second.last.keyboardInset), (300, 0));
    stop();
    expect(host.hasAttribute('data-keyboard'), isFalse);
    expect(host.style.getPropertyValue('--visual-viewport-height'), isEmpty);
    size(height: 420);
    expect(second.last.keyboard, 380);
    expect(changes.last.keyboard, 300);
    expect(peer.style.getPropertyValue('--visual-viewport-height'), '420px');
    leave();
    expect(doc.querySelectorAll('[aria-hidden=true]').length, 0);
  });

  test('a shorter window is no keyboard without a touch screen', () {
    // The page's own window, on a computer without a touch screen.
    if (web.window.matchMedia('(any-pointer: coarse)').matches) return;
    final measure = overrideVisualViewport();
    final box = web.document.createElement('div') as web.HTMLElement;
    final field = web.document.createElement('input') as web.HTMLElement;
    box.appendChild(field);
    web.document.body!.appendChild(box);
    addTearDown(() => box.remove());
    final changes = <ViewportState>[];
    addTearDown(bindViewport(box, onChange: changes.add));
    field.focus();
    measure(120, 0, scale: 2);
    expect(changes.last.keyboard, 0);
    expect(box.hasAttribute('data-keyboard'), isFalse);
  });

  test('distinguishes pinch zoom from page zoom and follows a field in a shadow root', () {
    size(scale: 1.25);
    final changes = <ViewportState>[];
    addTearDown(bindViewport(host, onChange: changes.add));
    size(height: 400, width: 250, scale: 2);
    expect((changes.last.keyboard, changes.last.keyboardInset), (0, 0));
    size(scale: 1.25);
    final shadow = host.attachShadow(web.ShadowRootInit(mode: 'open'));
    final field = doc.createElement('textarea') as web.HTMLElement;
    shadow.appendChild(field);
    field.focus();
    size(height: 550, scale: 1.25);
    expect((changes.last.keyboard, changes.last.keyboardInset), (250, 250));
    // Rotate while typing. The new width gets its own layout-height baseline.
    _property(view, 'innerHeight', 500);
    size(width: 700, height: 350, scale: 1.25);
    expect((changes.last.keyboard, changes.last.keyboardInset), (150, 150));
    field.blur();
    size(width: 700, height: 500, scale: 1.25);
    expect(host.hasAttribute('data-keyboard'), isFalse);
  });

  test('keyboard avoidance lifts only covered elements and restores the authored translate', () async {
    size();
    host.style.cssText = 'position:fixed;top:650px;height:100px;width:40px;translate:-50% calc(-50% + 10px) 2px';
    final own = host.style.getPropertyValue('translate');
    final field = doc.createElement('input') as web.HTMLElement;
    doc.body!.appendChild(field);
    final stop = bindAvoidKeyboard(host);
    addTearDown(stop);
    expect(host.getBoundingClientRect().bottom, closeTo(710, .1));
    field.focus();
    size(height: 500);
    expect(host.hasAttribute('data-keyboard'), isTrue);
    expect(host.getBoundingClientRect().bottom, closeTo(500, .1));
    expect(host.style.getPropertyValue('translate'), contains('-50%'));
    expect(host.style.getPropertyValue('translate'), endsWith('2px'));
    size(height: 500, top: 50, event: 'scroll');
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(host.getBoundingClientRect().bottom, closeTo(550, .1));
    // A scroll event inside a container doesn't bubble.
    host.style.top = '870px';
    doc.body!.dispatchEvent(web.Event('scroll'));
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(host.style.getPropertyValue('translate'), own);
    host.style.top = '650px';
    doc.body!.dispatchEvent(web.Event('scroll'));
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(host.getBoundingClientRect().bottom, closeTo(550, .1));
    stop();
    expect(host.style.getPropertyValue('translate'), own);
    expect(doc.querySelector('[data-viewport-origin]'), isNull);
    expect(host.hasAttribute('data-keyboard'), isFalse);
    size(height: 420);
    expect(host.getBoundingClientRect().bottom, closeTo(710, .1));
  });

  test('falls back to the window when the visual viewport is unavailable', () {
    _property(view, 'visualViewport', null);
    final states = <ViewportState>[];
    addTearDown(bindViewport(host, onChange: states.add));
    expect((states.single.height, states.single.scale), (800, 1));
    expect(
      host.style.getPropertyValue('--visual-viewport-width'),
      '${view.innerWidth}px',
    );
    _property(view, 'innerHeight', 650);
    view.dispatchEvent(web.Event('resize'));
    expect(states.last.height, 650);
  });
}
