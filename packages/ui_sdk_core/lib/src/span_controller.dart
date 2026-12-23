import 'dart:async';
import 'dart:math' as math;

import 'canvas_viewport.dart';
import 'change_request.dart';
import 'controller.dart';
import 'drag_pointer.dart';
import 'number_range.dart';
import 'spans.dart';

enum SpanAction { draw, move, resize, delete }

enum SpanReason { drag, moveKey, removePress, imperative }

enum SpanEdge { start, end }

class SpanChange<T> extends ValueChange<List<TrackSpan<T>>, SpanReason> {
  SpanChange(super.value, super.reason, this.id, this.action, this.event);
  final String id;
  final SpanAction action;
  final Object? event;
}

class SpanMessage<T> {
  const SpanMessage(this.span, this.action, {this.cancelled = false});
  final TrackSpan<T> span;
  final SpanAction action;
  final bool cancelled;

  String describe([String? label]) {
    String number(double n) => n.toString().replaceFirst(RegExp(r'\.0$'), '');
    final name =
        label ?? '${span.track}, ${number(span.start)} to ${number(span.end)}';
    if (cancelled) return 'Put back $name.';
    return switch (action) {
      SpanAction.draw => 'Added $name.',
      SpanAction.delete => 'Deleted $name.',
      _ => '$name.',
    };
  }
}

/// Edits intervals on parallel tracks. A pointer drag previews one interval
/// while the owner can still update the rest. Releasing requests one change.
class SpansController<T> with ControllerNotifications {
  SpansController({
    Iterable<TrackSpan<T>> initial = const [],
    double min = 0,
    double max = 100,
    double step = 1,
    double? minSize,
    double? maxSize,
    this.vertical = true,
    this.overlap = true,
    this.controlled = false,
    this.create,
    this.clickSize,
    this.disabled,
    this.onChange,
  }) : range = NumberRange(min: min, max: max, step: step),
       minSize = math.max(minSize ?? step, step),
       maxSize = maxSize ?? max - min,
       _value = List.unmodifiable(initial) {
    if (![
          min,
          max,
          step,
          this.minSize,
          this.maxSize,
        ].every((v) => v.isFinite) ||
        max <= min ||
        step <= 0 ||
        this.maxSize < this.minSize ||
        this.minSize > max - min ||
        clickSize != null && (!clickSize!.isFinite || clickSize! <= 0)) {
      throw ArgumentError('Invalid span range, size or step.');
    }
  }

  final NumberRange range;
  final double minSize, maxSize;
  final double? clickSize;
  final bool vertical, overlap, controlled;
  final TrackSpan<T>? Function(TrackSpan<T> seed)? create;
  final bool Function(TrackSpan<T>)? disabled;
  final void Function(SpanChange<T>)? onChange;
  final _request = ChangeRequest();
  List<TrackSpan<T>> _value;
  List<TrackSpan<T>> get value => _value;
  SpanDrag<T>? _press, _draft;
  TrackSpan<T>? _candidate;
  SpanMessage<T>? _message;
  SpanMessage<T>? get message => _message;
  String? get draftId => _draft?.base.id;
  SpanAction? action(String id) => id == draftId ? _draft?.action : null;
  List<TrackSpan<T>> get spans =>
      _candidate == null ? value : _replace(_candidate!);

  TrackSpan<T>? _find(String id) =>
      value.where((span) => span.id == id).firstOrNull;
  List<TrackSpan<T>> _replace(TrackSpan<T> next) => List.unmodifiable([
    for (final span in value)
      if (span.id == next.id) next else span,
    if (_find(next.id) == null) next,
  ]);
  bool _allowed(TrackSpan<T> next) => overlap || isSpanFree(value, next);

  void syncSpans(Iterable<TrackSpan<T>> spans) {
    final next = List<TrackSpan<T>>.unmodifiable(spans);
    _request.sync(() {
      _value = next;
      final press = _press, candidate = _candidate;
      if (press == null) {
        _clear();
      } else {
        final current = _find(press.base.id);
        if (press.action != SpanAction.draw && current == null ||
            candidate != null && !_allowed(candidate)) {
          _clear();
        } else if (current != null && candidate != null) {
          _candidate = current.copyWith(
            track: candidate.track,
            start: candidate.start,
            end: candidate.end,
          );
        }
      }
      notifyListeners();
    });
  }

  void _clear() {
    _press = null;
    _draft = null;
    _candidate = null;
  }

  bool _commit(
    TrackSpan<T> span,
    SpanAction action,
    SpanReason reason,
    Object? event,
  ) {
    if (action != SpanAction.delete && !_allowed(span)) return false;
    final next = action == SpanAction.delete
        ? List<TrackSpan<T>>.unmodifiable(value.where((s) => s.id != span.id))
        : _replace(span);
    final change = SpanChange(next, reason, span.id, action, event);
    return _request.run(
      () {
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        _message = SpanMessage(span, action);
        if (controlled) {
          notifyListeners();
        } else {
          syncSpans(next);
        }
      },
    );
  }

  TrackSpan<T> _move(
    TrackSpan<T> span,
    String track,
    double start,
    double size,
  ) {
    size = size.clamp(0, range.max - range.min);
    start = start.clamp(range.min, range.max - size);
    return span.copyWith(track: track, start: start, end: start + size);
  }

  TrackSpan<T> _resize(TrackSpan<T> span, SpanEdge edge, double at) {
    if (edge == SpanEdge.start) {
      return span.copyWith(
        start: math.max(
          range.min,
          span.end - (span.end - at).clamp(minSize, maxSize),
        ),
      );
    }
    return span.copyWith(
      end: math.min(
        range.max,
        span.start + (at - span.start).clamp(minSize, maxSize),
      ),
    );
  }

  bool update(
    String id, {
    String? track,
    double? start,
    double? end,
    T? Function(T?)? updateData,
  }) {
    final span = _find(id);
    if (span == null || start?.isFinite == false || end?.isFinite == false) {
      return false;
    }
    final base = TrackSpan<T>(
      id: id,
      track: track ?? span.track,
      start: span.start,
      end: span.end,
      data: updateData == null ? span.data : updateData(span.data),
    );
    final next = start != null && end != null
        ? _move(
            base,
            base.track,
            start,
            (end - start).clamp(minSize, maxSize).toDouble(),
          )
        : start != null
        ? _resize(base, SpanEdge.start, start)
        : _resize(base, SpanEdge.end, end ?? base.end);
    final moved = next.end - next.start == span.end - span.start;
    return _commit(
      next,
      moved ? SpanAction.move : SpanAction.resize,
      SpanReason.imperative,
      null,
    );
  }

  bool remove(String id) {
    final span = _find(id);
    return span != null &&
        _commit(span, SpanAction.delete, SpanReason.imperative, null);
  }

  bool handleKey(
    String id,
    String key, {
    required List<String> tracks,
    bool rtl = false,
    bool shift = false,
    bool modified = false,
    Object? event,
  }) {
    final span = _find(id);
    if (span == null ||
        _draft != null ||
        modified ||
        disabled?.call(span) == true) {
      return false;
    }
    if (key == 'Delete' || key == 'Backspace') {
      _commit(span, SpanAction.delete, SpanReason.removePress, event);
      return true;
    }
    final logicalRight = rtl ? 'ArrowLeft' : 'ArrowRight',
        logicalLeft = rtl ? 'ArrowRight' : 'ArrowLeft';
    final forward = vertical ? 'ArrowDown' : logicalRight,
        back = vertical ? 'ArrowUp' : logicalLeft;
    late TrackSpan<T> next;
    var action = SpanAction.move;
    if (key == forward || key == back) {
      final by = key == forward ? range.step : -range.step;
      if (shift) {
        next = _resize(span, SpanEdge.end, span.end + by);
        action = SpanAction.resize;
      } else {
        next = _move(span, span.track, span.start + by, span.end - span.start);
      }
    } else {
      final after = vertical ? logicalRight : 'ArrowDown',
          before = vertical ? logicalLeft : 'ArrowUp';
      if (shift || key != after && key != before) return false;
      final index = tracks.indexOf(span.track);
      final destination = index + (key == after ? 1 : -1);
      if (index < 0 || destination < 0 || destination >= tracks.length) {
        return false;
      }
      next = span.copyWith(track: tracks[destination]);
    }
    if (next.track != span.track ||
        next.start != span.start ||
        next.end != span.end) {
      _commit(next, action, SpanReason.moveKey, event);
    }
    return true;
  }

  double _at(CanvasRect box, CanvasPoint point, bool rtl) {
    final length = vertical ? box.bottom - box.top : box.right - box.left;
    var fraction = length <= 0
        ? 0.0
        : (vertical ? point.y - box.top : point.x - box.left) / length;
    if (!vertical && rtl) fraction = 1 - fraction;
    return range.min + fraction.clamp(0, 1) * (range.max - range.min);
  }

  double valueAt(CanvasRect box, CanvasPoint point, {bool rtl = false}) =>
      range.onGrid(_at(box, point, rtl));

  SpanDrag<T>? press(
    String track,
    CanvasRect box,
    CanvasPoint point, {
    String? id,
    SpanEdge? edge,
    bool rtl = false,
    Object? event,
  }) {
    if (_press != null || _draft != null) return null;
    final at = _at(box, point, rtl);
    final start = range.onGrid(at, rounding: GridRounding.down);
    final base = id == null
        ? create?.call(
            TrackSpan(
              id: '',
              track: track,
              start: start,
              end: start + range.step,
            ),
          )
        : _find(id);
    if (base == null || id != null && disabled?.call(base) == true) return null;
    return _press = SpanDrag._(
      this,
      base,
      point,
      id == null ? start : at - base.start,
      id == null
          ? SpanAction.draw
          : edge == null
          ? SpanAction.move
          : SpanAction.resize,
      edge,
      event,
    );
  }

  void cancel() {
    if (_press == null && _draft == null) return;
    final current = _draft;
    if (current != null && current.action != SpanAction.draw) {
      _message = SpanMessage(current.base, current.action, cancelled: true);
    }
    _clear();
    notifyListeners();
  }
}

class SpanDrag<T> {
  SpanDrag._(
    this._owner,
    this.base,
    this.origin,
    this._anchor,
    this.action,
    this.edge,
    this._down,
  );
  final SpansController<T> _owner;
  final TrackSpan<T> base;
  final CanvasPoint origin;
  final double _anchor;
  final SpanAction action;
  final SpanEdge? edge;
  final Object? _down;
  Object? _lastMove;
  bool get active => identical(_owner._press, this);
  bool get dragging => identical(_owner._draft, this) && active;

  bool move(
    CanvasPoint point,
    Map<String, CanvasRect> tracks, {
    bool rtl = false,
    bool Function(String)? trackRtl,
    Object? event,
  }) {
    if (!active) return false;
    if (!dragging && !isDrag(point.x - origin.x, point.y - origin.y)) {
      return false;
    }
    final c = _owner;
    c._draft = this;
    if (event != null) _lastMove = event;
    String track = base.track;
    if (action == SpanAction.move) {
      var nearest = double.infinity;
      for (final entry in tracks.entries) {
        final box = entry.value, at = c.vertical ? point.x : point.y;
        final lo = c.vertical ? box.left : box.top,
            hi = c.vertical ? box.right : box.bottom;
        final distance = at < lo
            ? lo - at
            : at > hi
            ? at - hi
            : 0.0;
        if (distance < nearest) {
          nearest = distance;
          track = entry.key;
        }
      }
    }
    final box = tracks[track];
    if (box == null) return true;
    final at = c._at(box, point, trackRtl?.call(track) ?? rtl);
    final span = c._find(base.id) ?? base;
    late TrackSpan<T> next;
    if (action == SpanAction.draw) {
      if (at >= _anchor) {
        next = c._resize(
          base.copyWith(start: _anchor, end: _anchor),
          SpanEdge.end,
          c.range.onGrid(at, rounding: GridRounding.up),
        );
      } else {
        final end = math.min(c.range.max, _anchor + c.range.step);
        next = c._resize(
          base.copyWith(start: end, end: end),
          SpanEdge.start,
          c.range.onGrid(at, rounding: GridRounding.down),
        );
      }
    } else if (edge != null) {
      next = c._resize(span, edge!, c.range.onGrid(at));
    } else {
      next = c._move(
        span,
        track,
        c.range.onGrid(at - _anchor),
        base.end - base.start,
      );
    }
    if (c._allowed(next)) c._candidate = next;
    c.notifyListeners();
    return true;
  }

  /// Releases this surface's gesture when it unmounts without announcing a drop.
  void detach() {
    if (!active) return;
    _owner._clear();
    _owner.notifyListeners();
  }

  bool end({bool cancelled = false, Object? event}) {
    if (!active) return false;
    final c = _owner, wasDragging = dragging;
    if (cancelled) {
      c.cancel();
      return false;
    }
    c._press = null;
    var next = c._candidate;
    if (!wasDragging && action == SpanAction.draw && c.clickSize != null) {
      next = c._move(base, base.track, _anchor, c.clickSize!);
    }
    var accepted = false;
    try {
      if (next != null) {
        accepted = c._commit(
          next,
          action,
          SpanReason.drag,
          wasDragging ? _lastMove ?? event : _down,
        );
      }
      return accepted;
    } finally {
      if (identical(c._draft, this)) {
        void settle() {
          if (!identical(c._draft, this)) return;
          c._clear();
          c.notifyListeners();
        }

        if (accepted && c.controlled) {
          Timer.run(settle);
        } else {
          settle();
        }
      }
    }
  }
}
