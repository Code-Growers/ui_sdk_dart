import 'canvas_viewport.dart';
import 'change_request.dart';
import 'controller.dart';

typedef SnapGuide = ({double x1, double y1, double x2, double y2});

enum MoveReason { drag, moveKey, imperative }

class DragModifiers {
  const DragModifiers({
    this.alt = false,
    this.control = false,
    this.meta = false,
    this.shift = false,
  });
  final bool alt, control, meta, shift;
}

class MoveOffset {
  const MoveOffset(this.dx, this.dy, {this.guides = const []});
  final double dx, dy;
  final List<SnapGuide> guides;
}

class MoveDraft extends MoveOffset {
  MoveDraft(this.keys, MoveOffset offset)
    : super(offset.dx, offset.dy, guides: List.unmodifiable(offset.guides));
  final List<String> keys;
}

/// Moves one item or a selection. Pointer movement previews a draft; a drop
/// asks for all resulting positions in one change.
class MoveController with ControllerNotifications {
  MoveController({
    Map<String, CanvasPoint> initial = const {},
    this.group,
    this.disabled,
    this.bounds,
    this.scale,
    this.snap,
    this.step = 1,
    this.largeStep,
    this.onDraftChange,
    this.onChange,
    this.controlled = false,
  }) : _positions = Map.unmodifiable(initial) {
    if (!step.isFinite ||
        step <= 0 ||
        largeStep != null && (!largeStep!.isFinite || largeStep! <= 0)) {
      throw ArgumentError('Move steps must be positive and finite');
    }
  }

  final Iterable<String> Function(String key)? group;
  final bool Function(String key)? disabled;
  final CanvasRect? Function(String key)? bounds;
  final double Function()? scale;
  final MoveOffset Function(
    MoveOffset offset,
    List<String> keys,
    DragModifiers modifiers,
  )?
  snap;
  final void Function(MoveDraft? draft)? onDraftChange;
  final void Function(ValueChange<Map<String, CanvasPoint>, MoveReason>)?
  onChange;
  final double step;
  final double? largeStep;
  final bool controlled;
  final _request = ChangeRequest();
  Map<String, CanvasPoint> _positions;
  Map<String, CanvasPoint> get positions => _positions;
  MoveDraft? _draft;
  MoveDraft? get draft => _draft;
  String? _pressed;
  CanvasPoint? _origin;

  void syncPositions(Map<String, CanvasPoint> positions) {
    final next = Map<String, CanvasPoint>.unmodifiable(positions);
    _request.sync(() {
      _positions = next;
      notifyListeners();
    });
  }

  List<String> _group(String key) => List.unmodifiable(
    (group?.call(key) ?? [key])
        .where((id) => disabled?.call(id) != true)
        .toSet(),
  );

  bool moveBy(
    Iterable<String> keys,
    double dx,
    double dy, {
    MoveReason reason = MoveReason.imperative,
  }) {
    if (!dx.isFinite || !dy.isFinite) return false;
    final next = Map.of(_positions);
    final grid = reason == MoveReason.imperative ? 1.0 : step;
    // At halfway values the web grid rounds toward positive infinity.
    double rounded(double value) => (value / grid + .5).floor() * grid;
    var changed = false;
    for (final key in keys) {
      final at = _positions[key] ?? (x: 0.0, y: 0.0);
      var x = rounded(at.x + dx), y = rounded(at.y + dy);
      final limit = bounds?.call(key);
      if (limit != null) {
        x = x.clamp(limit.left, limit.right).toDouble();
        y = y.clamp(limit.top, limit.bottom).toDouble();
      }
      next[key] = (x: x, y: y);
      changed |= next[key] != _positions[key];
    }
    if (!changed) return false;
    final change = ValueChange(
      Map<String, CanvasPoint>.unmodifiable(next),
      reason,
    );
    return _request.run(
      () {
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (!controlled) {
          _positions = change.value;
          notifyListeners();
        }
      },
    );
  }

  bool moveTo(String key, CanvasPoint point) {
    final at = _positions[key] ?? (x: 0.0, y: 0.0);
    return moveBy([key], point.x - at.x, point.y - at.y);
  }

  bool handleKey(
    String key,
    String pressed, {
    bool alt = false,
    bool shift = false,
  }) {
    if (pressed == 'Escape' && _pressed != null) {
      endDrag(cancel: true);
      return true;
    }
    if (!alt || disabled?.call(key) == true) return false;
    final by = shift ? (largeStep ?? step * 10) : step;
    final delta = switch (pressed) {
      'ArrowLeft' => (x: -by, y: 0.0),
      'ArrowRight' => (x: by, y: 0.0),
      'ArrowUp' => (x: 0.0, y: -by),
      'ArrowDown' => (x: 0.0, y: by),
      _ => null,
    };
    if (delta == null) return false;
    moveBy(_group(key), delta.x, delta.y, reason: MoveReason.moveKey);
    return true;
  }

  void _publish(MoveDraft? next) {
    _draft = next;
    onDraftChange?.call(next);
    notifyListeners();
  }

  bool beginDrag(String key, CanvasPoint screen) {
    if (_pressed != null || disabled?.call(key) == true) return false;
    _origin = screen;
    _pressed = key;
    return true;
  }

  bool updateDrag(
    CanvasPoint screen, {
    DragModifiers modifiers = const DragModifiers(),
  }) {
    final origin = _origin, key = _pressed;
    if (origin == null || key == null) return false;
    final dx = screen.x - origin.x, dy = screen.y - origin.y;
    if (_draft == null) {
      if (dx.abs() < 3 && dy.abs() < 3) return false;
      _publish(MoveDraft(_group(key), const MoveOffset(0, 0)));
    }
    final current = _draft;
    if (current == null) return false;
    final zoom = scale?.call() ?? 1;
    if (!zoom.isFinite || zoom <= 0) return false;
    final offset = MoveOffset(dx / zoom, dy / zoom);
    final snapped = snap?.call(offset, current.keys, modifiers) ?? offset;
    if (!identical(_draft, current) ||
        !snapped.dx.isFinite ||
        !snapped.dy.isFinite)
      return false;
    _publish(MoveDraft(current.keys, snapped));
    return true;
  }

  /// Clears the draft before committing. A click or cancellation leaves
  /// previously committed positions intact.
  bool endDrag({bool cancel = false}) {
    _pressed = null;
    _origin = null;
    final last = _draft;
    if (last == null) return false;
    _publish(null);
    if (cancel || last.dx == 0 && last.dy == 0) return false;
    return moveBy(last.keys, last.dx, last.dy, reason: MoveReason.drag);
  }
}
