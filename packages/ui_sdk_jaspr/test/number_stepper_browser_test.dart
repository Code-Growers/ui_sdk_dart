@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'pointer modality determines the first step, focus and cancellation',
    (tester) async {
      final commits = <double?>[], sources = <ChangeSource>[];
      final c = NumberInputController(
        initial: 0,
        onCommit: (value, _) => commits.add(value),
        onChange: (_) => sources.add(currentChangeSource),
      );
      tester.pumpComponent(
        SdkNumberInput(id: 'qty', label: 'Quantity', controller: c),
      );
      await pumpEventQueue();
      final btn =
          web.document.querySelector('[data-slot=number-input-increment]')!
              as web.HTMLButtonElement;
      final rect = btn.getBoundingClientRect();
      final x = rect.left.round() + 1, y = rect.top.round() + 1;
      void send(
        String type,
        String kind, {
        int pointer = 2,
        int? at,
        bool primary = true,
        bool shift = false,
      }) {
        (type == 'pointerdown' ? btn : web.document).dispatchEvent(
          web.PointerEvent(
            type,
            web.PointerEventInit(
              pointerType: kind,
              pointerId: pointer,
              isPrimary: primary,
              buttons: type == 'pointerup' ? 0 : 1,
              clientX: at ?? x,
              clientY: y,
              cancelable: true,
              bubbles: true,
              shiftKey: shift,
            ),
          ),
        );
      }

      send('pointerdown', 'touch');
      expect(c.value, 0);
      expect(btn.hasAttribute('data-holding'), true);
      send('pointerup', 'touch', pointer: 3);
      expect(commits, isEmpty);
      send('pointerup', 'touch');
      expect(c.value, 1);
      expect(commits, [1]);
      expect(sources, [ChangeSource.programmatic]);
      send('pointerdown', 'pen');
      send('pointercancel', 'pen');
      expect(c.value, 1);
      send('pointerdown', 'pen', primary: false);
      send('pointerup', 'pen');
      expect(c.value, 1);
      send('pointerdown', 'pen');
      send('pointerup', 'pen', shift: true);
      expect(c.value, 11);
      expect(sources.last, ChangeSource.programmatic);
      send('pointerdown', 'mouse');
      expect(c.value, 12);
      expect(web.document.activeElement?.id, 'qty');
      send('pointermove', 'mouse', at: rect.right.round() + 20);
      await Future<void>.delayed(const Duration(milliseconds: 470));
      expect(btn.hasAttribute('data-held'), true);
      expect(c.value, 12);
      send('pointermove', 'mouse');
      await Future<void>.delayed(const Duration(milliseconds: 140));
      expect(c.value, greaterThan(12));
      web.document.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
        ),
      );
      final stopped = c.value;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(c.value, stopped);
      expect(btn.hasAttribute('data-held'), false);
      expect(commits, [1, 11, stopped]);
      send('pointerup', 'mouse');
      await pumpEventQueue();
      btn.click();
      expect(c.value, stopped! + 1);
    },
  );

  testClient(
    'a rejected first step stops repeats even while the button stays enabled',
    (tester) async {
      var changes = 0;
      final c = NumberInputController(
        initial: 0,
        onChange: (change) {
          changes++;
          change.cancel();
        },
      );
      tester.pumpComponent(
        SdkNumberInput(id: 'qty', label: 'Quantity', controller: c),
      );
      await pumpEventQueue();
      final btn = web.document.querySelector(
        '[data-slot=number-input-increment]',
      )!;
      btn.dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(
            pointerType: 'mouse',
            pointerId: 5,
            buttons: 1,
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 520));
      expect(changes, 1);
      expect(c.value, 0);
      web.document.dispatchEvent(
        web.PointerEvent('pointerup', web.PointerEventInit(pointerId: 5)),
      );
      expect(btn.hasAttribute('data-holding'), false);
    },
  );
}
