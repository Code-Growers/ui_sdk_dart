@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

class ManualScroll extends SdkDragAutoScroller {
  ManualScroll({super.inset, super.ignore, super.onScroll});

  void Function()? next;
  @override
  int scheduleFrame(void Function() run) {
    expect(next, isNull);
    next = run;
    return 1;
  }

  @override
  void cancelFrame(int frame) => next = null;

  void tick() {
    final run = next!;
    next = null;
    run();
  }
}

void main() {
  testClient(
    'nested lists scroll per axis, hand off at bounds and report drag distances',
    (tester) async {
      tester.pumpComponent(
        div(
          attributes: {'style': 'height:3000px'},
          [
            div(
              id: 'outer',
              attributes: {
                'style': 'position:absolute;top:80px;left:40px;width:210px;height:200px;overflow:auto',
              },
              [
                div(
                  id: 'inner',
                  attributes: {
                    'style': 'width:200px;height:190px;overflow:auto',
                  },
                  [
                    div(attributes: {'style': 'width:620px;height:600px'}, []),
                  ],
                ),
                div(attributes: {'style': 'height:800px'}, []),
              ],
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final outer = web.document.getElementById('outer')!,
          inner = web.document.getElementById('inner')!;
      final events = <List<AutoScrollDistance<web.Element>>>[];
      final scroll = ManualScroll(onScroll: events.add);
      addTearDown(scroll.stop);
      final box = inner.getBoundingClientRect();
      final x = box.left + inner.clientWidth - 25,
          y = box.top + inner.clientHeight - 16;
      scroll.update(x, y);
      scroll.tick();
      expect(inner.scrollLeft, greaterThan(0));
      expect(inner.scrollTop, greaterThan(0));
      expect(outer.scrollTop, 0);
      expect(events.single.single, (
        scroller: inner,
        x: inner.scrollLeft,
        y: inner.scrollTop,
      ));
      inner.scrollTop = inner.scrollHeight.toDouble();
      scroll.tick();
      expect(outer.scrollTop, greaterThan(0));
      expect(events.last.first, (
        scroller: inner,
        x: inner.scrollLeft,
        y: inner.scrollTop,
      ));
      expect(events.last.last, (scroller: outer, x: 0.0, y: outer.scrollTop));
      scroll.stop();
      expect(scroll.next, isNull);
    },
  );

  testClient(
    'a held drag uses sticky insets and ignores preview, siblings and side space',
    (tester) async {
      tester.pumpComponent(
        div(
          attributes: {'style': 'position:fixed;inset:0'},
          [
            div(
              id: 'list',
              attributes: {
                'style': 'position:absolute;left:50px;top:100px;width:200px;height:200px;overflow:auto',
              },
              [
                div(attributes: {'style': 'height:1200px'}, []),
              ],
            ),
            div(
              id: 'trash',
              attributes: {
                'style': 'position:absolute;left:50px;top:30px;width:200px;height:40px',
              },
              [],
            ),
            div(
              id: 'preview',
              attributes: {
                'style': 'position:absolute;left:50px;top:100px;width:200px;height:200px',
              },
              [],
            ),
          ],
        ),
      );
      await pumpEventQueue();
      final list = web.document.getElementById('list')!..scrollTop = 500;
      final scroll = ManualScroll(
        ignore: () => web.document.getElementById('preview'),
        inset: (el) => el == list ? const ViewportPadding(top: 40) : null,
      );
      addTearDown(scroll.stop);
      void move(double x, double y) {
        scroll.update(x, y);
        scroll.tick();
      }

      move(150, 180);
      expect(list.scrollTop, lessThan(500));
      move(150, 85);
      final before = list.scrollTop;
      scroll.tick();
      expect(list.scrollTop, before - 18);
      final settled = list.scrollTop;
      move(280, 85);
      expect(list.scrollTop, settled);
      move(150, 200);
      move(150, 50);
      expect(list.scrollTop, settled);
      move(150, -30);
      expect(list.scrollTop, settled);
      move(150, 200);
      move(150, -30);
      expect(list.scrollTop, settled - 18);
      scroll.stop();
      move(150, -30);
      expect(list.scrollTop, settled - 18);
    },
  );

  testClient(
    'a page drag runs on animation frames and may stop from onScroll',
    (tester) async {
      tester.pumpComponent(div(attributes: {'style': 'height:4000px'}, []));
      await pumpEventQueue();
      final initial = web.window.scrollY;
      final done = Completer<List<AutoScrollDistance<web.Element>>>();
      late SdkDragAutoScroller scroll;
      scroll = SdkDragAutoScroller(
        onScroll: (distances) {
          scroll.stop();
          done.complete(distances);
        },
      );
      addTearDown(() {
        scroll.stop();
        web.document.scrollingElement?.scrollTop = initial;
      });
      scroll.update(100, web.window.innerHeight.toDouble() - 1);
      final distances = await done.future.timeout(const Duration(seconds: 3));
      expect(distances.single.scroller, web.document.scrollingElement);
      expect(distances.single.y, web.window.scrollY - initial);
      final after = web.window.scrollY;
      expect(after, greaterThan(initial));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(web.window.scrollY, after);
    },
  );
}
