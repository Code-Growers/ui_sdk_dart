import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('update keeps a span within its size limits and names its action', () {
    final actions = <SpanAction>[];
    SpansController<String> make() => SpansController<String>(
      min: 0,
      max: 1440,
      step: 15,
      minSize: 30,
      maxSize: 120,
      initial: const [TrackSpan(id: 'a', track: 'M', start: 540, end: 570)],
      onChange: (e) => actions.add(e.action),
    );
    (double, double) at(SpansController<String> c) =>
        (c.value.single.start, c.value.single.end);

    var c = make()..update('a', start: 540, end: 900);
    expect(at(c), (540, 660));
    c = make()..update('a', start: 600, end: 615);
    expect(at(c), (600, 630));

    actions.clear();
    make()
      ..update('a', end: 600)
      ..update('a', start: 510)
      ..update('a', start: 600, end: 690)
      ..update('a', start: 600, end: 660);
    expect(actions, [
      SpanAction.resize,
      SpanAction.resize,
      SpanAction.move,
      SpanAction.resize,
    ]);
  });
}
