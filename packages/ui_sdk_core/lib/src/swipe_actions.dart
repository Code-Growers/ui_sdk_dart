import 'controller.dart';
import 'pointer_velocity.dart';
import 'spring.dart';

enum SwipeSide { start, end }

typedef SwipeOpen<K> = ({K key, SwipeSide side});
typedef SwipeDraft<K> = ({K key, SwipeSide side, double x, bool full});
typedef SwipeRowGeometry = ({double width, double start, double end, bool rtl});

typedef _Row = ({
  SwipeRowGeometry Function() measure,
  bool Function()? disabled,
  void Function()? focusRow,
  void Function(SwipeSide, int)? focusAction,
});

/// Coordinates action trays across rows. The renderer measures the actual
/// action widths and supplies focus targets when mounting each row.
class SwipeActionsController<K extends Object> with ControllerNotifications {
  SwipeActionsController({this.fullSwipe = .6, this.onFullSwipe});
  final double fullSwipe;
  final bool Function(K key, SwipeSide side, Object? event)? onFullSwipe;
  final _rows = <K, _Row>{};
  SwipeOpen<K>? _open;
  SwipeDraft<K>? _draft;
  SwipeDrag<K>? _drag;
  int _revision = 0;
  SwipeOpen<K>? get open => _open;
  SwipeDraft<K>? get draft => _draft;

  void Function() bindRow(
    K key, {
    required SwipeRowGeometry Function() measure,
    bool Function()? disabled,
    void Function()? focusRow,
    void Function(SwipeSide, int)? focusAction,
  }) {
    final row = (
      measure: measure,
      disabled: disabled,
      focusRow: focusRow,
      focusAction: focusAction,
    );
    _rows[key] = row;
    return () {
      if (_rows[key] != row) return;
      _rows.remove(key);
      if (_open?.key == key || _drag?.key == key || _draft?.key == key) {
        _setOpen(_open?.key == key ? null : _open);
      }
    };
  }

  static int _sign(SwipeSide side, bool rtl) =>
      (side == SwipeSide.start) != rtl ? 1 : -1;
  static SwipeSide _side(double x, bool rtl) =>
      (x > 0) != rtl ? SwipeSide.start : SwipeSide.end;
  static double _width(SwipeRowGeometry row, SwipeSide side) =>
      side == SwipeSide.start ? row.start : row.end;

  void _setOpen(SwipeOpen<K>? next) {
    _revision++;
    _drag = null;
    final changed = _draft != null || _open != next;
    _draft = null;
    _open = next;
    if (changed) notifyListeners();
  }

  double offset(K key) {
    if (_draft case final move? when move.key == key) return move.x;
    final shown = _open;
    if (shown == null || shown.key != key) return 0;
    final row = _rows[key]?.measure();
    if (row == null) return 0;
    return _sign(shown.side, row.rtl) * _width(row, shown.side);
  }

  bool show(K key, SwipeSide side, {bool focus = false}) {
    final row = _rows[key];
    if (row == null ||
        row.disabled?.call() == true ||
        _width(row.measure(), side) <= 0) {
      return false;
    }
    _setOpen((key: key, side: side));
    if (focus) row.focusAction?.call(side, 0);
    return true;
  }

  bool close({bool focus = false}) {
    final shown = _open;
    if (shown == null) return false;
    if (focus) _rows[shown.key]?.focusRow?.call();
    _setOpen(null);
    return true;
  }

  bool keydown(
    K rowKey,
    String key, {
    int actionIndex = -1,
    int actionCount = 0,
  }) {
    final row = _rows[rowKey];
    if (row == null) return false;
    final shown = _open?.key == rowKey ? _open : null;
    if (key == 'Escape' && shown != null) return close(focus: true);
    if (key != 'ArrowLeft' && key != 'ArrowRight') return false;
    final dx = key == 'ArrowRight' ? 1 : -1, rtl = row.measure().rtl;
    if (shown == null) {
      return show(rowKey, _side(dx.toDouble(), rtl), focus: true);
    }
    final towardContent = dx == _sign(shown.side, rtl);
    final next = actionIndex < 0 ? 0 : actionIndex + (rtl ? -dx : dx);
    if (actionIndex < 0 && towardContent || next < 0 || next >= actionCount) {
      if (towardContent) close(focus: true);
    } else {
      row.focusAction?.call(shown.side, next);
    }
    return true;
  }

  bool _disposed = false;

  /// Ends any swipe in progress, as when the component goes away: the row
  /// goes back, and later moves of its pointer change nothing.
  void dispose() {
    _disposed = true;
    if (_drag != null || _draft != null) _setOpen(_open);
  }

  SwipeDrag<K>? begin(
    K key, {
    required double x,
    required double y,
    required double time,
  }) {
    final row = _rows[key];
    if (_disposed ||
        _drag != null ||
        row == null ||
        row.disabled?.call() == true) {
      return null;
    }
    final geometry = row.measure();
    if (geometry.start <= 0 && geometry.end <= 0) return null;
    return _drag = SwipeDrag._(this, key, geometry, x, y, time, offset(key));
  }
}

class SwipeDrag<K extends Object> {
  SwipeDrag._(
    this._owner,
    this.key,
    this._row,
    this._x,
    this._y,
    double time,
    this._from,
  ) {
    _velocity.add(time, _x);
  }
  final SwipeActionsController<K> _owner;
  final K key;
  final SwipeRowGeometry _row;
  final double _x, _y, _from;
  final _velocity = PointerVelocity();
  bool _vertical = false;
  bool get swiping => _owner._drag == this && _owner.draft?.key == key;

  bool move(double x, double y, double time) {
    if (_owner._drag != this || _vertical) return false;
    final dx = x - _x, dy = y - _y;
    if (!swiping) {
      if (dx * dx + dy * dy < 64) return false;
      if (dy.abs() >= dx.abs()) {
        _vertical = true;
        return false;
      }
    }
    _velocity.add(time, x);
    final raw = _from + dx, side = SwipeActionsController._side(raw, _row.rtl);
    final width = _row.width > 0 ? _row.width : 1.0;
    final room = SwipeActionsController._width(_row, side);
    final canPerform = room > 0 && _owner.onFullSwipe != null;
    final limit = canPerform ? width : room;
    final offset = raw.abs() > limit
        ? raw.sign * (limit + rubberBand(raw.abs() - limit, width))
        : raw;
    _owner._draft = (
      key: key,
      side: side,
      x: offset,
      full: canPerform && raw.abs() >= width * _owner.fullSwipe,
    );
    _owner.notifyListeners();
    return true;
  }

  void end(double time, {bool cancelled = false, Object? event}) {
    if (_owner._drag != this) return;
    _owner._drag = null;
    final draft = _owner.draft;
    if (draft == null) {
      if (!cancelled && !_vertical && _from != 0) _owner.close();
      return;
    }
    final row = _owner._rows[key];
    if (row == null || row.disabled?.call() == true) {
      _owner._setOpen(null);
      return;
    }
    final revision = _owner._revision;
    final performed =
        !cancelled &&
        draft.full &&
        _owner.onFullSwipe?.call(key, draft.side, event) == true;
    if (revision != _owner._revision) return;
    final room = SwipeActionsController._width(row.measure(), draft.side);
    final velocity = cancelled ? 0.0 : _velocity.velocity(time);
    final opening = velocity.abs() >= .3
        ? velocity.sign == draft.x.sign
        : draft.x.abs() >= room / 2;
    _owner._setOpen(
      !performed && opening && room > 0 && draft.x != 0
          ? (key: key, side: draft.side)
          : null,
    );
  }
}
