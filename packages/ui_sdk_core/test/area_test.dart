import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('both axes snap and the last accepted input names a single commit', () {
    final commits = <AreaChange>[];
    final c = AreaController(
      x: const AreaAxis(min: -10, max: 10, step: 2, label: 'Pan'),
      y: const AreaAxis(max: 100, step: 5, label: 'Gain'),
      onChange: (e) {
        if (e.value.y == 95) e.cancel();
      },
      onCommit: commits.add,
    );
    final drag = c.beginDrag(c.pointAt(20, 40, 100, 100, rtl: true))!;
    expect(c.value, (x: 6.0, y: 60.0));
    expect(drag.move((x: 0, y: 95)), false);
    drag.end(event: 'up');
    expect(commits.single.reason, AreaReason.trackPress);
    expect(commits.single.event, 'up');
    final second = c.beginDrag(c.value)!;
    expect(second.move((x: 3, y: 46)), true);
    expect(c.description, 'Pan 70%, Gain 45%');
    c.disabled = true;
    second.end();
    expect(commits.length, 2);
    expect(commits.last.reason, AreaReason.drag);
    expect(c.beginDrag(c.value), isNull);
  });
  test('keyboard uses logical x, upward y, and the controlled owner value', () {
    final commits = <AreaChange>[];
    late AreaController c;
    c = AreaController(
      initial: (x: .5, y: .5),
      controlled: true,
      onChange: (e) {
        if (e.value.x >= .5) {
          c.syncValue(e.value);
        } else {
          e.cancel();
        }
      },
      onCommit: commits.add,
    );
    expect(c.key('ArrowRight', rtl: true), true);
    expect(commits, isEmpty);
    expect(c.key('ArrowLeft', rtl: true, shift: true, event: 'key'), true);
    expect(c.value.x, .6);
    expect(commits.single.event, 'key');
    c.key('PageUp');
    expect(c.value.y, .6);
    c.key('End');
    expect(c.value, (x: 1.0, y: .6));
    expect(c.key('ArrowUp', modified: true), false);
    expect(c.pointAt(5, 5, 0, 0), (x: 0.0, y: 0.0));
    final drag = c.beginDrag(c.value)!;
    drag.detach();
    drag.end();
    expect(commits.length, 3);
  });
}
