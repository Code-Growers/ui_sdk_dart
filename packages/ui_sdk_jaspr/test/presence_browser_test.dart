@TestOn('browser')
library;

import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

Future<void> frame() {
  final next = Completer<void>();
  web.window.requestAnimationFrame(((num _) => next.complete()).toJS);
  return next.future;
}

void main() {
  late web.HTMLElement el;
  late web.HTMLStyleElement css;
  setUp(() {
    el = web.HTMLDivElement()..id = 'presence-example';
    css = web.HTMLStyleElement();
    web.document.body!.append(el);
    web.document.head!.append(css);
  });
  tearDown(() {
    el.remove();
    css.remove();
  });

  test(
    'enter holds its first frame, waits for children and can be cancelled',
    () async {
      css.textContent = '@keyframes spin {from{opacity:0}to{opacity:1}} #presence-example span{animation:spin 30s linear}';
      final child = web.HTMLSpanElement();
      el.append(child);
      var completed = 0;
      final stop = animateIn(el, () => completed++);
      expect(el.hasAttribute('data-starting-style'), true);
      await frame();
      // RAF callbacks run before the timer that releases the starting style.
      expect(el.hasAttribute('data-starting-style'), true);
      while (el.hasAttribute('data-starting-style')) {
        await frame();
      }
      expect(completed, 0);
      child.getAnimations().toDart.single.finish();
      await Future<void>.delayed(Duration.zero);
      expect(completed, 1);
      stop();
      final cancel = animateIn(el, () => completed++);
      cancel();
      await frame();
      expect(el.hasAttribute('data-starting-style'), false);
      expect(completed, 1);
    },
  );

  test(
    'exits with no motion finish within the call and preserve authored inert',
    () {
      el.setAttribute('inert', '');
      var done = false;
      final stop = animateOut(el, () {
        done = true;
      });
      expect(done, true);
      expect(el.hasAttribute('data-ending-style'), false);
      stop();
      expect(el.hasAttribute('inert'), true);
    },
  );

  test('animated exit retains its flags until after paint and respects owner writes', () async {
    css.textContent = '@keyframes leave {from{opacity:1}to{opacity:0}} #presence-example[data-ending-style]{animation:leave 5s linear}';
    final completed = Completer<void>();
    final stop = animateOut(el, completed.complete);
    expect(el.hasAttribute('inert'), true);
    el.setAttribute('inert', '');
    el.getAnimations().toDart.single.finish();
    await completed.future;
    expect(el.hasAttribute('data-ending-style'), true);
    await frame();
    expect(el.hasAttribute('data-ending-style'), true);
    await frame();
    expect(el.hasAttribute('data-ending-style'), false);
    stop();
    expect(el.hasAttribute('inert'), true);
  });

  test('reentry cancels a pending exit reset, and stopping an exit cancels its callback', () async {
    css.textContent = '@keyframes leave {from{opacity:1}to{opacity:0}} #presence-example[data-ending-style]{animation:leave 5s linear}';
    final completed = Completer<void>();
    final old = animateOut(el, completed.complete);
    el.getAnimations().toDart.single.finish();
    await completed.future;
    final enter = animateIn(el);
    expect(el.hasAttribute('data-ending-style'), false);
    expect(el.hasAttribute('inert'), false);
    enter();
    var exited = false;
    final cancel = animateOut(el, () => exited = true);
    old();
    expect(el.hasAttribute('data-ending-style'), true);
    cancel();
    await frame();
    expect(exited, false);
    expect(el.hasAttribute('inert'), false);
  });

  test('a previous child animation does not hold a later exit', () async {
    css.textContent = '@keyframes glow {from{opacity:0}to{opacity:1}} #presence-example span{animation:glow 30s linear}';
    final child = web.HTMLSpanElement();
    el.append(child);
    final moving = child.getAnimations().toDart.single;
    await moving.ready.toDart;
    await frame();
    await frame();
    var exited = false;
    final stop = animateOut(el, () => exited = true);
    expect(exited, isTrue);
    expect(moving.playState, 'running');
    stop();
  });

  test('an infinite exit releases at its CSS deadline', () async {
    css.textContent = '@keyframes leave {from{opacity:1}to{opacity:0}} #presence-example[data-ending-style]{animation:leave 90ms linear infinite}';
    final completed = Completer<void>();
    final stop = animateOut(el, completed.complete);
    expect(completed.isCompleted, false);
    await completed.future.timeout(const Duration(seconds: 3));
    stop();
    expect(el.hasAttribute('data-ending-style'), false);
  });
}
