@TestOn('browser')
library;

// Ports of upstream viewport.test.ts. Each test runs in an iframe whose
// window, visual viewport and boxes a script fakes, as the upstream tests fake
// jsdom's. `trackKeyboard` is the popups' PopupKeyboardViewport here, which
// follows the page's own window.
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/src/viewport.dart';
import 'package:universal_web/web.dart' as web;

import 'viewport_fixture.dart';

@JS('Object.defineProperty')
external JSObject _define(
  JSObject object,
  JSString property,
  JSObject descriptor,
);
@JS('Reflect.deleteProperty')
external bool _remove(JSObject object, JSString property);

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
  void run(String script) =>
      (view as JSObject).callMethod('eval'.toJS, script.toJS);
  setUp(() {
    frame = web.HTMLIFrameElement();
    web.document.body!.appendChild(frame);
    view = frame.contentWindow!;
    doc = frame.contentDocument!;
    emulateTouch(view);
    _property(view, 'innerHeight', 800);
    // Spies and fakes, written in the frame's own script.
    run('''
      window.calls = { styles: 0, frames: 0, height: 0, writes: 0 };
      const styles = window.getComputedStyle.bind(window);
      window.getComputedStyle = (el) => {
        calls.styles++;
        const fake = window.fakeStyle && window.fakeStyle(el);
        return fake || styles(el);
      };
      window.box = (el, top, bottom) => {
        el.getBoundingClientRect = () => ({
          top, bottom, left: 0, right: 400, width: 400, height: bottom - top,
        });
      };
      window.syncFrames = () => {
        window.requestAnimationFrame = (callback) => {
          calls.frames++;
          callback(0);
          return 1;
        };
        window.cancelAnimationFrame = () => {};
      };
      window.countHeight = () => {
        const visual = window.visualViewport;
        let height = visual.height;
        Object.defineProperty(visual, 'height', {
          configurable: true,
          get: () => { calls.height++; return height; },
          set: (value) => { height = value; },
        });
      };
      window.countWrites = (el) => {
        const set = el.style.setProperty.bind(el.style);
        el.style.setProperty = (...args) => { calls.writes++; set(...args); };
      };
    ''');
  });
  tearDown(() => frame.remove());

  void move({
    num height = 800,
    num width = 400,
    num top = 0,
    num layoutHeight = 800,
    String event = 'resize',
  }) {
    _property(view, 'innerHeight', layoutHeight);
    final visual = view.visualViewport!;
    _property(visual, 'height', height);
    _property(visual, 'width', width);
    _property(visual, 'offsetTop', top);
    _property(visual, 'offsetLeft', 0);
    _property(visual, 'scale', 1);
    visual.dispatchEvent(web.Event(event));
  }

  int calls(String key) =>
      ((view as JSObject)['calls']! as JSObject)[key]!.dartify()! as int;

  web.HTMLElement element([String tag = 'div']) {
    final el = doc.createElement(tag) as web.HTMLElement;
    doc.body!.appendChild(el);
    return el;
  }

  void box(web.HTMLElement el, num top, num bottom) =>
      (view as JSObject).callMethod('box'.toJS, el, top.toJS, bottom.toJS);

  // The keyboard opens for a focused field.
  void type() => element('input').focus();

  // Focus moving between buttons, which open no keyboard.
  void tabThroughButtons(int count) {
    for (var i = 0; i < count; i++) {
      element('button').focus();
    }
  }

  group('bindViewport', () {
    test('reads the safe areas from env() through a hidden element', () {
      move();
      // A page can't set env(), so the probe's style is found by what it is.
      run('''
        window.fakeStyle = (el) =>
          el.getAttribute('aria-hidden') === 'true' &&
          el.style.position === 'fixed'
            ? { paddingTop: '47px', paddingRight: '0px',
                paddingBottom: '34px', paddingLeft: '0px' }
            : null;
      ''');
      final changes = <ViewportState>[];
      addTearDown(bindViewport(element(), onChange: changes.add));
      expect(changes.first.safeArea, (top: 47, right: 0, bottom: 34, left: 0));
    });

    test('reads the safe areas again on a resize, not on a focus change', () {
      move();
      final host = element();
      final before = calls('styles');
      addTearDown(bindViewport(host));
      expect(calls('styles') - before, 1);
      tabThroughButtons(20);
      expect(calls('styles') - before, 1);
      move(width: 800, height: 400, layoutHeight: 400);
      expect(calls('styles') - before, 2);
    });

    test('writes nothing on a focus change that changes nothing', () {
      move();
      final root = element();
      final changes = <ViewportState>[];
      addTearDown(bindViewport(root, onChange: changes.add));
      (view as JSObject).callMethod('countWrites'.toJS, root);
      tabThroughButtons(20);
      expect(calls('writes'), 0);
      expect(changes, hasLength(1));
      expect(root.style.getPropertyValue('--visual-viewport-height'), '800px');
    });
  });

  group('bindAvoidKeyboard', () {
    test("measures iOS's boxes, which start at the panned visual viewport, from the layout viewport", () {
      move();
      // iOS reports a fixed element at the top as far above the screen as
      // the page is panned.
      run('''
          const rect = HTMLElement.prototype.getBoundingClientRect;
          HTMLElement.prototype.getBoundingClientRect = function () {
            if (!this.hasAttribute('data-viewport-origin')) return rect.call(this);
            const top = -window.visualViewport.offsetTop;
            return { top, bottom: top, left: 0, right: 0, width: 0, height: 0 };
          };
        ''');
      final pill = element();
      // 603 to 630 on the page, which iOS reports 100 higher while panned by 100.
      box(pill, 503, 530);
      final stop = bindAvoidKeyboard(pill);
      type();
      move(height: 500, top: 100);
      expect(pill.style.getPropertyValue('translate'), '0px -30px');
      stop();
      expect(doc.querySelector('[data-viewport-origin]'), isNull);
    });

    test("measures again when a container around it scrolls, whose scroll doesn't bubble", () {
      move();
      run('syncFrames()');
      final container = element(), composer = element();
      container.appendChild(composer);
      box(composer, 440, 500);
      final stop = bindAvoidKeyboard(composer);
      type();
      move(height: 500);
      expect(composer.style.getPropertyValue('translate'), '');
      // The container scrolls the composer down, under the keyboard.
      box(composer, 540, 600);
      container.dispatchEvent(web.Event('scroll'));
      expect(composer.style.getPropertyValue('translate'), '0px -100px');
      stop();
    });

    test("doesn't measure on scroll while the keyboard is closed", () {
      move();
      run('syncFrames()');
      final bar = element();
      box(bar, 740, 800);
      final stop = bindAvoidKeyboard(bar);
      view.dispatchEvent(web.Event('scroll'));
      expect(calls('frames'), 0);
      type();
      move(height: 500);
      view.dispatchEvent(web.Event('scroll'));
      expect(calls('frames'), 1);
      stop();
    });

    test(
      "doesn't measure itself on a focus change while the keyboard is closed",
      () {
        move();
        final bar = element();
        run('''
          window.measured = 0;
          window.measureBar = (el) => {
            el.getBoundingClientRect = () => {
              window.measured++;
              return { top: 740, bottom: 800, left: 0, right: 400, width: 400, height: 60 };
            };
          };
        ''');
        (view as JSObject).callMethod('measureBar'.toJS, bar);
        addTearDown(bindAvoidKeyboard(bar));
        final styles = calls('styles');
        tabThroughButtons(20);
        expect((view as JSObject)['measured']!.dartify(), 0);
        expect(calls('styles'), styles);
        expect(bar.hasAttribute('data-keyboard'), false);
      },
    );
  });

  group('the shared viewport', () {
    test(
      'measures the visual viewport once per event for everything following it',
      () {
        move();
        addTearDown(bindViewport(element()));
        addTearDown(bindAvoidKeyboard(element()));
        addTearDown(bindAvoidKeyboard(element()));
        run('countHeight()');
        view.visualViewport!.dispatchEvent(web.Event('scroll'));
        expect(calls('height'), 1);
      },
    );
  });

  // The popups' keyboard tracking follows the page's own window.
  group('trackKeyboard', () {
    late web.VisualViewport visual;
    late int layout;
    setUp(() {
      visual = web.window.visualViewport!;
      layout = web.window.innerHeight;
    });
    tearDown(() {
      for (final key in ['width', 'height', 'offsetTop', 'scale']) {
        _remove(visual, key.toJS);
      }
      // The window's own innerHeight can't be deleted back to the browser's.
      _property(web.window, 'innerHeight', layout);
      visual.dispatchEvent(web.Event('resize'));
    });
    void cover(int covered) {
      _property(visual, 'height', layout - covered);
      _property(visual, 'offsetTop', 0);
      _property(visual, 'scale', 1);
      visual.dispatchEvent(web.Event('resize'));
    }

    test("writes the covered part and the visual viewport's height on each element", () {
      cover(0);
      final dialog = PopupKeyboardViewport(() {}),
          region = PopupKeyboardViewport(() {});
      dialog.update(true);
      region.update(true);
      cover(300);
      for (final tracked in [dialog, region]) {
        expect(
          tracked.css,
          '--keyboard-inset:300px;'
          '--visual-viewport-width:${visual.width.round()}px;'
          '--visual-viewport-height:${layout - 300}px;'
          '--visual-viewport-top:0px;',
        );
        expect(tracked.covered, true);
      }
      dialog.dispose();
      cover(0);
      expect(dialog.css, '');
      expect(region.inset, 0);
      expect(region.covered, false);
      region.dispose();
    });

    // Port of upstream viewport.test.ts "writes the visual viewport's width
    // and top on a pinch-zoomed page until the cleanup".
    test("writes the visual viewport's width and top on a pinch-zoomed page until the cleanup", () {
      cover(0);
      final tracked = PopupKeyboardViewport(() {})..update(true);
      _property(visual, 'width', 200);
      _property(visual, 'height', 400);
      _property(visual, 'offsetTop', 300);
      _property(visual, 'scale', 2);
      visual.dispatchEvent(web.Event('resize'));
      String? read(String name) =>
          RegExp('--visual-viewport-$name:([^;]*);')
              .firstMatch(tracked.css)
              ?.group(1);
      expect(
        [
          for (final name in ['width', 'height', 'top']) read(name),
        ],
        ['200px', '400px', '300px'],
      );
      tracked.dispose();
      expect(tracked.css, '');
      _remove(visual, 'width'.toJS);
    });

    test(
      'measures again when the early read saw a covered strip with no keyboard',
      () {
        cover(0);
        // A controlled open read the page while a side sheet in its flow
        // made it taller.
        _property(web.window, 'innerHeight', layout + 109);
        measureOpeningViewport(web.window);
        _property(web.window, 'innerHeight', layout);
        final sheet = PopupKeyboardViewport(() {});
        addTearDown(sheet.dispose);
        sheet.update(true);
        expect(sheet.inset, 0);
      },
    );
  });
}
