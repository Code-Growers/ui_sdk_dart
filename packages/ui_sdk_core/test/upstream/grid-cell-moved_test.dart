import 'package:test/test.dart';
// GridFocus is not exported from the package library yet.
import 'package:ui_sdk_core/src/grid_focus.dart';

/// Ports of the pinned upstream grid-cell-moved.test.ts cases. Strings stand
/// in for the rendered cell elements, and [focused] for document focus.
void main() {
  test('a cell moved to another row is reached there by the arrow keys', () {
    String? focused;
    final grid = GridFocus<String>(
      rows: () => 3,
      cols: () => 1,
      focusElement: (element) => focused = element,
    );
    void render(List<String> order) {
      for (final (row, id) in order.indexed) {
        grid.bind(id, (row: row, col: 0));
      }
    }

    render(['a', 'b', 'c']);
    grid.focus(grid.placeOf('a')!, reason: GridFocusReason.itemPress);
    grid.keydown('ArrowDown');
    expect(focused, 'b');

    // Sorted descending: the same elements, at new rows.
    render(['c', 'b', 'a']);
    grid.focus(grid.placeOf('c')!, reason: GridFocusReason.itemPress);
    expect(focused, 'c');
    grid.keydown('ArrowDown');
    expect(focused, 'b');
    grid.keydown('ArrowDown');
    expect(focused, 'a');
  });

  test('when two elements claim one cell, the newest bind wins', () {
    String? focused;
    final grid = GridFocus<String>(
      rows: () => 3,
      cols: () => 1,
      focusElement: (element) => focused = element,
    );
    const cell = (row: 1, col: 0);
    grid.bind('a', cell);
    grid.bind('b', cell);
    grid.bind('a', cell);
    grid.focus(cell);
    expect(focused, 'a');
  });
}
