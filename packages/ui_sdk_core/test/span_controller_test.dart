import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

const tracks = <String, CanvasRect>{
  'M': (left: 0, top: 0, right: 100, bottom: 100),
  'T': (left: 120, top: 0, right: 220, bottom: 100),
};
const meeting = TrackSpan<String>(
  id: 'a',
  track: 'M',
  start: 10,
  end: 30,
  data: 'Team',
);
final order = tracks.keys.toList();
CanvasPoint at(double x, double y) => (x: x, y: y);

void main() {
  test('drawing uses outer grid edges and a click uses its own duration', () {
    final changes = <SpanChange<String>>[];
    final c = SpansController<String>(
      step: 5,
      clickSize: 20,
      create: (s) =>
          TrackSpan(id: 'a', track: s.track, start: s.start, end: s.end),
      onChange: changes.add,
    );
    final first = c.press('M', tracks['M']!, at(10, 27), event: 'press')!;
    expect(first.move(at(12, 28), tracks), false);
    first.end();
    expect(changes.single.event, 'press');
    expect(c.value.single.start, 25);
    expect(c.value.single.end, 45);
    c.remove('a');
    final reverse = c.press('T', tracks['T']!, at(134, 81))!;
    reverse.move(at(134, 62), tracks, event: 'move');
    expect(c.value, isEmpty);
    expect(c.spans.single.start, 60);
    expect(c.spans.single.end, 85);
    expect(c.action('a'), SpanAction.draw);
    reverse.end(event: 'release');
    expect(changes.last.event, 'move');
    expect(c.value.single.track, 'T');
    expect(reverse.end(), false);
  });
  test('moving across tracks rebases unrelated edits and refuses overlaps', () {
    final c = SpansController<String>(initial: [meeting], overlap: false);
    final drag = c.press('M', tracks['M']!, at(10, 16), id: 'a')!;
    drag.move(at(170, 46), tracks);
    expect((c.spans.single.track, c.spans.single.start), ('T', 40));
    final neighbor = TrackSpan<String>(id: 'b', track: 'T', start: 65, end: 75);
    c.syncSpans([meeting, neighbor]);
    drag.move(at(170, 56), tracks);
    expect(c.spans.first.start, 40);
    drag.end();
    expect(c.value.length, 2);
    expect(c.value.first.end, 60);
    final edge = c.press(
      'T',
      tracks['T']!,
      at(120, 60),
      id: 'a',
      edge: SpanEdge.end,
    )!;
    edge.move(at(120, 64), tracks);
    expect(c.spans.first.end, 64);
    c.syncSpans([c.value.first, neighbor.copyWith(start: 61)]);
    expect(edge.active, false);
    expect(edge.end(), false);
    expect(c.value.first.end, 60);
  });
  test(
    'a controlled drop waits one task for its owner and a veto removes the preview',
    () async {
      late SpansController<String> c;
      late SpanChange<String> request;
      var veto = false;
      c = SpansController(
        initial: [meeting],
        controlled: true,
        onChange: (e) {
          request = e;
          if (veto) {
            c.syncSpans(e.value);
            e.cancel();
          }
        },
      );
      SpanDrag<String> move() =>
          c.press('M', tracks['M']!, at(10, 15), id: 'a')!
            ..move(at(12, 25), tracks);
      move().end();
      expect(c.value.first.start, 10);
      expect(c.spans.first.start, 20);
      await Future<void>.delayed(Duration.zero);
      expect(c.draftId, isNull);
      move().end();
      c.syncSpans(request.value);
      expect(c.draftId, isNull);
      expect(c.value.first.start, 20);
      veto = true;
      expect(move().end(), false);
      expect(c.draftId, isNull);
      final drag = move();
      c.syncSpans([]);
      expect(drag.end(), false);
    },
  );
  test(
    'keyboard respects RTL track order, resizes fixed edges and labels a cancellation',
    () {
      final c = SpansController<String>(
        initial: [meeting],
        minSize: 5,
        maxSize: 25,
        step: 5,
      );
      bool key(String name, {bool shift = false}) =>
          c.handleKey('a', name, tracks: order, rtl: true, shift: shift);
      expect(key('ArrowLeft'), true);
      expect(c.value.single.track, 'T');
      expect(key('ArrowDown', shift: true), true);
      expect(c.value.single.end, 35);
      expect(c.update('a', start: 90), true);
      expect(c.value.single.start, 30);
      final drag = c.press(
        'T',
        tracks['T']!,
        at(150, 30),
        id: 'a',
        edge: SpanEdge.start,
      )!;
      drag.move(at(150, 0), tracks);
      expect(c.spans.first.start, 10);
      drag.end(cancelled: true);
      expect(c.message!.describe('Team'), 'Put back Team.');
      expect(c.value.first.start, 30);
      expect(key('Backspace'), true);
      expect(c.value, isEmpty);
      expect(c.message!.describe('Team'), 'Deleted Team.');
    },
  );
}
