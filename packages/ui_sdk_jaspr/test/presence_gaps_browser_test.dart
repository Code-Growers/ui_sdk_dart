@TestOn('browser')
library;

import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';

import 'dart:js_interop_unsafe';

import 'package:universal_web/web.dart' as web;

/// Ports of the pinned upstream building-blocks.test.ts `animateOut` cases.

Future<void> _frames(int count) async {
  for (var i = 0; i < count; i++) {
    final next = Completer<void>();
    web.window.requestAnimationFrame(((num _) => next.complete()).toJS);
    await next.future;
  }
}

void main() {
  late web.HTMLElement el;
  late web.HTMLStyleElement css;
  setUp(() {
    el = web.HTMLDivElement()..id = 'exit-example';
    css = web.HTMLStyleElement();
    web.document.head!.append(css);
    web.document.body!.append(el);
  });
  tearDown(() {
    el.remove();
    css.remove();
  });

  // An exit animation that runs as the ending style lands.
  void animating() {
    css.textContent =
        '@keyframes leave {from{opacity:1}to{opacity:0}} '
        '#exit-example[data-ending-style]{animation:leave 5s linear}';
  }

  test(
    'an exited element keeps its ending style until the framework unmounts it',
    () async {
      animating();
      final exitingAtUnmount = <bool>[];
      final unmounted = Completer<void>();
      animateOut(el, () {
        scheduleMicrotask(() {
          exitingAtUnmount.add(
            el.hasAttribute('data-ending-style') && el.hasAttribute('inert'),
          );
          el.remove();
          unmounted.complete();
        });
      });
      el.getAnimations().toDart.single.finish();
      await unmounted.future;
      await _frames(1);
      expect(exitingAtUnmount, [true]);
    },
  );

  test(
    'an element still mounted after its exit loses its ending style and inert',
    () async {
      animating();
      final exitingAtDone = <bool>[];
      final done = Completer<void>();
      animateOut(el, () {
        exitingAtDone.add(el.hasAttribute('data-ending-style'));
        done.complete();
      });
      el.getAnimations().toDart.single.finish();
      await done.future;
      await _frames(3);
      expect(exitingAtDone, [true]);
      expect(el.hasAttribute('data-ending-style'), false);
      expect(el.hasAttribute('inert'), false);
    },
  );

  test("a scroll-driven animation inside doesn't hold the exit", () async {
    css.textContent =
        '@keyframes reveal {from{opacity:0}to{opacity:1}} '
        '#exit-example span{animation:reveal 100s linear;'
        'animation-timeline:scroll(root)}';
    final child = web.HTMLSpanElement()..textContent = 'Scrolling';
    el.append(child);
    final scrolling = child.getAnimations().toDart;
    expect(scrolling, hasLength(1));
    // A scroll timeline has a source, a document timeline doesn't.
    expect((scrolling.single.timeline! as JSObject).has('source'), isTrue);
    var done = 0;
    animateOut(el, () => done++);
    for (var i = 0; done == 0 && i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(done, 1);
  });

  test("an animation already running inside doesn't hold the exit", () async {
    css.textContent =
        '@keyframes progress {from{opacity:0}to{opacity:1}} '
        '#exit-example span{animation:progress 20s linear}';
    final child = web.HTMLSpanElement();
    el.append(child);
    final running = child.getAnimations().toDart.single;
    await running.ready.toDart;
    await _frames(2);
    var done = 0;
    animateOut(el, () => done++);
    expect(done, 1);
    expect(running.playState, 'running');
  });

  test('a script animation the close starts with its start time set to now holds the exit', () async {
    await _frames(1);
    final settling = el.animate(
      [
            {'opacity': 1},
            {'opacity': 0},
          ].jsify()!
          as JSArray<JSObject>,
      20000.toJS,
    );
    settling.startTime = settling.timeline!.currentTime;
    var done = 0;
    final stop = animateOut(el, () => done++);
    await _frames(1);
    expect(done, 0);
    settling.finish();
    for (var i = 0; done == 0 && i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(done, 1);
    stop();
  });

  test("a paused animation inside doesn't hold the exit", () async {
    css.textContent =
        '@keyframes countdown {to{opacity:.5}} '
        '#exit-example span{animation:countdown 20s linear paused}';
    final child = web.HTMLSpanElement();
    el.append(child);
    final paused = child.getAnimations().toDart.single;
    expect(paused.playState, 'paused');
    var done = 0;
    animateOut(el, () => done++);
    for (var i = 0; done == 0 && i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(done, 1);
  });

  // Port of the building-blocks.test.ts `animateIn` case: an enter reads its
  // animations a frame late, so one already playing still holds it.
  test('an enter animation already playing when the starting style ends holds done until it finishes', () async {
    css.textContent =
        '@keyframes enter {from{opacity:0}to{opacity:1}} '
        '#exit-example{animation:enter 20s linear}';
    final playing = el.getAnimations().toDart.single;
    var done = 0;
    final stop = animateIn(el, () => done++);
    await _frames(2);
    await Future<void>.delayed(Duration.zero);
    expect(done, 0);
    playing.finish();
    for (var i = 0; done == 0 && i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(done, 1);
    stop();
  });
}
