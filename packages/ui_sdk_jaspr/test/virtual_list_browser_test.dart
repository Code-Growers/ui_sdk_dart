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
}
