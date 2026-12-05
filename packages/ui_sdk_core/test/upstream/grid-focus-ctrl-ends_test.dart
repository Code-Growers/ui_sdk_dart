import 'package:test/test.dart';
// GridFocus is not exported from the package library yet.
import 'package:ui_sdk_core/src/grid_focus.dart';

/// Ports of the pinned upstream grid-focus-ctrl-ends.test.ts cases: a
/// 3-column grid of [count] cells, with the cells before [start] and from
/// [count] on disabled.
GridCell? press(String key, GridCell from, int count, [int start = 0]) {
  final grid = GridFocus<Object>(
    rows: () => (count / 3).ceil(),
    cols: () => 3,
    focusElement: (_) {},
    disabled: (c) => c.row * 3 + c.col < start || c.row * 3 + c.col >= count,
    initial: from,
  );
  grid.keydown(key, control: true);
  return grid.active;
}

void main() {
  test("Control+End reaches the last cell when the last row isn't full", () {
    expect(press('End', (row: 0, col: 0), 13), (row: 4, col: 0));
  });

  test(
    'Control+Home reaches the first cell when the first row starts late',
    () {
      expect(press('Home', (row: 3, col: 2), 12, 2), (row: 0, col: 2));
    },
  );

  test(
    'Control+Home and Control+End still reach the corners of a full grid',
    () {
      expect(press('Home', (row: 2, col: 1), 9), (row: 0, col: 0));
      expect(press('End', (row: 0, col: 1), 9), (row: 2, col: 2));
    },
  );
}
