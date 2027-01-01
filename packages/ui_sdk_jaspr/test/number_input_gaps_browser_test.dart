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

  // Ports of upstream number-input-grouping.test.ts caret cases.
  testClient('a focused field drops its group separators around the caret', (
    tester,
  ) async {
    final c = NumberInputController(initial: 1234567, locale: 'en');
    tester.pumpComponent(
      SdkNumberInput(id: 'grouped', label: 'Amount', controller: c),
    );
    await pumpEventQueue();
    final editor =
        web.document.getElementById('grouped')! as web.HTMLInputElement;
    Future<void> send(String type) async {
      // An unfocused test window sends no focus events.
      editor.dispatchEvent(web.FocusEvent(type));
      await pumpEventQueue();
    }

    expect(editor.value, '1,234,567');
    editor.setSelectionRange(5, 5);
    editor.focus();
    await send('focus');
    expect(editor.value, '1234567');
    expect(editor.selectionStart, 4);
    c.key('ArrowUp');
    await pumpEventQueue();
    expect(editor.value, '1234568');
    editor.blur();
    await send('blur');
    expect(editor.value, '1,234,568');
    editor.select();
    editor.focus();
    await send('focus');
    expect(editor.value, '1234568');
    expect((editor.selectionStart, editor.selectionEnd), (0, 7));
  });

  testClient('a removed field leaves its controller ungrouped no longer', (
    tester,
  ) async {
    await mount(tester);
    c.setValue(1000);
    await pumpEventQueue();
    final editor = web.document.getElementById('qty')! as web.HTMLInputElement
      ..focus();
    editor.dispatchEvent(web.FocusEvent('focus'));
    await pumpEventQueue();
    expect(c.text, '1000');
    view.setValue('gone');
    await pumpEventQueue();
    expect(c.text, '1,000');
  });

  // number-input.spec.ts
  testClient('a controlled field keeps the caret after a step', (tester) async {
    late final NumberInputController controlled;
    controlled = NumberInputController(
      initial: 1,
      controlled: true,
      onChange: (change) =>
          Future<void>(() => controlled.syncValue(change.value)),
    );
    tester.pumpComponent(
      SdkNumberInput(id: 'caret', label: 'Quantity', controller: controlled),
    );
    await pumpEventQueue();
    final editor = web.document.getElementById('caret')! as web.HTMLInputElement
      ..focus()
      ..setSelectionRange(1, 1);
    editor.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'ArrowUp', bubbles: true, cancelable: true),
      ),
    );
    await pumpEventQueue();
    expect(editor.value, '2');
    expect((editor.selectionStart, editor.selectionEnd), (1, 1));
  });
}
