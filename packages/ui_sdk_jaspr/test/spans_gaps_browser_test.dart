@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Ports of the pinned upstream editor-blocks.test.ts `createSpans` pointer
/// cases the Jaspr span board carries out. A track is 100px tall over the
/// range 0 to 100, so a pixel is a unit.

web.HTMLElement _get(String selector) =>
    web.document.querySelector(selector)! as web.HTMLElement;

void _send(String type, web.EventTarget target, double y) {
  final track = _get('[data-span-track=mon]').getBoundingClientRect();
  target.dispatchEvent(
    web.PointerEvent(
      type,
      {
            'bubbles': true,
            'cancelable': true,
            'isPrimary': true,
            'pointerType': 'pen',
            'pointerId': 1,
            'buttons': type == 'pointerdown' || type == 'pointermove' ? 1 : 0,
            'clientX': track.left + 50,
            'clientY': track.top + y,
          }.jsify()
          as web.PointerEventInit,
    ),
  );
}

void main() {
  const standup = TrackSpan<String>(id: 'a', track: 'mon', start: 40, end: 50);

  void board(
    ClientTester tester,
    SpansController<String> c, {
    List<String>? heard,
  }) => tester.pumpComponent(
    SdkSpanBoard(
      label: 'Week',
      controller: c,
      tracks: const ['mon', 'tue'],
      trackStyle: (_) => 'width:100px;height:100px',
      autoScroll: false,
      message: (message) {
        final text = message.describe(message.span.id);
        heard?.add(text);
        return text;
      },
      spanBuilder: (s) => span([.text(s.id)]),
    ),
  );

  testClient(
    'a press on a span that bubbles to its track still moves the span',
    (tester) async {
      final c = SpansController<String>(initial: const [standup], step: 5);
      board(tester, c);
      await pumpEventQueue();
      // The press lands on the span and bubbles to its track.
      _send('pointerdown', _get('[data-span-id=a]'), 45);
      _send('pointermove', web.document, 67);
      _send('pointerup', web.document, 67);
      await pumpEventQueue();
      final moved = c.value.single;
      expect((moved.track, moved.start, moved.end), ('mon', 60, 70));
    },
  );

  testClient('a press the browser takes over for a scroll makes no span', (
    tester,
  ) async {
    final changes = <SpanChange<String>>[];
    var made = 0;
    final c = SpansController<String>(
      step: 5,
      clickSize: 10,
      create: (s) => TrackSpan(
        id: 'new-${++made}',
        track: s.track,
        start: s.start,
        end: s.end,
      ),
      onChange: changes.add,
    );
    board(tester, c);
    await pumpEventQueue();
    final mon = _get('[data-span-track=mon]');
    _send('pointerdown', mon, 62);
    _send('pointercancel', web.document, 62);
    await pumpEventQueue();
    expect(changes, isEmpty);
    expect(c.value, isEmpty);
    // A tap on the still-empty track then makes one span of the default size.
    _send('pointerdown', mon, 62);
    _send('pointerup', web.document, 62);
    await pumpEventQueue();
    expect(changes, hasLength(1));
    expect(c.value, hasLength(1));
  });

  testClient(
    'a press on a span the browser takes over says nothing and changes nothing',
    (tester) async {
      final heard = <String>[];
      final changes = <SpanChange<String>>[];
      final c = SpansController<String>(
        initial: const [standup],
        step: 5,
        onChange: changes.add,
      );
      board(tester, c, heard: heard);
      await pumpEventQueue();
      _send('pointerdown', _get('[data-span-id=a]'), 45);
      _send('pointercancel', web.document, 45);
      await pumpEventQueue();
      expect(heard, isEmpty);
      expect(changes, isEmpty);
      expect(c.draftId, isNull);
      expect(c.value.single, standup);
    },
  );
}
