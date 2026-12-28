@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/controller_view.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream drag-session.test.ts held stepper cases on SdkNumberInput.
void main() {
  late NumberInputController c;
  late List<double?> commits;
  late InputController view;

  Future<void> mount(ClientTester tester, {void Function()? onCommit}) async {
    commits = [];
    view = InputController();
    c = NumberInputController(
      initial: 0,
      onCommit: (value, _) {
        commits.add(value);
        onCommit?.call();
      },
    );
    tester.pumpComponent(
      ControllerView(
        controller: view,
        builder: () => view.value == 'gone'
            ? div([])
            : fieldset(id: 'controls', [
                SdkNumberInput(id: 'qty', label: 'Quantity', controller: c),
              ]),
      ),
    );
    await pumpEventQueue();
  }

  void send(String type, {int id = 1}) {
    final increment = web.document.querySelector(
      '[data-slot="number-input-increment"]',
    );
    (type == 'pointerdown' ? increment! : web.document).dispatchEvent(
      web.PointerEvent(
        type,
        web.PointerEventInit(
          pointerType: 'mouse',
          pointerId: id,
          isPrimary: true,
          button: 0,
          buttons: type == 'pointerup' ? 0 : 1,
          bubbles: true,
          cancelable: true,
        ),
      ),
    );
  }

  testClient(
    'a held stepper stops stepping once its number input leaves the page',
    (tester) async {
      await mount(tester);
      send('pointerdown');
      expect(c.value, 1);
      view.setValue('gone');
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(c.value, 1);
    },
  );

  testClient(
    'a held stepper commits nothing when its number input leaves the page',
    (tester) async {
      await mount(tester);
      send('pointerdown');
      expect(c.value, 1);
      view.setValue('gone');
      await pumpEventQueue();
      expect(commits, isEmpty);
    },
  );

  testClient(
    'a held stepper that leaves the page stops for good, and its release commits nothing',
    (tester) async {
      await mount(tester);
      send('pointerdown');
      await Future<void>.delayed(const Duration(milliseconds: 600));
      final held = c.value;
      expect(held, greaterThan(1));
      view.setValue('gone');
      await pumpEventQueue();
      send('pointerup');
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(c.value, held);
      expect(commits, isEmpty);
    },
  );

  testClient(
    "a new press on a stepper that the old hold's commit disabled steps nothing",
    (tester) async {
      await mount(
        tester,
        onCommit: () => web.document
            .getElementById('controls')!
            .setAttribute('disabled', ''),
      );
      send('pointerdown');
      expect(c.value, 1);
      send('pointerdown', id: 2);
      expect(commits, [1]);
      expect(c.value, 1);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(c.value, 1);
    },
  );

  testClient(
    "a controlled field commits a key's press on a step button its owner passes back later",
    (tester) async {
      final commits = <(double?, NumberInputReason)>[];
      late final NumberInputController controlled;
      controlled = NumberInputController(
        initial: 5,
        controlled: true,
        // The owner takes the value on its next update, after the press.
        onChange: (change) => Future<void>.delayed(
          Duration.zero,
          () => controlled.syncValue(change.value),
        ),
        onCommit: (value, reason) => commits.add((value, reason)),
      );
      tester.pumpComponent(
        SdkNumberInput(id: 'amount', label: 'Amount', controller: controlled),
      );
      await pumpEventQueue();
      web.document
          .querySelector('[data-slot="number-input-increment"]')!
          .dispatchEvent(
            web.MouseEvent(
              'click',
              web.MouseEventInit(detail: 0, bubbles: true, cancelable: true),
            ),
          );
      await pumpEventQueue();
      expect(
        (web.document.getElementById('amount') as web.HTMLInputElement).value,
        '6',
      );
      expect(commits, [(6, NumberInputReason.incrementPress)]);
    },
  );

  for (final type in ['pointerup', 'pointercancel']) {
    testClient('a held stepper stops at a $type that its parent stops', (
      tester,
    ) async {
      await mount(tester);
      final parent = web.document.getElementById('controls')!;
      parent.addEventListener(
        type,
        ((web.Event event) => event.stopPropagation()).toJS,
      );
      send('pointerdown');
      expect(c.value, 1);
      parent.dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            pointerType: 'mouse',
            pointerId: 1,
            isPrimary: true,
            bubbles: true,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(c.value, 1);
    });
  }
}
