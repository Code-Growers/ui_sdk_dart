import 'dart:async';
import 'dart:math' as math;
import 'controller.dart';

enum ScrollAreaType { auto, always, scroll, hover }

enum ScrollAreaAxis { x, y }

/// A wheel delta in pixels. Firefox reports mouse wheels in lines
/// ([mode] 1), and some devices in pages ([mode] 2), so a wheel forwarded from
/// a scrollbar scrolls as far as it would over the content.
double wheelPixels(double delta, int mode, double lineHeight, double page) =>
    switch (mode) {
      1 => delta * lineHeight,
      2 => delta * page,
      _ => delta,
    };

/// Whether a key pressed in the viewport asks to scroll toward the start,
/// which lets go of the end. Not while [editing] a text field, where the keys
/// move the caret instead.
bool scrollsTowardStart(String key, bool shiftKey, bool editing) =>
    !editing &&
    (const {'ArrowUp', 'PageUp', 'Home'}.contains(key) ||
        key == ' ' && shiftKey);

class ScrollAreaMetrics {
  const ScrollAreaMetrics({
    this.offset = 0,
    this.viewport = 0,
    this.content = 0,
  });
  final double offset, viewport, content;
  double get maxOffset => math.max(0, content - viewport);
  bool get overflows => maxOffset >= 1;
  double get before => overflows ? offset.clamp(0, maxOffset) : 0;
  double get after => overflows ? maxOffset - before : 0;
  double get progress => overflows ? before / maxOffset : 0;
  double get page => math.max(1, (viewport * 0.875).roundToDouble());
  ({double size, double offset}) thumb(double track, {double? atOffset}) {
    if (track <= 0 || content <= 0) return (size: 0, offset: 0);
    final size = math.min(track, math.max(16.0, track * viewport / content));
    final fraction = atOffset == null || !overflows
        ? progress
        : atOffset.clamp(0, maxOffset) / maxOffset;
    return (size: size, offset: (track - size) * fraction);
  }

  double dragged(double start, double delta, double track) {
    final travel = track - thumb(track).size;
    return travel <= 0
        ? start
        : (start + delta / travel * maxOffset).clamp(0, maxOffset);
  }

  double atPoint(double point, double track) {
    final t = thumb(track);
    return dragged(0, point - t.size / 2, track);
  }

  int pageDirection(double point, double track, {double? atOffset}) {
    final t = thumb(track, atOffset: atOffset);
    if (point < t.offset) return -1;
    if (point > t.offset + t.size) return 1;
    return 0;
  }

  double pageAt(double point, double track) =>
      (before + pageDirection(point, track) * page).clamp(0, maxOffset);

  bool same(ScrollAreaMetrics other) =>
      offset == other.offset &&
      viewport == other.viewport &&
      content == other.content;
}

class ScrollAreaController with ControllerNotifications {
  ScrollAreaController({
    ScrollAreaType type = ScrollAreaType.hover,
    Duration hideDelay = const Duration(milliseconds: 600),
    bool stickToEnd = false,
  }) : _following = stickToEnd,
       _type = type,
       _hideDelay = hideDelay,
       _stickToEnd = stickToEnd;
  ScrollAreaType _type;
  Duration _hideDelay;
  bool _stickToEnd;
  ScrollAreaType get type => _type;
  Duration get hideDelay => _hideDelay;
  bool get stickToEnd => _stickToEnd;

  void configure({
    ScrollAreaType? type,
    Duration? hideDelay,
    bool? stickToEnd,
  }) {
    if ((type == null || type == _type) &&
        (hideDelay == null || hideDelay == _hideDelay) &&
        (stickToEnd == null || stickToEnd == _stickToEnd)) {
      return;
    }
    final follow = stickToEnd != null && stickToEnd != _stickToEnd;
    _type = type ?? _type;
    _hideDelay = hideDelay ?? _hideDelay;
    if (follow) _following = _stickToEnd = stickToEnd;
    for (final timer in _hideTimers.values) {
      timer.cancel();
    }
    _hideTimers.clear();
    _signals();
    if (follow && _following) scrollToEnd();
    notifyListeners();
  }

  ScrollAreaMetrics _x = const ScrollAreaMetrics(),
      _y = const ScrollAreaMetrics();
  ScrollAreaMetrics metrics(ScrollAreaAxis axis) =>
      axis == ScrollAreaAxis.x ? _x : _y;
  ScrollAreaAxis get mainAxis =>
      _x.overflows && !_y.overflows ? ScrollAreaAxis.x : ScrollAreaAxis.y;
  bool get atStart => metrics(mainAxis).before < 1;
  bool get atEnd => metrics(mainAxis).after < 1;
  bool _following, _hovering = false;
  bool get sticking => stickToEnd && _following;
  bool get hovering => _hovering;
  ScrollAreaAxis? _dragging;
  ScrollAreaAxis? get dragging => _dragging;
  final _scrolling = <ScrollAreaAxis>{}, _visible = <ScrollAreaAxis>{};
  final _hideTimers = <ScrollAreaAxis, Timer>{},
      _idleTimers = <ScrollAreaAxis, Timer>{};
  bool scrolling(ScrollAreaAxis axis) => _scrolling.contains(axis);
  bool visible(ScrollAreaAxis axis) =>
      type == ScrollAreaType.always ||
      metrics(axis).overflows &&
          (type == ScrollAreaType.auto || _visible.contains(axis));
  void Function(ScrollAreaAxis axis, double offset)? _move;
  void Function(ScrollAreaAxis, double)? _animate;
  void attach(
    void Function(ScrollAreaAxis, double) move, {
    void Function(ScrollAreaAxis, double)? animate,
  }) {
    _move = move;
    _animate = animate;
  }

  void detach(void Function(ScrollAreaAxis, double) move) {
    if (_move != move) return;
    _move = null;
    _animate = null;
    for (final t in [..._hideTimers.values, ..._idleTimers.values]) {
      t.cancel();
    }
    _hideTimers.clear();
    _idleTimers.clear();
    _visible.clear();
    _scrolling.clear();
    _dragging = null;
    _hovering = false;
  }

  void _signals() {
    for (final a in ScrollAreaAxis.values) {
      final show =
          type == ScrollAreaType.always ||
          metrics(a).overflows &&
              (type == ScrollAreaType.auto ||
                  dragging == a ||
                  scrolling(a) ||
                  type == ScrollAreaType.hover && hovering);
      if (show) {
        _hideTimers.remove(a)?.cancel();
        _visible.add(a);
      } else if (_visible.contains(a) && !_hideTimers.containsKey(a)) {
        _hideTimers[a] = Timer(hideDelay, () {
          _hideTimers.remove(a);
          _visible.remove(a);
          notifyListeners();
        });
      }
    }
  }

  void hover(bool value) {
    if (_hovering == value) return;
    _hovering = value;
    _signals();
    notifyListeners();
  }

  void drag(ScrollAreaAxis? axis) {
    if (axis == _dragging) return;
    _dragging = axis;
    _signals();
    notifyListeners();
  }

  void releaseEnd() {
    if (sticking) {
      _following = false;
      notifyListeners();
    }
  }

  void measure(
    ScrollAreaMetrics x,
    ScrollAreaMetrics y, {
    bool scrolled = false,
  }) {
    if (x.same(_x) && y.same(_y)) return;
    final oldX = _x, oldY = _y;
    _x = x;
    _y = y;
    final main = metrics(mainAxis),
        old = mainAxis == ScrollAreaAxis.x ? oldX : oldY,
        delta = main.before - old.before;
    if (scrolled) {
      if (stickToEnd && delta != 0) {
        _following = _following
            ? (main.after <= 1 || delta >= 0)
            : main.after <= 1 && delta > 0;
      }
      for (final a in ScrollAreaAxis.values) {
        if (metrics(a).offset == (a == ScrollAreaAxis.x ? oldX : oldY).offset) {
          continue;
        }
        _scrolling.add(a);
        _idleTimers.remove(a)?.cancel();
        _idleTimers[a] = Timer(const Duration(milliseconds: 100), () {
          _idleTimers.remove(a);
          _scrolling.remove(a);
          _signals();
          notifyListeners();
        });
      }
    }
    _signals();
    notifyListeners();
    if (sticking &&
        main.after >= 1 &&
        (main.content != old.content || main.viewport != old.viewport)) {
      scrollToEnd();
    }
  }

  void scrollTo(ScrollAreaAxis axis, double offset, {bool smooth = false}) =>
      (smooth ? _animate ?? _move : _move)?.call(
        axis,
        offset.clamp(0, metrics(axis).maxOffset),
      );
  void scrollBy(ScrollAreaAxis axis, double delta, {bool smooth = false}) =>
      scrollTo(axis, metrics(axis).before + delta, smooth: smooth);
  void scrollToStart({bool smooth = false}) {
    releaseEnd();
    scrollTo(mainAxis, 0, smooth: smooth);
  }

  void scrollToEnd({bool smooth = false}) {
    _following = stickToEnd;
    scrollTo(mainAxis, metrics(mainAxis).maxOffset, smooth: smooth);
  }
}
