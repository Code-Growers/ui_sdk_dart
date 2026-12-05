import 'dart:async';

/// A cell by its zero-based row and column.
typedef GridCell = ({int row, int col});

/// Why the active cell moved.
enum GridFocusReason { listNavigation, itemPress, imperative }

typedef GridMoveDetails = ({
  GridCell? from,
  GridFocusReason reason,
  bool shift,
});

/// Moves one tab stop through a grid by row and column, following the
/// WAI-ARIA grid pattern. Arrows move one cell, Home and End reach the row's
/// ends, and with Control or Command the first and last enabled cells. Page
/// Up and Page Down move [pageSize] rows. Navigation works by index, so focus
/// can move to an unrendered row: [reveal] shows it and focus lands when its
/// element binds.
class GridFocus<E extends Object> {
  GridFocus({
    required this.rows,
    required this.cols,
    required this.focusElement,
    this.pageSize,
    this.disabled,
    this.reveal,
    this.onMove,
    this.isConnected,
    this.tabStopKey,
    GridCell? initial,
  }) : _active = initial;

  final int Function() rows, cols;
  final int Function()? pageSize;
  final bool Function(GridCell cell)? disabled;
  final void Function(GridCell cell)? reveal;
  final void Function(GridCell cell, GridMoveDetails details)? onMove;

  /// Moves platform focus to a bound element.
  final void Function(E element) focusElement;

  /// Whether a bound element is still rendered. Defaults to true.
  final bool Function(E element)? isConnected;

  /// What [disabled] depends on, like the owner's options, compared by
  /// identity. With it the first enabled cell is searched once until it,
  /// [rows] or [cols] change, so rendering every cell scans the grid once.
  /// Without it [firstAllowed] searches on every call.
  final Object? Function()? tabStopKey;

  ({Object? key, int rows, int cols, GridCell? cell})? _first;

  GridCell? _active, _pending;
  final _cells = <E, GridCell>{};

  /// The active cell, or null before the grid is entered.
  GridCell? get active => _active;

  bool allowed(GridCell cell) =>
      cell.row >= 0 &&
      cell.col >= 0 &&
      cell.row < rows() &&
      cell.col < cols() &&
      disabled?.call(cell) != true;

  /// The first enabled cell in row order, which holds the tab stop before
  /// the grid is entered.
  GridCell? get firstAllowed {
    final r = rows(), c = cols();
    final key = tabStopKey?.call(), first = _first;
    if (tabStopKey != null &&
        first != null &&
        identical(first.key, key) &&
        first.rows == r &&
        first.cols == c) {
      return first.cell;
    }
    GridCell? found;
    search:
    for (var row = 0; row < r; row++) {
      for (var col = 0; col < c; col++) {
        if (allowed((row: row, col: col))) {
          found = (row: row, col: col);
          break search;
        }
      }
    }
    if (tabStopKey != null) _first = (key: key, rows: r, cols: c, cell: found);
    return found;
  }

  /// Whether [cell] holds the grid's single tab stop.
  bool isTabStop(GridCell cell) => (_active ?? firstAllowed) == cell;

  /// Where a bound element currently is.
  GridCell? placeOf(E element) => _cells[element];

  GridCell _step(GridCell cell, int dr, int dc) {
    var next = (row: cell.row + dr, col: cell.col + dc);
    while (next.row >= 0 &&
        next.col >= 0 &&
        next.row < rows() &&
        next.col < cols()) {
      if (allowed(next)) return next;
      next = (row: next.row + dr, col: next.col + dc);
    }
    return cell;
  }

  // The first or last enabled cell, searched row by row, since the first or
  // last row may be partly disabled.
  GridCell? _end(bool forward) {
    final r = rows(), col = forward ? -1 : cols();
    for (var i = 0; i < r; i++) {
      final row = forward ? i : r - 1 - i;
      final cell = _step((row: row, col: col), 0, forward ? 1 : -1);
      if (cell.col != col) return cell;
    }
    return null;
  }

  E? _elementAt(GridCell cell) {
    E? found;
    for (final MapEntry(:key, :value) in _cells.entries) {
      if (value == cell) found = key;
    }
    return found;
  }

  void _focusCell(GridCell cell) {
    final element = _elementAt(cell);
    if (element != null && isConnected?.call(element) != false) {
      _pending = null;
      focusElement(element);
    } else {
      _pending = cell;
    }
  }

  /// Joins a rendered cell, or moves an already bound element to [cell]. The
  /// newest binding wins when two elements claim one cell. Returns a cleanup.
  void Function() bind(E element, GridCell cell) {
    _cells.remove(element);
    _cells[element] = cell;
    if (_pending == cell) {
      scheduleMicrotask(() {
        if (_pending == cell) _focusCell(cell);
      });
    }
    return () {
      if (_cells[element] == cell) _cells.remove(element);
    };
  }

  /// Makes [cell] active and focuses it, revealing it first.
  bool focus(
    GridCell cell, {
    GridFocusReason reason = GridFocusReason.imperative,
    bool shift = false,
  }) {
    if (!allowed(cell)) return false;
    final from = _active;
    _active = cell;
    reveal?.call(cell);
    _focusCell(cell);
    if (from != cell) {
      onMove?.call(cell, (from: from, reason: reason, shift: shift));
    }
    return true;
  }

  /// Handles a key and returns whether focus moved, in which case the caller
  /// prevents the key's default action. [control] is Control, and [meta]
  /// Command on a Mac, which acts as Control.
  bool keydown(
    String key, {
    bool control = false,
    bool meta = false,
    bool alt = false,
    bool shift = false,
    bool rtl = false,
  }) {
    if (alt) return false;
    control = control || meta;
    final from = _active ?? firstAllowed;
    if (from == null) return false;
    final page = pageSize?.call() ?? 10;
    final lastRow = rows() - 1, lastCol = cols() - 1;
    final GridCell? to = switch (key) {
      'ArrowUp' when !control => _step(from, -1, 0),
      'ArrowDown' when !control => _step(from, 1, 0),
      'ArrowLeft' when !control => _step(from, 0, rtl ? 1 : -1),
      'ArrowRight' when !control => _step(from, 0, rtl ? -1 : 1),
      'Home' => control ? _end(true) : _step((row: from.row, col: -1), 0, 1),
      'End' =>
        control ? _end(false) : _step((row: from.row, col: lastCol + 1), 0, -1),
      'PageUp' => _step(
        (row: (from.row - page < 0 ? 0 : from.row - page) + 1, col: from.col),
        -1,
        0,
      ),
      'PageDown' => _step(
        (
          row: (from.row + page > lastRow ? lastRow : from.row + page) - 1,
          col: from.col,
        ),
        1,
        0,
      ),
      _ => null,
    };
    if (to == null) return false;
    return focus(to, reason: GridFocusReason.listNavigation, shift: shift);
  }
}
