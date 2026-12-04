import 'dart:math' as math;

import 'change_request.dart';
import 'controller.dart';
import 'drag_pointer.dart';

typedef CanvasPoint = ({double x, double y});
typedef CanvasRect = ({double left, double top, double right, double bottom});
typedef CanvasView = ({double x, double y, double zoom});

enum ViewportReason {
  wheel,
  drag,
  pinch,
  zoomKey,
  focusIn,
  findInPage,
  imperative,
}

/// Margins in screen pixels around the canvas bounds passed to fit or reveal.
class ViewportPadding {
  const ViewportPadding({
    this.left = 0,
    this.top = 0,
    this.right = 0,
    this.bottom = 0,
  });
  const ViewportPadding.all(double value)
    : left = value,
      top = value,
      right = value,
      bottom = value;
  final double left, top, right, bottom;
}

/// Pans and zooms a canvas whose surface is measured in screen coordinates.
class CanvasViewportController with ControllerNotifications {
  CanvasViewportController({
    CanvasView initial = (x: 0, y: 0, zoom: 1),
    this.minZoom = 0.1,
    this.maxZoom = 4,
    this.controlled = false,
    this.onChange,
  }) {
    if (!minZoom.isFinite ||
        !maxZoom.isFinite ||
        minZoom <= 0 ||
        maxZoom < minZoom) {
      throw ArgumentError('Invalid viewport zoom limits');
    }
    _view = _bounded(initial);
  }

  final double minZoom, maxZoom;
  final bool controlled;
  final void Function(ValueChange<CanvasView, ViewportReason>)? onChange;
  final _request = ChangeRequest();
  late CanvasView _view;
  CanvasView get view => _view;
  CanvasRect Function()? _surface;

  /// Supplies current screen bounds, including any scroll or layout movement.
  /// The returned callback releases this surface when its renderer unmounts.
  void Function() bindSurface(CanvasRect Function() bounds) {
    _surface = bounds;
    return () {
      if (identical(_surface, bounds)) _surface = null;
    };
  }

  CanvasRect get _bounds =>
      _surface?.call() ?? (left: 0, top: 0, right: 0, bottom: 0);

  CanvasView _bounded(CanvasView value) {
    if (!value.x.isFinite || !value.y.isFinite || !value.zoom.isFinite) {
      throw ArgumentError.value(value, 'viewport');
    }
    return (
      x: value.x,
      y: value.y,
      zoom: value.zoom.clamp(minZoom, maxZoom).toDouble(),
    );
  }

  void _apply(CanvasView next) {
    if (_view == next) return;
    _view = next;
    notifyListeners();
  }

  void syncViewport(CanvasView value) {
    final next = _bounded(value);
    _request.sync(() => _apply(next));
  }

  bool setViewport(
    CanvasView value, {
    ViewportReason reason = ViewportReason.imperative,
  }) {
    final next = _bounded(value);
    if (_view == next) return false;
    return _request.run(
      () {
        final change = ValueChange(next, reason);
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (!controlled) _apply(next);
      },
    );
  }

  CanvasPoint toCanvas(CanvasPoint screen) {
    final bounds = _bounds;
    return (
      x: (screen.x - bounds.left - view.x) / view.zoom,
      y: (screen.y - bounds.top - view.y) / view.zoom,
    );
  }

  CanvasPoint toScreen(CanvasPoint point) {
    final bounds = _bounds;
    return (
      x: bounds.left + view.x + point.x * view.zoom,
      y: bounds.top + view.y + point.y * view.zoom,
    );
  }

  CanvasRect rectOf(CanvasRect screen) {
    final bounds = _bounds;
    return (
      left: (screen.left - bounds.left - view.x) / view.zoom,
      right: (screen.right - bounds.left - view.x) / view.zoom,
      top: (screen.top - bounds.top - view.y) / view.zoom,
      bottom: (screen.bottom - bounds.top - view.y) / view.zoom,
    );
  }

  CanvasRect get visible {
    final bounds = _bounds;
    return (
      left: -view.x / view.zoom,
      top: -view.y / view.zoom,
      right: (bounds.right - bounds.left - view.x) / view.zoom,
      bottom: (bounds.bottom - bounds.top - view.y) / view.zoom,
    );
  }

  bool panBy(
    double dx,
    double dy, {
    ViewportReason reason = ViewportReason.imperative,
  }) => setViewport((
    x: view.x + dx,
    y: view.y + dy,
    zoom: view.zoom,
  ), reason: reason);

  bool zoomTo(
    double zoom, {
    CanvasPoint? at,
    ViewportReason reason = ViewportReason.imperative,
  }) {
    final box = _bounds;
    final px = at == null ? (box.right - box.left) / 2 : at.x - box.left;
    final py = at == null ? (box.bottom - box.top) / 2 : at.y - box.top;
    if (!zoom.isFinite) throw ArgumentError.value(zoom, 'zoom');
    final next = zoom.clamp(minZoom, maxZoom).toDouble(),
        factor = next / view.zoom;
    return setViewport((
      x: px - (px - view.x) * factor,
      y: py - (py - view.y) * factor,
      zoom: next,
    ), reason: reason);
  }

  bool zoomBy(
    double factor, {
    CanvasPoint? at,
    ViewportReason reason = ViewportReason.imperative,
  }) => zoomTo(view.zoom * factor, at: at, reason: reason);

  bool fit(
    CanvasRect rect, {
    ViewportPadding padding = const ViewportPadding.all(32),
    double maxZoom = 1,
    ViewportReason reason = ViewportReason.imperative,
  }) {
    final box = _bounds;
    final roomX = box.right - box.left - padding.left - padding.right;
    final roomY = box.bottom - box.top - padding.top - padding.bottom;
    final width = math.max(1.0, rect.right - rect.left);
    final height = math.max(1.0, rect.bottom - rect.top);
    final zoom = math
        .min(maxZoom, math.min(roomX / width, roomY / height))
        .clamp(minZoom, this.maxZoom)
        .toDouble();
    return setViewport((
      x: padding.left + roomX / 2 - (rect.left + width / 2) * zoom,
      y: padding.top + roomY / 2 - (rect.top + height / 2) * zoom,
      zoom: zoom,
    ), reason: reason);
  }

  bool reveal(
    CanvasRect rect, {
    ViewportPadding padding = const ViewportPadding.all(24),
    ViewportReason reason = ViewportReason.focusIn,
  }) {
    final seen = visible, zoom = view.zoom;
    double shift(double low, double high, double from, double to) {
      if (high - low > to - from) return (from + to - low - high) / 2;
      if (low < from) return from - low;
      return high > to ? to - high : 0;
    }

    return panBy(
      shift(
            rect.left,
            rect.right,
            seen.left + padding.left / zoom,
            seen.right - padding.right / zoom,
          ) *
          zoom,
      shift(
            rect.top,
            rect.bottom,
            seen.top + padding.top / zoom,
            seen.bottom - padding.bottom / zoom,
          ) *
          zoom,
      reason: reason,
    );
  }
}

/// Tracks a surface drag or pinch in screen coordinates. Lifting one finger
/// starts a new drag from the remaining finger and the current viewport.
class CanvasViewportGesture {
  CanvasViewportGesture(this.controller);
  final CanvasViewportController controller;
  final _pointers = <int, CanvasPoint>{};
  late CanvasView _startView;
  late CanvasPoint _startCenter, _anchor;
  double _startDistance = 0;
  bool _dragged = false;
  bool get dragging => _dragged;
  bool get active => _pointers.isNotEmpty;

  CanvasPoint get _center {
    var x = 0.0, y = 0.0;
    for (final point in _pointers.values) {
      x += point.x;
      y += point.y;
    }
    return (x: x / _pointers.length, y: y / _pointers.length);
  }

  double get _distance {
    if (_pointers.length < 2) return 0;
    final a = _pointers.values.first, b = _pointers.values.elementAt(1);
    final dx = b.x - a.x, dy = b.y - a.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  void _start() {
    _startCenter = _center;
    _startDistance = _distance;
    _startView = controller.view;
    _anchor = controller.toCanvas(_startCenter);
  }

  void down(int id, CanvasPoint point) {
    _pointers[id] = point;
    _start();
  }

  bool move(int id, CanvasPoint point) {
    if (!_pointers.containsKey(id)) return false;
    _pointers[id] = point;
    final center = _center;
    final dx = center.x - _startCenter.x, dy = center.y - _startCenter.y;
    _dragged |= _pointers.length > 1 || isDrag(dx, dy);
    if (_pointers.length > 1 && _startDistance > 0) {
      final zoom = (_startView.zoom * _distance / _startDistance)
          .clamp(controller.minZoom, controller.maxZoom)
          .toDouble();
      final box = controller._bounds;
      return controller.setViewport((
        x: center.x - box.left - _anchor.x * zoom,
        y: center.y - box.top - _anchor.y * zoom,
        zoom: zoom,
      ), reason: ViewportReason.pinch);
    }
    return controller.setViewport((
      x: _startView.x + dx,
      y: _startView.y + dy,
      zoom: _startView.zoom,
    ), reason: ViewportReason.drag);
  }

  /// Returns true if this release completes a drag and its click should be consumed.
  bool up(int id) {
    if (_pointers.remove(id) == null) return false;
    if (active) {
      _start();
      return false;
    }
    final dragged = _dragged;
    _dragged = false;
    return dragged;
  }

  void cancel() {
    _pointers.clear();
    _dragged = false;
  }
}
