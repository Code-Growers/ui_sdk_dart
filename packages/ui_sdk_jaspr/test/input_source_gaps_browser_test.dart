@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:ui_sdk_jaspr/src/input_source.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream details.test.ts "source" cases. A page can dispatch only
// untrusted events, so trusted ones are described to the pure
// `InputSource.classify`, like upstream's stand-in events.
void main() {
  test(
    'input tracking listens in each bound document until its last part leaves',
    () {
      final frame = web.HTMLIFrameElement();
      web.document.body!.append(frame);
      addTearDown(() => frame.remove());
      final doc = frame.contentDocument!;
      final main = InputSource()..attach();
      final first = InputSource()..attach(doc);
      final second = InputSource()..attach(doc);
      addTearDown(main.dispose);
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      void press() => doc.dispatchEvent(
        web.KeyboardEvent('keydown', web.KeyboardEventInit(key: 'Tab')),
      );
      first.dispose();
      press();
      expect(main.focusFromKeyboard, true);
      web.document.dispatchEvent(web.Event('pointerdown'));
      expect(main.focusFromKeyboard, false);
      second.dispose();
      press();
      expect(main.focusFromKeyboard, false);
    },
  );
  test(
    'a pressureless one-pixel mouse press is virtual only on touch screens',
    () {
      ChangeSource classify(bool touch) => InputSource.classify(
        type: 'pointerdown',
        mouse: true,
        pointerType: 'mouse',
        width: 1,
        height: 1,
        pressure: 0,
        touchScreen: touch,
      );
      expect(classify(false), ChangeSource.mouse);
      expect(classify(true), ChangeSource.virtual);
    },
  );

  test('keys are the keyboard, and pointers say which kind they are', () {
    expect(InputSource.classify(type: 'keydown'), ChangeSource.keyboard);
    expect(
      InputSource.classify(
        type: 'pointerdown',
        mouse: true,
        pointerType: 'mouse',
        width: 1,
        height: 1,
      ),
      ChangeSource.mouse,
    );
    expect(
      InputSource.classify(
        type: 'pointerup',
        mouse: true,
        pointerType: 'touch',
        width: 20,
        height: 20,
      ),
      ChangeSource.touch,
    );
    expect(
      InputSource.classify(
        type: 'pointerdown',
        mouse: true,
        pointerType: 'pen',
        width: 1,
        height: 1,
      ),
      ChangeSource.pen,
    );
  });

  test('a click with no pointer or key behind it is virtual', () {
    expect(
      InputSource.classify(type: 'click', mouse: true, detail: 0),
      ChangeSource.virtual,
    );
  });

  test('Enter on a link is the keyboard when its click has a click count', () {
    ChangeSource click({required bool fromKeyTarget}) => InputSource.classify(
      type: 'click',
      mouse: true,
      detail: 1,
      fromKeyTarget: fromKeyTarget,
    );
    expect(click(fromKeyTarget: true), ChangeSource.keyboard);
    // With no key behind it, it takes the last press's kind.
    expect(click(fromKeyTarget: false), ChangeSource.mouse);
  });

  test('a pointer with no size and no pressure is made up, so virtual', () {
    expect(
      InputSource.classify(
        type: 'pointerdown',
        mouse: true,
        pointerType: 'touch',
        width: 0,
        height: 0,
        pressure: 0,
      ),
      ChangeSource.virtual,
    );
  });

  test('an event a script dispatched is programmatic', () {
    expect(
      InputSource.classify(
        type: 'click',
        isTrusted: false,
        mouse: true,
        detail: 1,
      ),
      ChangeSource.programmatic,
    );
    // A real dispatched event is untrusted, so it takes the ambient source.
    final click = web.MouseEvent('click', web.MouseEventInit(detail: 1));
    final target = web.document.createElement('button');
    web.document.body!.append(target);
    addTearDown(() => target.remove());
    late ChangeSource seen, ambient;
    target.addEventListener(
      'click',
      ((web.Event e) {
        seen = InputSource.ofEvent(e);
        ambient = withChangeSource(
          ChangeSource.keyboard,
          () => InputSource.ofEvent(e),
        );
      }).toJS,
    );
    target.dispatchEvent(click);
    expect(click.isTrusted, false);
    expect(seen, ChangeSource.programmatic);
    expect(ambient, ChangeSource.keyboard);
  });
}
