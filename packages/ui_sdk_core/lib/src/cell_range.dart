import 'controller.dart';
import 'grid_focus.dart';

/// A range from the cell it started at to the cell it reaches.
typedef CellRange = ({GridCell anchor, GridCell end});

/// A range's rows and columns, from 0 and inclusive.
typedef CellBounds = ({int top, int left, int bottom, int right});

/// Why the range changed: a key, a press on a cell, a drag across cells, or
/// a call from code.
enum CellRangeReason { listNavigation, itemPress, drag, imperative }

typedef CellRangeDetails = ({CellRangeReason reason, Object? event});

/// The English message [CellRangeController] announces unless given one.
String cellRangeMessage(CellBounds bounds) {
  final rows = bounds.bottom - bounds.top + 1,
      cols = bounds.right - bounds.left + 1;
  return rows * cols == 1
      ? '1 cell selected'
      : '$rows ${rows == 1 ? 'row' : 'rows'} by '
            '$cols ${cols == 1 ? 'column' : 'columns'} selected';
}

CellBounds _boundsOf(CellRange range) => (
  top: range.anchor.row < range.end.row ? range.anchor.row : range.end.row,
  left: range.anchor.col < range.end.col ? range.anchor.col : range.end.col,
  bottom: range.anchor.row > range.end.row ? range.anchor.row : range.end.row,
  right: range.anchor.col > range.end.col ? range.anchor.col : range.end.col,
);

/// Text with tabs between cells and newlines between rows, quoted where a
/// cell holds either, as spreadsheets copy it.
///
/// A spreadsheet runs a pasted cell that starts like a formula. Pass
/// [escapeFormulas] when cells hold text from other people: it puts an
/// apostrophe before such a cell, except a plain number like `-5`. It's off by
/// default, so [textToCells] reads back the same cells.
String cellsToText(List<List<String>> rows, {bool escapeFormulas = false}) {
  final special = RegExp('[\t\n\r"]'), formula = RegExp(r'^\s*[=+\-@＝＋－＠]');
  String quote(String value) {
    final text =
        escapeFormulas && formula.hasMatch(value) && num.tryParse(value) == null
        ? "'$value"
        : value;
    return special.hasMatch(text) ? '"${text.replaceAll('"', '""')}"' : text;
  }

  return rows.map((row) => row.map(quote).join('\t')).join('\n');
}

/// Reads tab-separated text, as spreadsheets copy it, into rows of cells.
List<List<String>> textToCells(String text) {
  final rows = <List<String>>[[]];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    final next = i + 1 < text.length ? text[i + 1] : null;
    if (quoted) {
      if (char == '"' && next == '"') {
        cell.write('"');
        i++;
      } else if (char == '"') {
        quoted = false;
      } else {
        cell.write(char);
      }
    } else if (char == '"' && cell.isEmpty) {
      quoted = true;
    } else if (char == '\t') {
      rows.last.add(cell.toString());
      cell.clear();
    } else if (char == '\n' || char == '\r') {
      if (char == '\r' && next == '\n') i++;
      rows.last.add(cell.toString());
      cell.clear();
      rows.add([]);
    } else {
      cell.write(char);
    }
  }
  rows.last.add(cell.toString());
  // A copied range ends with a newline, which isn't another row.
  if (rows.length > 1 && rows.last.length == 1 && rows.last.single.isEmpty) {
    rows.removeLast();
  }
  return rows;
}

/// Selects a rectangle of cells alongside a [GridFocus], which keeps the
/// active cell, as a spreadsheet does: Shift with the arrows grows it from
/// the active cell, a drag paints it, Shift with a press stretches it, and
/// Shift or Control with Space takes whole rows or columns. It works by
/// index, so a range reaches rows that aren't rendered.
///
/// Without [set] the range is written here; with it, the owner decides and
/// writes it back through [sync].
class CellRangeController<E extends Object> with ControllerNotifications {
  CellRangeController({
    required this.grid,
    required this.rows,
    required this.cols,
    this.reveal,
    this.set,
    this.message,
    this.announce,
    CellRange? initial,
  }) : _range = initial;

  final GridFocus<E> grid;
  final int Function() rows, cols;

  /// Shows a cell the range grows to that may not be rendered.
  final void Function(GridCell cell)? reveal;

  /// Asks for a new range and returns whether it went through.
  final bool Function(CellRange? range, CellRangeDetails details)? set;

  /// What screen readers hear after the range changes from the keyboard.
  final String Function(CellBounds bounds)? message;
  final void Function(String text)? announce;

  CellRange? _range;
  final _joined = <E>{};

  /// The range, or null when only the active cell is selected.
  CellRange? get range => _range;

  /// Writes the range the owner keeps.
  void sync(CellRange? range) {
    if (range == _range) return;
    _range = range;
    notifyListeners();
  }

  bool _set(CellRange? range, CellRangeDetails details) {
    if (set case final set?) return set(range, details);
    sync(range);
    return true;
  }

  GridCell _clamp(GridCell cell) =>
      (row: cell.row.clamp(0, rows() - 1), col: cell.col.clamp(0, cols() - 1));

  CellRange _everyCell() =>
      (anchor: (row: 0, col: 0), end: (row: rows() - 1, col: cols() - 1));

  CellBounds? _boundsFor(CellRange? range) {
    if (range != null) return _boundsOf(range);
    final active = grid.active;
    return active == null
        ? null
        : (
            top: active.row,
            left: active.col,
            bottom: active.row,
            right: active.col,
          );
  }

  /// The selected rows and columns: the range, or the active cell alone, or
  /// null before the grid is entered.
  CellBounds? get bounds => _boundsFor(_range);

  /// Whether a cell is in the range.
  bool contains(GridCell cell) {
    final b = bounds;
    return b != null &&
        cell.row >= b.top &&
        cell.row <= b.bottom &&
        cell.col >= b.left &&
        cell.col <= b.right;
  }

  /// A cell's `aria-selected`, `data-selected` and `data-range-edge`, the
  /// range's sides it sits on, like `top left`.
  Map<String, String> cellAttrs(GridCell cell) {
    final range = _range;
    if (range == null || !contains(cell)) return {'aria-selected': 'false'};
    final b = _boundsOf(range);
    final edges = [
      if (cell.row == b.top) 'top',
      if (cell.col == b.right) 'right',
      if (cell.row == b.bottom) 'bottom',
      if (cell.col == b.left) 'left',
    ];
    return {
      'aria-selected': 'true',
      'data-selected': '',
      if (edges.isNotEmpty) 'data-range-edge': edges.join(' '),
    };
  }

  /// Selects a range, or null for the active cell alone.
  bool select(
    CellRange? range, {
    CellRangeReason reason = CellRangeReason.imperative,
    Object? event,
  }) {
    final next = range == null
        ? null
        : (anchor: _clamp(range.anchor), end: _clamp(range.end));
    if (next == _range) return false;
    return _set(next, (reason: reason, event: event));
  }

  /// Selects every cell, keeping the active one.
  bool selectAll({
    CellRangeReason reason = CellRangeReason.imperative,
    Object? event,
  }) => select(_everyCell(), reason: reason, event: event);

  /// Selects whole rows, from one to another.
  bool selectRows(int from, [int? to]) => select((
    anchor: (row: from, col: 0),
    end: (row: to ?? from, col: cols() - 1),
  ));

  /// Selects whole columns, from one to another.
  bool selectColumns(int from, [int? to]) => select((
    anchor: (row: 0, col: from),
    end: (row: rows() - 1, col: to ?? from),
  ));

  /// Joins a rendered cell, for focus and for finding it under a dragging
  /// pointer. Returns its cleanup.
  void Function() bind(E element, GridCell cell) {
    _joined.add(element);
    final leave = grid.bind(element, cell);
    return () {
      _joined.remove(element);
      leave();
    };
  }

  /// Handles a key and returns whether it did anything, in which case the
  /// caller prevents its default action. Shift with an arrow grows the range
  /// a cell, with [control] (Control or Command) to the grid's edge, and
  /// Shift with Home or End to the row's ends; Shift+Space takes the rows,
  /// Control+Space the columns, Control+A every cell, and Escape goes back to
  /// the active cell. Anything else moves the active cell, dropping the range.
  bool keydown(
    String key, {
    bool control = false,
    bool alt = false,
    bool shift = false,
    bool rtl = false,
    Object? event,
  }) {
    if (alt) return false;
    final active = grid.active ?? (row: 0, col: 0);
    final range = _range;
    bool done(CellRange? next) {
      if (select(next, reason: CellRangeReason.listNavigation, event: event)) {
        if (_boundsFor(next) case final b?) {
          announce?.call((message ?? cellRangeMessage)(b));
        }
      }
      return true;
    }

    if (control && !shift && key.toLowerCase() == 'a') {
      return done(_everyCell());
    }
    if (key == ' ' && shift && !control) {
      final b = range == null ? null : _boundsOf(range);
      return done((
        anchor: (row: b?.top ?? active.row, col: 0),
        end: (row: b?.bottom ?? active.row, col: cols() - 1),
      ));
    }
    if (key == ' ' && control && !shift) {
      final b = range == null ? null : _boundsOf(range);
      return done((
        anchor: (row: 0, col: b?.left ?? active.col),
        end: (row: rows() - 1, col: b?.right ?? active.col),
      ));
    }
    if (key == 'Escape' && range != null) return done(null);
    if (shift) {
      final end = range?.end ?? active;
      final lastRow = rows() - 1, lastCol = cols() - 1;
      int far(int to, int edge) => control ? edge : to;
      final GridCell? to = switch (key) {
        'ArrowUp' => (row: far(end.row - 1, 0), col: end.col),
        'ArrowDown' => (row: far(end.row + 1, lastRow), col: end.col),
        'ArrowLeft' => (
          row: end.row,
          col: far(end.col + (rtl ? 1 : -1), rtl ? lastCol : 0),
        ),
        'ArrowRight' => (
          row: end.row,
          col: far(end.col + (rtl ? -1 : 1), rtl ? 0 : lastCol),
        ),
        'Home' => control ? (row: 0, col: 0) : (row: end.row, col: 0),
        'End' =>
          control ? (row: lastRow, col: lastCol) : (row: end.row, col: lastCol),
        _ => null,
      };
      if (to != null) {
        final CellRange next = (
          anchor: range?.anchor ?? active,
          end: _clamp(to),
        );
        reveal?.call(next.end);
        return done(next.anchor == next.end ? null : next);
      }
    }
    if (!grid.keydown(
      key,
      control: control,
      alt: alt,
      shift: shift,
      rtl: rtl,
    )) {
      return false;
    }
    select(null, reason: CellRangeReason.listNavigation, event: event);
    return true;
  }

  /// Starts a range on a press of [cell]: the cell becomes active, and the
  /// returned drag paints the range to the cell under the pointer. Shift
  /// stretches the range from the active cell instead and returns null.
  CellRangeDrag<E>? press(GridCell cell, {bool shift = false, Object? event}) {
    final active = grid.active;
    if (shift && active != null) {
      select(
        (anchor: _range?.anchor ?? active, end: cell),
        reason: CellRangeReason.itemPress,
        event: event,
      );
      return null;
    }
    grid.focus(cell, reason: GridFocusReason.itemPress);
    select(null, reason: CellRangeReason.itemPress, event: event);
    return CellRangeDrag._(this, cell, event);
  }

  /// The range's text, read cell by cell, with tabs between cells and
  /// newlines between rows. [escapeFormulas] is as in [cellsToText].
  String text(
    String Function(GridCell cell) read, {
    bool escapeFormulas = false,
  }) {
    final b = bounds;
    if (b == null) return '';
    return cellsToText([
      for (var row = b.top; row <= b.bottom; row++)
        [
          for (var col = b.left; col <= b.right; col++)
            read((row: row, col: col)),
        ],
    ], escapeFormulas: escapeFormulas);
  }
}

/// A drag painting a range from the pressed cell.
class CellRangeDrag<E extends Object> {
  CellRangeDrag._(this._owner, this.from, this._event);
  final CellRangeController<E> _owner;
  final GridCell from;
  final Object? _event;

  /// Paints the range to the first joined element among [under], the
  /// elements under the pointer from the top. Returns whether one was hit.
  bool moveOver(Iterable<E> under) {
    for (final element in under) {
      if (!_owner._joined.contains(element)) continue;
      final hit = _owner.grid.placeOf(element);
      if (hit == null) continue;
      moveTo(hit);
      return true;
    }
    return false;
  }

  /// Paints the range to [cell].
  void moveTo(GridCell cell) => _owner.select(
    cell == from ? null : (anchor: from, end: cell),
    reason: CellRangeReason.drag,
    event: _event,
  );
}
