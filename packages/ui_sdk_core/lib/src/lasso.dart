import 'dart:math' as math;

import 'canvas_viewport.dart';
import 'controller.dart';
import 'drag_pointer.dart';

/// The rectangle being drawn, relative to the surface, and what it selects.
typedef LassoDraft = ({
  double left,
  double top,
  double right,
  double bottom,
  List<String> keys,
});

/// Rectangle selection: drag on empty space and every item the rectangle
/// touches is selected. Shift adds to what was selected. The selection
/// commits once, when the pointer lifts; Escape lets go without selecting.
/// Item boxes are read once, when the press lands, so drawing measures
/// nothing.
class LassoController with ControllerNotifications {
  LassoController({
    required this.items,
    required this.selected,
    required this.set,
    this.selectable,
    this.threshold = dragThreshold,
    this.message,
    this.announce,
  });

  /// Each item's box on screen.
  final Map<String, CanvasRect> Function() items;

  /// The selection now, which Shift adds to.
  final List<String> Function() selected;

  /// Asks for a new selection.
  final bool Function(List<String> keys) set;
  final bool Function(String key)? selectable;

  /// How far, along either axis, a press moves before drawing starts.
  final double threshold;
  final String Function(int count)? message;
  final void Function(String message)? announce;

  LassoDraft? _draft;
  ({
    int pointer,
    CanvasRect surface,
    double x0,
    double y0,
    double downX,
    double downY,
    List<String> base,
    Map<String, CanvasRect> boxes,
  })?
  _press;
  bool _started = false;

  /// The rectangle being drawn, or null.
  LassoDraft? get draft => _draft;

  /// Whether a press is being followed.
  bool get active => _press != null;

  /// Whether the rectangle touches an item now.
  bool touches(String key) => _draft?.keys.contains(key) ?? false;

  void _set(LassoDraft? value) {
    _draft = value;
    notifyListeners();
  }

  /// Follows a press at screen ([x], [y]) on [surface]. A second finger's
  /// press is ignored while one runs.
  bool pointerDown(
    CanvasRect surface,
    double x,
    double y, {
    bool shift = false,
    int pointerId = 1,
    bool primary = true,
  }) {
    if (!primary) return false;
    if (_press != null) cancel();
    _press = (
      pointer: pointerId,
      surface: surface,
      x0: x - surface.left,
      y0: y - surface.top,
      downX: x,
      downY: y,
      base: shift ? List.of(selected()) : <String>[],
      boxes: {
        for (final MapEntry(:key, value: r) in items().entries)
          if (selectable?.call(key) ?? true)
            key: (
              left: r.left - surface.left,
              top: r.top - surface.top,
              right: r.right - surface.left,
              bottom: r.bottom - surface.top,
            ),
      },
    );
    _started = false;
    return true;
  }

  void pointerMove(double x, double y, {int pointerId = 1}) {
    final press = _press;
    if (press == null || pointerId != press.pointer) return;
    if (!_started) {
      if ((x - press.downX).abs() < threshold &&
          (y - press.downY).abs() < threshold) {
        return;
      }
      _started = true;
    }
    final x1 = x - press.surface.left, y1 = y - press.surface.top;
    final left = math.min(press.x0, x1),
        top = math.min(press.y0, y1),
        right = math.max(press.x0, x1),
        bottom = math.max(press.y0, y1);
    final hit = [
      for (final MapEntry(:key, value: r) in press.boxes.entries)
        if (left < r.right &&
            right > r.left &&
            top < r.bottom &&
            bottom > r.top)
          key,
    ];
    _set((
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      keys: List.unmodifiable({...press.base, ...hit}),
    ));
  }

  /// Lifting commits what the rectangle touched, once.
  void pointerUp(double x, double y, {int pointerId = 1}) {
    final press = _press;
    if (press == null || pointerId != press.pointer) return;
    if (_started) pointerMove(x, y, pointerId: pointerId);
    final draft = _draft;
    _press = null;
    if (draft == null) return;
    _set(null);
    if (set(draft.keys)) {
      final n = draft.keys.length;
      announce?.call(
        message?.call(n) ?? '$n ${n == 1 ? 'item' : 'items'} selected.',
      );
    }
  }

  void pointerCancel({int pointerId = 1}) {
    if (_press?.pointer == pointerId) cancel();
  }

  /// Escape lets go without selecting. Returns whether it handled the key,
  /// in which case the caller stops it reaching anything around.
  bool keydown(String key) {
    if (key != 'Escape' || !_started) return false;
    cancel();
    return true;
  }

  /// Lets go without selecting.
  void cancel() {
    _press = null;
    _started = false;
    if (_draft != null) _set(null);
  }
}
