@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream repeat.test.ts `bindRepeat` cases.
web.KeyboardEvent key(String type, [String name = ' ']) => web.KeyboardEvent(
  type,
  web.KeyboardEventInit(bubbles: true, cancelable: true, key: name),
);

web.MouseEvent click(int detail) => web.MouseEvent(
  'click',
  web.MouseEventInit(detail: detail, bubbles: true, cancelable: true),
);

void main() {
  late web.HTMLElement el;
  late List<RepeatDetails<web.Event>> steps;

  Future<void> setup(
    ClientTester tester, {
    Duration delay = const Duration(milliseconds: 400),
    Duration repeat = const Duration(milliseconds: 60),
    List<String> keys = const [' ', 'Enter'],
  }) async {
    tester.pumpComponent(button(id: 'step', [.text('Step')]));
    await pumpEventQueue();
    el = web.document.getElementById('step')! as web.HTMLElement;
    steps = [];
    final stop = bindRepeat(
      el,
      delay: delay,
      repeat: repeat,
      keys: keys,
      onStep: (e) {
        steps.add(e);
        return null;
      },
    );
    addTearDown(stop);
  }

  testClient("a click another listener prevented doesn't step", (tester) async {
    await setup(tester);
    final prevent = ((web.Event e) => e.preventDefault()).toJS;
    el.addEventListener('click', prevent, true.toJS);
    el.dispatchEvent(click(0));
    expect(steps, isEmpty);
    // The same click, not prevented, steps once.
    el.removeEventListener('click', prevent, true.toJS);
    el.dispatchEvent(click(0));
    expect(steps.single.input, RepeatInput.click);
  });

  testClient('a held key repeats like a pointer, and stops on keyup', (
    tester,
  ) async {
    await setup(
      tester,
      delay: const Duration(milliseconds: 60),
      repeat: const Duration(milliseconds: 20),
    );
    el.focus();
    el.dispatchEvent(key('keydown'));
    expect(steps.single.input, RepeatInput.keyboard);
    await Future<void>.delayed(const Duration(milliseconds: 130));
    el.dispatchEvent(key('keyup'));
    final held = steps.length;
    expect(held, greaterThanOrEqualTo(3));
    expect(steps.map((e) => e.count), [for (var i = 1; i <= held; i++) i]);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(steps, hasLength(held));
  });

  testClient("with keys empty, the browser's click steps once per key press", (
    tester,
  ) async {
    await setup(tester, keys: const []);
    el.focus();
    final down = key('keydown', 'Enter');
    el.dispatchEvent(down);
    expect(down.defaultPrevented, false);
    expect(steps, isEmpty);
    // The browser turns the unprevented Enter into a click with no detail.
    el.dispatchEvent(click(0));
    expect(steps.single.input, RepeatInput.click);
  });
}
