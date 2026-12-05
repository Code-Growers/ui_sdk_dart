@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/controller_view.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream drag-session.test.ts slider cases on SdkSlider, whose
// track is 200px wide here, so 2px is one step.
Future<void> nextFrame() {
  final done = Completer<void>();
  web.window.requestAnimationFrame(((num _) => done.complete()).toJS);
  return done.future;
}

void main() {
  late SliderController c;
  late List<SliderChange> commits;
  late InputController view;
  (web.DOMRect, web.DOMRect)? geometry;

  Future<void> mount(
    ClientTester tester, {
    void Function(SliderChange)? onCommit,
  }) async {
    commits = [];
    view = InputController();
    c = SliderController(
      initial: [0],
      onCommit: (change) {
        commits.add(change);
        onCommit?.call(change);
      },
    );
    tester.pumpComponent(
      ControllerView(
        controller: view,
        builder: () => view.value == 'gone'
            ? div([])
            : fieldset(id: 'controls', [
                div(
                  attributes: {'style': 'width:200px'},
                  [
                    SdkSlider(
                      id: 'level',
                      controller: c,
                      thumbLabel: (_) => 'Level',
                    ),
                  ],
                ),
              ]),
      ),
    );
    await pumpEventQueue();
  }

  // Sends a pointer event at [value] percent along the slider: presses to the
  // control, everything else to the document.
  void send(
    String type,
    double value, {
    int id = 1,
    String kind = 'touch',
    bool primary = true,
  }) {
    // Measured while mounted, kept for events after the slider leaves.
    final control = web.document.querySelector('[data-slot="slider-control"]');
    if (control != null) {
      geometry = (
        control.getBoundingClientRect(),
        web.document
            .querySelector('[data-slot="slider-track"]')!
            .getBoundingClientRect(),
      );
    }
    final (rect, track) = geometry!;
    (type == 'pointerdown' ? control! : web.document).dispatchEvent(
      web.PointerEvent(
        type,
        web.PointerEventInit(
          bubbles: true,
          cancelable: true,
          button: 0,
          buttons: type == 'pointerup' || type == 'pointercancel' ? 0 : 1,
          pointerId: id,
          pointerType: kind,
          isPrimary: primary,
          clientX: (track.left + track.width * value / 100).round(),
          clientY: (rect.top + rect.height / 2).round(),
        ),
      ),
    );
  }

  testClient('a slider that leaves the page mid-drag commits nothing', (
    tester,
  ) async {
    await mount(tester);
    send('pointerdown', 10);
    send('pointermove', 60);
    await nextFrame();
    expect(c.values, [60]);
    view.setValue('gone');
    await pumpEventQueue();
    send('pointerup', 60);
    expect(commits, isEmpty);
  });

  testClient(
    'a new press on a slider ends a drag that missed its release, and takes over',
    (tester) async {
      await mount(tester);
      send('pointerdown', 10);
      expect(c.values, [10]);
      send('pointerdown', 80, id: 2);
      expect(c.values, [80]);
      expect(commits, hasLength(1));
      send('pointerup', 80, id: 2);
      expect(commits, hasLength(2));
      expect(commits.last.value, [80]);
    },
  );

  testClient(
    'a second finger on a slider mid-drag leaves the value to the first',
    (tester) async {
      await mount(tester);
      send('pointerdown', 10);
      send('pointerdown', 80, id: 2, primary: false);
      send('pointermove', 90, id: 2, primary: false);
      await nextFrame();
      expect(c.values, [10]);
      send('pointerup', 10);
    },
  );

  testClient(
    'a touch press while a mouse drags a slider leaves the drag to the mouse',
    (tester) async {
      await mount(tester);
      send('pointerdown', 10, kind: 'mouse');
      send('pointerdown', 80, id: 2);
      expect(c.values, [10]);
      send('pointerup', 10, kind: 'mouse');
    },
  );

  testClient(
    'a slider drag the browser cancels still commits where it got to',
    (tester) async {
      await mount(tester);
      send('pointerdown', 10);
      send('pointermove', 40);
      await nextFrame();
      send('pointercancel', 40);
      expect(commits, hasLength(1));
      expect(commits.single.value, [40]);
    },
  );

  testClient(
    "a new press on a slider that the old drag's commit disabled, like through a fieldset, changes nothing",
    (tester) async {
      await mount(
        tester,
        onCommit: (_) => web.document
            .getElementById('controls')!
            .setAttribute('disabled', ''),
      );
      send('pointerdown', 10);
      send('pointerdown', 80, id: 2);
      expect(c.values, [10]);
      expect(commits, hasLength(1));
    },
  );
}
