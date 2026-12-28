@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('a row resizing above the viewport keeps the last page in place', (
    tester,
  ) async {
    final v = Virtualizer(
      keys: List.generate(30, (i) => 'row-$i'),
      estimate: (_) => 20,
    )..keep(['row-0']);
    tester.pumpComponent(
      SdkVirtualList(
        id: 'list',
        label: 'Rows',
        controller: v,
        extent: 100,
        itemBuilder: (r) =>
            div(id: r.key, attributes: {'style': 'height:20px'}, []),
      ),
    );
    await pumpEventQueue();
    v.scrollToIndex(29, align: VirtualAlign.end);
    await pumpEventQueue();
    final list = web.document.getElementById('list') as web.HTMLElement;
    final last = web.document.getElementById('row-29')!;
    final top = last.getBoundingClientRect().top;
    final style = web.document.createElement('style') as web.HTMLStyleElement;
    style.textContent = '#list #row-0 { height: 50.5px !important; }';
    web.document.head!.appendChild(style);
    addTearDown(() => style.remove());
    for (var i = 0; i < 50 && list.scrollTop < 530; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    expect(list.scrollTop, closeTo(530.5, 1));
    expect(last.getBoundingClientRect().top, closeTo(top, 1));
    expect(v.size, 630.5);
  });

  testClient(
    'virtual rows reveal an offscreen find result and retain focused rows',
    (tester) async {
      final v = Virtualizer(
        keys: List.generate(80, (i) => 'k$i'),
        estimate: (_) => 24,
        overscan: 1,
      );
      tester.pumpComponent(
        SdkVirtualList(
          id: 'rows',
          label: 'Rows',
          controller: v,
          extent: 96,
          findable: (i) => 'Row $i',
          itemBuilder: (r) => button(
            id: 'button-${r.index}',
            attributes: {'style': 'display:block;height:24px'},
            [.text('Row ${r.index}')],
          ),
        ),
      );
      await pumpEventQueue();
      expect(
        web.document.querySelectorAll('[data-virtual-key]').length,
        lessThan(10),
      );
      (web.document.getElementById('button-0') as web.HTMLButtonElement)
          .focus();
      final stub =
          web.document.querySelectorAll('#rows [hidden="until-found"]').item(50)
              as web.HTMLElement;
      final match = stub.textContent;
      stub.dispatchEvent(web.Event('beforematch'));
      await pumpEventQueue();
      final row = web.document.querySelector('#rows [data-found]');
      expect(row?.textContent, match);
      expect(web.document.activeElement?.id, 'button-0');
      expect(
        (web.document.getElementById('rows') as web.HTMLElement).scrollTop,
        greaterThan(0),
      );
      v.dispose();
    },
  );

  for (final (horizontal, rtl) in [
    (false, false),
    (true, false),
    (true, true),
  ]) {
    testClient(
      'a jump reaches the last row when rows are bigger than their estimate (horizontal=$horizontal, rtl=$rtl)',
      (tester) async {
        final v = Virtualizer(
          keys: List.generate(200, (i) => 'row-$i'),
          estimate: (_) => 32,
        );
        // Tall enough that the list needs no scrollbar across.
        final style = web.document.createElement('style')
          ..textContent = '#list { min-height: 60px }';
        web.document.head!.appendChild(style);
        addTearDown(() => style.remove());
        final size = horizontal ? 'width:95px;height:20px' : 'height:95px';
        tester.pumpComponent(
          div(
            attributes: {'dir': rtl ? 'rtl' : 'ltr'},
            [
              SdkVirtualList(
                id: 'list',
                label: 'Rows',
                controller: v,
                extent: 384,
                horizontal: horizontal,
                itemBuilder: (r) =>
                    div(id: r.key, attributes: {'style': size}, []),
              ),
            ],
          ),
        );
        Future<void> settle() async {
          for (var i = 0; i < 20; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 16));
          }
        }

        await settle();
        v.scrollToIndex(199);
        await settle();
        final list = web.document.getElementById('list')! as web.HTMLElement;
        final box = list.getBoundingClientRect();
        web.DOMRect row() =>
            web.document.getElementById('row-199')!.getBoundingClientRect();
        if (horizontal) {
          expect(
            rtl ? row().left : row().right,
            closeTo(rtl ? box.left : box.right, 1),
          );
          expect(list.scrollLeft, rtl ? lessThan(0) : greaterThan(0));
        } else {
          expect(row().bottom, closeTo(box.bottom, 1));
        }
        // A key on the list lets the row go, so a row that grows in view
        // moves it.
        final shown = v.items.firstWhere((r) => r.start > v.offset).key;
        final before = v.offset;
        web.document
            .getElementById(shown)!
            .dispatchEvent(
              web.KeyboardEvent(
                'keydown',
                web.KeyboardEventInit(key: 'a', bubbles: true, composed: true),
              ),
            );
        v.measure({shown: 120});
        expect(v.offset, before);
        v.dispose();
      },
    );
  }

  for (final (horizontal, rtl) in [
    (false, false),
    (false, true),
    (true, false),
  ]) {
    testClient(
      'rows sit side by side in lanes (horizontal=$horizontal, rtl=$rtl)',
      (tester) async {
        final v = Virtualizer(
          keys: List.generate(200, (i) => 'row-$i'),
          estimate: (_) => 40,
          lanes: 3,
        );
        final style = web.document.createElement('style')
          ..textContent = '#list { width: 300px; height: 300px }';
        web.document.head!.appendChild(style);
        addTearDown(() => style.remove());
        tester.pumpComponent(
          div(
            attributes: {'dir': rtl ? 'rtl' : 'ltr'},
            [
              SdkVirtualList(
                id: 'list',
                label: 'Rows',
                controller: v,
                extent: 300,
                horizontal: horizontal,
                findable: (i) => 'Row $i',
                itemBuilder: (r) => div(
                  id: r.key,
                  attributes: {
                    'style': horizontal
                        ? 'height:100%;width:${50 + r.index % 3 * 20}px'
                        : 'height:${50 + r.index % 3 * 20}px',
                  },
                  [],
                ),
              ),
            ],
          ),
        );
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
        }
        final list = web.document.getElementById('list')! as web.HTMLElement;
        final box = list.getBoundingClientRect();
        final across = (horizontal ? list.clientHeight : list.clientWidth) / 3;
        web.DOMRect rect(int i) =>
            web.document.getElementById('row-$i')!.getBoundingClientRect();
        for (var i = 0; i < 3; i++) {
          expect(v.laneOf(i), i);
          final row = rect(i);
          if (horizontal) {
            expect(row.top - box.top, closeTo(i * across, 1));
            expect(row.height, closeTo(across, 1));
            expect(row.left - box.left, closeTo(0, 1));
          } else {
            expect(row.width, closeTo(across, 1));
            expect(
              rtl ? box.right - row.right : row.left - box.left,
              closeTo(i * across, 1),
            );
            expect(row.top - box.top, closeTo(0, 1));
          }
        }
        // The next row goes under the shortest one.
        expect(v.laneOf(3), 0);
        final first = rect(0), next = rect(3);
        expect(
          horizontal ? next.left - first.right : next.top - first.bottom,
          closeTo(0, 1),
        );
        v.dispose();
      },
    );
  }
}
