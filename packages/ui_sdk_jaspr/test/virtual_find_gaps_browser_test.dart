@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Ported from virtualizer-find.test.ts. Upstream connects stand-in layers to
// a scroller by hand and binds row text through `findableText` slots; here
// SdkVirtualList renders the rows and the stand-ins itself, so the cases
// check what the page holds: every row's text once, in row order, and a
// match kept where the browser highlights it.

String _label(int index) => 'Row $index${index % 100 == 0 ? ' needle' : ''}';

Future<void> _frame() {
  final done = Completer<void>();
  web.window.requestAnimationFrame(((num _) => done.complete()).toJS);
  return done.future;
}

class _Rows {
  _Rows(this.v);
  final Virtualizer v;
  web.HTMLElement get el =>
      web.document.getElementById('rows')! as web.HTMLElement;

  /// The stand-ins in the page, in document order.
  List<web.HTMLElement> standIns() {
    final nodes = el.querySelectorAll('[data-findable], [data-findable-found]');
    return [
      for (var i = 0; i < nodes.length; i++) nodes.item(i) as web.HTMLElement,
    ];
  }

  web.HTMLElement? standIn(int index) =>
      standIns().where((node) => node.textContent == _label(index)).firstOrNull;

  web.HTMLElement? row(int index) =>
      el.querySelector('[data-virtual-key="k$index"]') as web.HTMLElement?;

  /// Row numbers of rows and stand-ins in document order, each counted once.
  List<int> order() {
    final nodes = el.querySelectorAll(
      '[data-virtual-key], [data-findable], [data-findable-found]',
    );
    final seen = <int>[];
    for (var i = 0; i < nodes.length; i++) {
      final text = (nodes.item(i) as web.Element).textContent ?? '';
      final index = int.parse(RegExp(r'Row (\d+)').firstMatch(text)!.group(1)!);
      if (!seen.contains(index)) seen.add(index);
    }
    return seen;
  }

  Future<void> scrollTo(num top) async {
    el.scrollTop = top;
    el.dispatchEvent(web.Event('scroll'));
    await pumpEventQueue();
  }
}

Future<_Rows> _list(
  ClientTester tester, {
  bool findable = true,
  int count = 1000,
}) async {
  final v = Virtualizer(
    keys: [for (var i = 0; i < count; i++) 'k$i'],
    estimate: (_) => 20,
    overscan: 2,
  );
  tester.pumpComponent(
    SdkVirtualList(
      id: 'rows',
      label: 'Rows',
      controller: v,
      extent: 100,
      findable: findable ? _label : null,
      itemBuilder: (item) => div(
        attributes: {'style': 'height:20px'},
        [.text(_label(item.index))],
      ),
    ),
  );
  await pumpEventQueue();
  await _frame();
  await pumpEventQueue();
  return _Rows(v);
}

final _all = List.generate(1000, (i) => i);

/// Rows whose text comes from data that can change, rendered again on demand.
class _DataRows extends StatefulComponent {
  const _DataRows(this.v, this.findable);
  final Virtualizer v;
  final bool findable;
  static late _DataRowsState state;
  @override
  State<_DataRows> createState() => _DataRowsState();
}

class _DataRowsState extends State<_DataRows> {
  List<(String, String)> data = [
    for (var i = 0; i < 1000; i++)
      ('Row $i', i % 100 == 0 ? 'needle' : 'plain'),
  ];
  void set(List<(String, String)> next) {
    setState(() => data = next);
    component.v.replaceKeys([for (var i = 0; i < next.length; i++) 'k$i']);
  }

  @override
  void initState() {
    super.initState();
    _DataRows.state = this;
  }

  @override
  Component build(BuildContext context) => SdkVirtualList(
    id: 'rows',
    label: 'Rows',
    controller: component.v,
    extent: 100,
    findable: component.findable ? (i) => '${data[i].$1} ${data[i].$2}' : null,
    itemBuilder: (item) => div(
      attributes: {'style': 'height:20px'},
      [
        span(attributes: {'data-part': '0'}, [.text(data[item.index].$1)]),
        .text(' '),
        span(attributes: {'data-part': '1'}, [.text(data[item.index].$2)]),
      ],
    ),
  );
}

Future<_Rows> _dataList(ClientTester tester, {bool findable = true}) async {
  final v = Virtualizer(
    keys: [for (var i = 0; i < 1000; i++) 'k$i'],
    estimate: (_) => 20,
    overscan: 2,
  );
  tester.pumpComponent(_DataRows(v, findable));
  await pumpEventQueue();
  await _frame();
  await pumpEventQueue();
  return _Rows(v);
}

List<String?> _slots(web.Element row) => [
  row.querySelector('[data-part="0"]')?.textContent,
  row.querySelector('[data-part="1"]')?.textContent,
];

void main() {
  group('findable rows', () {
    testClient(
      'stand-ins sit before and after the rows in row order, and rendered rows have none',
      (tester) async {
        final rows = await _list(tester);
        expect(rows.order(), _all);
        for (final node in rows.standIns()) {
          expect(node.getAttribute('hidden'), 'until-found');
        }
        await rows.scrollTo(4000);
        expect(rows.order(), _all);
        expect(rows.standIns(), hasLength(1000 - rows.v.items.length));
        for (final item in rows.v.items) {
          expect(rows.standIn(item.index), isNull);
        }
      },
    );

    testClient(
      'the order holds through small scrolls both ways and a run of matches',
      (tester) async {
        final rows = await _list(tester);
        for (final top in [
          0, 30, 75, 140, 200, 1990, 2060, 2100, 2040, 1980, 150, 90, 20, //
        ]) {
          await rows.scrollTo(top);
          expect(rows.order(), _all, reason: 'at ${top}px');
        }
        // Every eighth row, as the find bar would step through them.
        for (var index = 16; index <= 400; index += 8) {
          final target = rows.standIn(index);
          if (target == null) continue;
          target.dispatchEvent(
            web.Event('beforematch', web.EventInit(bubbles: true)),
          );
          await pumpEventQueue();
          await _frame();
          expect(
            target.hasAttribute('data-findable-found'),
            isTrue,
            reason: 'after matching $index',
          );
          expect(target.isConnected, isTrue);
          expect(
            target.previousElementSibling,
            rows.row(index),
            reason: 'after matching $index',
          );
          expect(rows.order(), _all, reason: 'after matching $index');
        }
      },
    );

    testClient(
      'without the option, connect adds no layers, and nothing loads',
      (tester) async {
        final rows = await _list(tester, findable: false);
        expect(rows.standIns(), isEmpty);
        expect(rows.el.querySelector('[hidden]'), isNull);
      },
    );

    testClient(
      'a match scrolls the list to the row, marks it found, then moves its stand-in into the row',
      (tester) async {
        final rows = await _list(tester);
        final match = rows.standIn(500)!;
        match.dispatchEvent(
          web.Event('beforematch', web.EventInit(bubbles: true)),
        );
        // Row 500 starts at 10000px; centered in 100px of scroller.
        expect(rows.el.scrollTop, 9960);
        expect(rows.v.items.where((item) => item.found).single.index, 500);
        await pumpEventQueue();
        expect(rows.row(500)!.hasAttribute('data-found'), isTrue);
        // Clear and over the row, where the browser highlights the match.
        expect(match.isConnected, isTrue);
        expect(match.hasAttribute('hidden'), isFalse);
        expect(match.style.position, 'absolute');
        expect(match.style.opacity, '0');
        expect(match.style.top, '10000px');
        expect(match.style.height, '20px');
        final box = match.getBoundingClientRect();
        final row = rows.row(500)!.getBoundingClientRect();
        expect(box.top, closeTo(row.top, 0.5));
        // Out of view again, it's an ordinary stand-in in its place, and
        // nothing is found.
        await rows.scrollTo(0);
        expect(match.isConnected, isTrue);
        expect(match.getAttribute('hidden'), 'until-found');
        expect(match.hasAttribute('data-findable-found'), isFalse);
        expect(match.style.opacity, '');
        expect(rows.v.items.any((item) => item.found), isFalse);
      },
    );

    testClient(
      'pressing in the list ends the found row and puts its stand-in back',
      (tester) async {
        final rows = await _list(tester);
        final match = rows.standIn(300)!;
        match.dispatchEvent(
          web.Event('beforematch', web.EventInit(bubbles: true)),
        );
        await pumpEventQueue();
        await _frame();
        rows.el.dispatchEvent(web.Event('pointerdown'));
        await pumpEventQueue();
        expect(rows.v.items.any((item) => item.found), isFalse);
        expect(rows.row(300)!.hasAttribute('data-found'), isFalse);
        expect(match.isConnected, isFalse);
        await rows.scrollTo(0);
        expect(rows.standIn(300)!.getAttribute('hidden'), 'until-found');
      },
    );

    testClient(
      'refresh keeps the stand-ins and changes only the text that changed, and rebuilds when the count does',
      (tester) async {
        final rows = await _dataList(tester);
        final before = rows.standIns()[500];
        final text = before.firstChild;
        rows.v.replaceKeys(rows.v.keys);
        await pumpEventQueue();
        expect(rows.standIns()[500], before);
        _DataRows.state.set([for (var i = 0; i < 1000; i++) ('Row $i', 'new')]);
        await pumpEventQueue();
        expect(rows.standIns()[500], before);
        expect(before.firstChild, text);
        expect(before.textContent, endsWith(' new'));
        _DataRows.state.set([for (var i = 0; i < 2000; i++) ('Row $i', 'new')]);
        await pumpEventQueue();
        expect(rows.standIns(), hasLength(2000 - rows.v.items.length));
        expect(rows.standIns().last.textContent, 'Row 1999 new');
      },
    );
  });

  group('findableText slots', () {
    testClient(
      "rendered rows show their text through their slots, and every row's text is in the page once",
      (tester) async {
        final rows = await _dataList(tester);
        expect(_slots(rows.row(0)!), ['Row 0', 'needle']);
        expect(rows.order(), _all);
        await rows.scrollTo(4000);
        expect(rows.order(), _all);
        for (final item in rows.v.items) {
          expect(
            rows.standIns().where(
              (node) => node.textContent!.startsWith('Row ${item.index} '),
            ),
            isEmpty,
          );
        }
      },
    );

    testClient(
      "a match moves the matched text into the row's slots on the next frame",
      (tester) async {
        final rows = await _dataList(tester);
        final match = rows.standIns().firstWhere(
          (node) => node.textContent!.startsWith('Row 500 '),
        );
        final matchedText = match.firstChild;
        match.dispatchEvent(
          web.Event('beforematch', web.EventInit(bubbles: true)),
        );
        expect(rows.v.items.where((item) => item.found).single.index, 500);
        await pumpEventQueue();
        await _frame();
        // The matched text stays where the browser highlighted it, over the row.
        expect(match.firstChild, matchedText);
        expect(match.previousElementSibling, rows.row(500));
        expect(_slots(rows.row(500)!), ['Row 500', 'needle']);
      },
    );

    testClient(
      'a ref that runs again with the same element keeps its text where it is',
      (tester) async {
        final rows = await _dataList(tester);
        final slot = rows.row(3)!.querySelector('[data-part="0"]')!;
        final node = slot.firstChild;
        final records = <JSAny?>[];
        final watch = web.MutationObserver(
          ((
            JSArray<web.MutationRecord> found,
            web.MutationObserver _,
          ) => records.addAll(found.toDart)).toJS,
        );
        watch.observe(slot, web.MutationObserverInit(childList: true));
        addTearDown(() => watch.disconnect());
        rows.v.replaceKeys(rows.v.keys);
        await pumpEventQueue();
        records.addAll(watch.takeRecords().toDart);
        expect(records, isEmpty);
        expect(slot.firstChild, node);
      },
    );

    for (final findable in [true, false]) {
      testClient(
        "refresh shows the rows' new text in their slots, with or without the layers (findable=$findable)",
        (tester) async {
          final rows = await _dataList(tester, findable: findable);
          _DataRows.state.set([
            for (var i = 0; i < 1000; i++) ('Item $i', 'changed'),
          ]);
          await pumpEventQueue();
          expect(_slots(rows.row(1)!), ['Item 1', 'changed']);
        },
      );

      testClient(
        "filtering bound rows out and refreshing doesn't read past the end (findable=$findable)",
        (tester) async {
          final rows = await _dataList(tester, findable: findable);
          _DataRows.state.set([('Only', 'left')]);
          await pumpEventQueue();
          expect([for (final item in rows.v.items) item.index], [0]);
          expect(_slots(rows.row(0)!), ['Only', 'left']);
          expect(rows.standIns(), isEmpty);
        },
      );
    }

    testClient(
      'rows that scroll away give their text back even when the framework never runs the cleanup',
      (tester) async {
        final rows = await _dataList(tester);
        expect(_slots(rows.row(1)!)[0], 'Row 1');
        await rows.scrollTo(8000);
        expect(rows.row(1), isNull);
        expect(
          rows
              .standIns()
              .where((node) => node.textContent!.startsWith('Row 1 '))
              .single
              .textContent,
          'Row 1 plain',
        );
        await rows.scrollTo(0);
        expect(_slots(rows.row(1)!)[0], 'Row 1');
      },
    );

    testClient('without the layers, slots show plain text', (tester) async {
      final rows = await _dataList(tester, findable: false);
      expect(_slots(rows.row(2)!), ['Row 2', 'plain']);
    });
  });
}
