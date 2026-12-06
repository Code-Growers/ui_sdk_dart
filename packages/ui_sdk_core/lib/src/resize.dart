import 'dart:math' as math;

import 'canvas_viewport.dart';
import 'change_request.dart';
import 'controller.dart';
import 'drag_pointer.dart';
import 'move.dart';

typedef ResizeBox = ({double x, double y, double width, double height});
typedef BoxSize = ({double width, double height});

bool _validBox(ResizeBox box) =>
    box.x.isFinite &&
    box.y.isFinite &&
    box.width.isFinite &&
    box.width >= 0 &&
    box.height.isFinite &&
    box.height >= 0;

enum BoxResizeReason { drag, resizeKey, imperative }

enum ResizeHandle {
  n,
  e,
  s,
  w,
  ne,
  nw,
  se,
  sw,
  move;

  bool get west => this == w || this == nw || this == sw;
  bool get east => this == e || this == ne || this == se;
  bool get north => this == n || this == ne || this == nw;
  bool get south => this == s || this == se || this == sw;
  String get cursor => switch (this) {
    n || s => 'ns-resize',
    e || w => 'ew-resize',
    ne || sw => 'nesw-resize',
    nw || se => 'nwse-resize',
    move => 'move',
  };
}

class ResizeLimits {
  const ResizeLimits({
    this.bounds,
    this.min = (width: 1, height: 1),
    this.max = (width: double.infinity, height: double.infinity),
    this.aspect,
  });
  final CanvasRect? bounds;
  final BoxSize min, max;
  final double? aspect;
}

/// Drags a box by one handle, keeping its opposite edge or corner anchored.
/// With an aspect ratio, an edge handle grows the other axis around its center.
ResizeBox resizeBox(
  ResizeBox from,
  ResizeHandle handle,
  double dx,
  double dy, {
  ResizeLimits limits = const ResizeLimits(),
  double? keepAspect,
}) {
  final area = limits.bounds,
      left = area?.left ?? double.negativeInfinity,
      top = area?.top ?? double.negativeInfinity,
      right = area?.right ?? double.infinity,
      bottom = area?.bottom ?? double.infinity;
  if (handle == ResizeHandle.move) {
    return (
      x: (from.x + dx)
          .clamp(left, math.max(left, right - from.width))
          .toDouble(),
      y: (from.y + dy)
          .clamp(top, math.max(top, bottom - from.height))
          .toDouble(),
      width: from.width,
      height: from.height,
    );
  }
  final anchorX = handle.west ? from.x + from.width : from.x;
  final anchorY = handle.north ? from.y + from.height : from.y;
  final roomX = math.min(
    limits.max.width,
    handle.west ? anchorX - left : right - anchorX,
  );
  final roomY = math.min(
    limits.max.height,
    handle.north ? anchorY - top : bottom - anchorY,
  );
  var width =
      from.width +
      (handle.west
          ? -dx
          : handle.east
          ? dx
          : 0);
  var height =
      from.height +
      (handle.north
          ? -dy
          : handle.south
          ? dy
          : 0);
  final ratio = limits.aspect ?? keepAspect;
  final horizontal = handle.west || handle.east,
      vertical = handle.north || handle.south;
  if (ratio != null && ratio.isFinite && ratio > 0) {
    final widthLeads = from.width > 0 && from.height > 0
        ? (width / from.width - 1).abs() >= (height / from.height - 1).abs()
        : width >= height * ratio;
    if (!horizontal || vertical && !widthLeads) width = height * ratio;
    final midX = from.x + from.width / 2, midY = from.y + from.height / 2;
    final fitX = horizontal
        ? roomX
        : math.min(limits.max.width, 2.0 * math.min(midX - left, right - midX));
    final fitY = vertical
        ? roomY
        : math.min(
            limits.max.height,
            2.0 * math.min(midY - top, bottom - midY),
          );
    final minWidth = math.max(limits.min.width, limits.min.height * ratio);
    width = math.min(math.max(width, minWidth), math.min(fitX, fitY * ratio));
    height = width / ratio;
  } else {
    width = width
        .clamp(limits.min.width, math.max(limits.min.width, roomX))
        .toDouble();
    height = height
        .clamp(limits.min.height, math.max(limits.min.height, roomY))
        .toDouble();
  }
  return (
    x: handle.west
        ? anchorX - width
        : handle.east
        ? anchorX
        : from.x + (from.width - width) / 2,
    y: handle.north
        ? anchorY - height
        : handle.south
        ? anchorY
        : from.y + (from.height - height) / 2,
    width: width,
    height: height,
  );
}

class ResizeDraft {
  ResizeDraft(
    this.key,
    this.handle,
    this.box, {
    Iterable<SnapGuide> guides = const [],
  }) : guides = List.unmodifiable(guides);
  final String key;
  final ResizeHandle handle;
  final ResizeBox box;
  final List<SnapGuide> guides;

  String describe(String label) {
    String number(double n) =>
        n == n.truncateToDouble() ? n.toInt().toString() : n.toString();
    return handle == ResizeHandle.move
        ? '$label moved to ${number(box.x)}, ${number(box.y)}.'
        : '$label resized to ${number(box.width)} by ${number(box.height)}.';
  }
}

class ResizeController with ControllerNotifications {
  ResizeController({
    Map<String, ResizeBox> initial = const {},
    this.limits,
    this.scale,
    this.disabled,
    this.snap,
    this.onDraftChange,
    this.onChange,
    this.controlled = false,
    this.step = 1,
    this.largeStep,
  }) : _boxes = Map.unmodifiable(initial) {
    if (!step.isFinite ||
        step <= 0 ||
        largeStep != null && (!largeStep!.isFinite || largeStep! <= 0)) {
      throw ArgumentError('Resize steps must be positive and finite');
    }
  }

  final ResizeLimits Function(String key)? limits;
  final bool Function(String key)? disabled;
  final double Function()? scale;
  final ({ResizeBox box, List<SnapGuide> guides}) Function(
    ResizeDraft proposed,
    DragModifiers modifiers,
  )?
  snap;
  final void Function(ResizeDraft? draft)? onDraftChange;
  final void Function(ValueChange<Map<String, ResizeBox>, BoxResizeReason>)?
  onChange;
  final bool controlled;
  final double step;
  final double? largeStep;
  final _request = ChangeRequest();
  Map<String, ResizeBox> _boxes;
  Map<String, ResizeBox> get boxes => _boxes;
  ResizeDraft? _draft, _lastResize;
  ResizeDraft? get draft => _draft;
  ResizeDraft? get lastResize => _lastResize;
  ResizeBox? box(String key) => _draft?.key == key ? _draft!.box : _boxes[key];
  ({
    String key,
    ResizeHandle handle,
    ResizeBox from,
    CanvasPoint origin,
    bool drawing,
  })?
  _press;

  void syncBoxes(Map<String, ResizeBox> boxes) {
    final next = Map<String, ResizeBox>.unmodifiable(boxes);
    _request.sync(() {
      _boxes = next;
      notifyListeners();
    });
  }

  bool resizeTo(
    String key,
    ResizeBox box, {
    ResizeHandle handle = ResizeHandle.se,
    BoxResizeReason reason = BoxResizeReason.imperative,
  }) {
    if (box == _boxes[key] || !_validBox(box)) return false;
    final change = ValueChange(
      Map<String, ResizeBox>.unmodifiable({..._boxes, key: box}),
      reason,
    );
    return _request.run(
      () {
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (!controlled) _boxes = change.value;
        _lastResize = ResizeDraft(key, handle, box);
        notifyListeners();
      },
    );
  }

  bool resizeBy(
    String key,
    ResizeHandle handle,
    double dx,
    double dy, {
    BoxResizeReason reason = BoxResizeReason.imperative,
  }) {
    final from = _boxes[key];
    if (from == null || disabled?.call(key) == true) return false;
    return resizeTo(
      key,
      resizeBox(
        from,
        handle,
        dx,
        dy,
        limits: limits?.call(key) ?? const ResizeLimits(),
      ),
      handle: handle,
      reason: reason,
    );
  }

  bool handleKey(
    String key,
    ResizeHandle handle,
    String pressed, {
    DragModifiers modifiers = const DragModifiers(),
  }) {
    if (modifiers.alt || modifiers.control || modifiers.meta) return false;
    final large = largeStep ?? step * 10;
    final vertical = handle == ResizeHandle.n || handle == ResizeHandle.s;
    final horizontal = handle == ResizeHandle.e || handle == ResizeHandle.w;
    if (horizontal || vertical) {
      // Page Up moves a vertical edge up and grows a box from either side.
      final growth = switch (pressed) {
        'Home' => double.negativeInfinity,
        'End' => double.infinity,
        'PageUp' => handle == ResizeHandle.s ? -large : large,
        'PageDown' => handle == ResizeHandle.s ? large : -large,
        _ => null,
      };
      if (growth != null) {
        final from = _boxes[key];
        if (from == null || disabled?.call(key) == true) return false;
        final delta = handle.west || handle.north ? -growth : growth;
        final box = resizeBox(
          from,
          handle,
          horizontal ? delta : 0,
          vertical ? delta : 0,
          limits: limits?.call(key) ?? const ResizeLimits(),
        );
        if (!_validBox(box)) return false;
        resizeTo(key, box, handle: handle, reason: BoxResizeReason.resizeKey);
        return true;
      }
    }
    final by = modifiers.shift ? large : step;
    final delta = switch (pressed) {
      'ArrowLeft' => (x: -by, y: 0.0),
      'ArrowRight' => (x: by, y: 0.0),
      'ArrowUp' => (x: 0.0, y: -by),
      'ArrowDown' => (x: 0.0, y: by),
      _ => null,
    };
    if (delta == null ||
        delta.x != 0 && vertical ||
        delta.y != 0 && horizontal) {
      return false;
    }
    resizeBy(key, handle, delta.x, delta.y, reason: BoxResizeReason.resizeKey);
    return true;
  }

  bool beginDrag(String key, ResizeHandle handle, CanvasPoint screen) {
    final from = _boxes[key];
    if (from == null || _press != null || disabled?.call(key) == true) {
      return false;
    }
    _press = (
      key: key,
      handle: handle,
      from: from,
      origin: screen,
      drawing: false,
    );
    return true;
  }

  bool beginDrawing(String key, CanvasPoint at, CanvasPoint screen) {
    if (_press != null || disabled?.call(key) == true) return false;
    _press = (
      key: key,
      handle: ResizeHandle.se,
      from: (x: at.x, y: at.y, width: 0, height: 0),
      origin: screen,
      drawing: true,
    );
    return true;
  }

  void _publish(ResizeDraft? draft) {
    _draft = draft;
    onDraftChange?.call(draft);
    notifyListeners();
  }

  bool updateDrag(
    CanvasPoint screen, {
    DragModifiers modifiers = const DragModifiers(),
  }) {
    final press = _press;
    if (press == null) return false;
    final screenX = screen.x - press.origin.x,
        screenY = screen.y - press.origin.y;
    if (_draft == null) {
      if (!isDrag(screenX, screenY)) return false;
      _publish(ResizeDraft(press.key, press.handle, press.from));
      if (_press != press) return false;
    }
    final zoom = scale?.call() ?? 1;
    if (!zoom.isFinite || zoom <= 0) return false;
    final dx = screenX / zoom, dy = screenY / zoom;
    final handle = press.drawing
        ? (dy < 0
              ? (dx < 0 ? ResizeHandle.nw : ResizeHandle.ne)
              : (dx < 0 ? ResizeHandle.sw : ResizeHandle.se))
        : press.handle;
    final box = resizeBox(
      press.from,
      handle,
      dx,
      dy,
      limits: limits?.call(press.key) ?? const ResizeLimits(),
      keepAspect: modifiers.shift
          ? (press.drawing ? 1 : press.from.width / press.from.height)
          : null,
    );
    final proposed = ResizeDraft(press.key, handle, box);
    final snapped = snap?.call(proposed, modifiers);
    if (_press != press || !_validBox(snapped?.box ?? box)) return false;
    _publish(
      snapped == null
          ? proposed
          : ResizeDraft(press.key, handle, snapped.box, guides: snapped.guides),
    );
    return true;
  }

  bool endDrag({bool cancel = false}) {
    _press = null;
    final last = _draft;
    if (last == null) return false;
    _publish(null);
    if (cancel) return false;
    double rounded(double value) => (value / step + .5).floor() * step;
    final box = last.box;
    return resizeTo(
      last.key,
      (
        x: rounded(box.x),
        y: rounded(box.y),
        width: rounded(box.width),
        height: rounded(box.height),
      ),
      handle: last.handle,
      reason: BoxResizeReason.drag,
    );
  }
}
