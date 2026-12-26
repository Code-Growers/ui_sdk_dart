@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/controller_view.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// Ports of upstream drag-session.test.ts cases for the shared session and
// the area (2D slider) family.
web.PointerEvent press(String type, {int id = 1, double x = 0, double y = 0}) =>
    web.PointerEvent(
      type,
      web.PointerEventInit(
        pointerId: id,
        pointerType: 'touch',
        isPrimary: true,
        button: 0,
        buttons: type == 'pointerup' ? 0 : 1,
        clientX: x.round(),
        clientY: y.round(),
        bubbles: true,
        cancelable: true,
      ),
    );

void main() {
  testClient('ends a drag as canceled when its component goes away', (
    tester,
  ) async {
    tester.pumpComponent(div(id: 'handle', []));
    await pumpEventQueue();
    final el = web.document.getElementById('handle')! as web.HTMLElement;
    final session = PointerDragSession();
    final ends = <bool>[];
    session.start(
      el,
      press('pointerdown'),
      onMove: (_) {},
      onEnd: (_, cancelled) => ends.add(cancelled),
    );
    // What a component's dispose does.
    session.cancel();
    expect(ends, [true]);
    // The pointer no longer reaches it.
    web.document.dispatchEvent(press('pointerup'));
    expect(ends, [true]);
  });

  late AreaController c;
  late List<AreaChange> commits;
  late InputController view;

  Future<web.DOMRect> mountArea(ClientTester tester) async {
    commits = [];
    view = InputController();
    c = AreaController(onCommit: commits.add);
    tester.pumpComponent(
      ControllerView(
        controller: view,
        builder: () => view.value == 'gone'
            ? div([])
            : div(
                attributes: {'style': 'width:100px'},
                [
                  SdkArea(
                    id: 'pad',
                    label: 'Pan and level',
                    controller: c,
                    child: div(attributes: {'style': 'height:100px'}, []),
                    thumb: .text('•'),
                  ),
                ],
              ),
      ),
    );
    await pumpEventQueue();
    return web.document.getElementById('pad')!.getBoundingClientRect();
  }

  void send(web.DOMRect r, String type, double fx, double fy) =>
      (type == 'pointerdown'
              ? web.document.getElementById('pad')!
              : web.document)
          .dispatchEvent(
            press(type, x: r.left + r.width * fx, y: r.top + r.height * fy),
          );

  testClient('an area that leaves the page mid-drag commits nothing', (
    tester,
  ) async {
    final r = await mountArea(tester);
    send(r, 'pointerdown', .1, .1);
    send(r, 'pointermove', .6, .6);
    expect(c.value.x, closeTo(.6, .02));
    view.setValue('gone');
    await pumpEventQueue();
    send(r, 'pointerup', .6, .6);
    expect(commits, isEmpty);
  });

  testClient(
    'an area disabled mid-drag stops following the pointer, and commits where it was',
    (tester) async {
      final r = await mountArea(tester);
      send(r, 'pointerdown', .1, .1);
      send(r, 'pointermove', .6, .6);
      c.disabled = true;
      await pumpEventQueue();
      expect(commits, hasLength(1));
      send(r, 'pointermove', .9, .9);
      send(r, 'pointerup', .9, .9);
      expect(c.value.x, closeTo(.6, .02));
      expect(commits, hasLength(1));
      expect(commits.single.value.x, closeTo(.6, .02));
    },
  );

  for (final type in ['pointerup', 'pointercancel']) {
    testClient("a $type that a parent stops still ends an area's drag", (
      tester,
    ) async {
      final r = await mountArea(tester);
      final pad = web.document.getElementById('pad')!;
      pad.addEventListener(
        type,
        ((web.Event event) => event.stopPropagation()).toJS,
      );
      send(r, 'pointerdown', .1, .1);
      send(r, 'pointermove', .6, .6);
      pad.dispatchEvent(
        press(type, x: r.left + r.width * .6, y: r.top + r.height * .6),
      );
      final released = c.value.x;
      send(r, 'pointermove', .9, .9);
      expect(c.value.x, released);
      expect(c.value.x, isNot(closeTo(.9, .02)));
    });
  }
}
