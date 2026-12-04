@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'mouse steps immediately, pauses outside, and reports a single release count',
    (tester) async {
      tester.pumpComponent(button(id: 'zoom', [.text('Zoom')]));
      await pumpEventQueue();
      final el = web.document.getElementById('zoom')! as web.HTMLElement;
      final rect = el.getBoundingClientRect();
      final steps = <RepeatDetails<web.Event>>[],
          ends = <RepeatDetails<web.Event>>[];
      final stop = bindRepeat(
        el,
        delay: const Duration(milliseconds: 15),
        repeat: const Duration(milliseconds: 5),
        onStep: (e) {
          steps.add(e);
          return e.count < 3;
        },
        onEnd: ends.add,
      );
      addTearDown(stop);
      void send(String type, {bool outside = false, String kind = 'mouse'}) {
        (type == 'pointerdown' ? el : web.document).dispatchEvent(
          web.PointerEvent(
            type,
            web.PointerEventInit(
              pointerType: kind,
              pointerId: 8,
              isPrimary: true,
              buttons: type == 'pointerup' ? 0 : 1,
              clientX: rect.left.ceil() + (outside ? 500 : 1),
              clientY: rect.top.ceil() + 1,
              bubbles: true,
            ),
          ),
        );
      }

      send('pointerdown');
      expect(steps.single.count, 1);
      send('pointermove', outside: true);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(steps.length, 1);
      send('pointermove');
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(steps.map((e) => e.count), [1, 2, 3]);
      send('pointerup');
      el.dispatchEvent(
        web.MouseEvent('click', web.MouseEventInit(detail: 1, bubbles: true)),
      );
      expect(steps.length, 3);
      expect(ends.single.input, RepeatInput.mouse);
      expect(ends.single.count, 3);
      await pumpEventQueue();
      el.click();
      expect(ends.last.input, RepeatInput.click);
      expect(ends.last.count, 1);
      send('pointerdown', kind: 'touch');
      send('pointercancel', kind: 'touch');
      expect(ends.last.count, 0);
      send('pointerdown', kind: 'pen');
      send('pointerup', kind: 'pen');
      expect(steps.last.input, RepeatInput.pen);
      expect(steps.last.event.type, 'pointerup');
    },
  );

  testClient(
    'a refused keyboard press suppresses its native click, accepted keys step once',
    (tester) async {
      tester.pumpComponent(button(id: 'zoom', [.text('Zoom')]));
      await pumpEventQueue();
      final el = web.document.getElementById('zoom')! as web.HTMLElement;
      bool allow = false, blurOnStep = false;
      final steps = <RepeatDetails<web.Event>>[],
          ends = <RepeatDetails<web.Event>>[];
      final stop = bindRepeat(
        el,
        onPress: (_) => allow,
        onStep: (e) {
          steps.add(e);
          if (blurOnStep) el.dispatchEvent(web.FocusEvent('blur'));
          return true;
        },
        onEnd: ends.add,
      );
      addTearDown(stop);
      bool send(String type, String key, {bool repeat = false}) =>
          el.dispatchEvent(
            web.KeyboardEvent(
              type,
              web.KeyboardEventInit(
                key: key,
                repeat: repeat,
                bubbles: true,
                cancelable: true,
              ),
            ),
          );
      expect(send('keydown', 'Enter'), true);
      el.click();
      send('keyup', 'Enter');
      el.click();
      expect(steps, isEmpty);
      await pumpEventQueue();
      allow = true;
      expect(send('keydown', 'Enter'), false);
      expect(steps.length, 1);
      expect(send('keydown', 'Enter', repeat: true), false);
      expect(send('keyup', 'Enter'), false);
      expect(steps.length, 1);
      expect(ends.last.event.type, 'keyup');
      await pumpEventQueue();
      blurOnStep = true;
      expect(send('keydown', ' '), true);
      expect(ends.last.event.type, 'blur');
      expect(el.hasAttribute('data-holding'), false);
      send('keyup', ' ');
      el.click();
      expect(steps.length, 2);
      stop();
      el.click();
      expect(steps.length, 2);
    },
  );
}
