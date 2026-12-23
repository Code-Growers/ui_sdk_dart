import 'dart:math' as math;
import 'change_request.dart';
import 'controller.dart';
import 'spring.dart';
import 'gesture.dart';
import 'pointer_velocity.dart';
import 'dialog.dart';
import 'observation.dart';

/// The edge a drawer comes from. [start] and [end] follow the writing
/// direction; [inlineStart] and [inlineEnd] are the same edges, as CSS logical
/// values name them.
enum DrawerSide {
  top,
  bottom,
  left,
  right,
  start,
  end,
  inlineStart,
  inlineEnd;

  /// Whether this edge follows the writing direction.
  bool get isLogical =>
      this == start || this == end || this == inlineStart || this == inlineEnd;

  /// The side as written in markup, such as `inline-start`.
  String get attribute => switch (this) {
    inlineStart => 'inline-start',
    inlineEnd => 'inline-end',
    _ => name,
  };
}

/// How a web drawer follows the pointer: by its own drag physics or by
/// native scroll snapping. Auto picks scroll snapping on touch devices.
enum DrawerDriver { auto, pointer, scrollSnap }

typedef DrawerOutletState = ({
  bool open,
  double progress,
  double expand,
  double dim,
});

enum DrawerSnapReason { handle, keyboard, swipe, resize, imperative }

enum DrawerSnapUnit { fraction, pixels, rem, content }

class DrawerSnap {
  const DrawerSnap.fraction(this.value) : unit = DrawerSnapUnit.fraction;
  const DrawerSnap.pixels(this.value) : unit = DrawerSnapUnit.pixels;
  const DrawerSnap.rem(this.value) : unit = DrawerSnapUnit.rem;
  const DrawerSnap.content() : unit = DrawerSnapUnit.content, value = 0;
  final DrawerSnapUnit unit;
  final double value;
  double resolve(double viewport, double content, double rem) => switch (unit) {
    DrawerSnapUnit.fraction => value * viewport,
    DrawerSnapUnit.pixels => value,
    DrawerSnapUnit.rem => value * rem,
    DrawerSnapUnit.content => content,
  }.clamp(0.0, math.min(content, viewport)).toDouble();
  @override
  bool operator ==(Object other) =>
      other is DrawerSnap && unit == other.unit && value == other.value;
  @override
  int get hashCode => Object.hash(unit, value);
}

class DrawerPhysics {
  const DrawerPhysics({
    this.response = .34,
    this.dampingRatio = 1,
    this.momentumDampingRatio = .88,
    this.rubberBandCoefficient = 1.9,
    this.rubberBandDimension = 24,
    this.projectionRate = .99,
    this.minFlingVelocity = .5,
    this.dim = .2,
    this.skipSnapPoints = true,
    this.mouseSlop = 4,
    this.touchSlop = 8,
    this.velocityHorizon = 70,
  }) : assert(response > 0),
       assert(dampingRatio >= 0),
       assert(momentumDampingRatio >= 0),
       assert(rubberBandCoefficient >= 0),
       assert(rubberBandDimension == null || rubberBandDimension > 0),
       assert(projectionRate >= 0 && projectionRate < 1),
       assert(minFlingVelocity >= 0),
       assert(dim >= 0 && dim <= 1),
       assert(mouseSlop >= 0 && touchSlop >= 0 && velocityHorizon >= 0);
  final double response,
      dampingRatio,
      momentumDampingRatio,
      rubberBandCoefficient;
  final double? rubberBandDimension;
  final double projectionRate, minFlingVelocity, dim;
  final bool skipSnapPoints;
  final double mouseSlop, touchSlop, velocityHorizon;

  int target(List<double> points, double extent, double velocity) =>
      chooseSnapTarget(
        points,
        extent,
        velocity,
        rate: projectionRate,
        minFlingVelocity: minFlingVelocity,
        skipSnapPoints: skipSnapPoints,
      );
}

class DrawerController<P, R> extends DialogController<P, R> {
  @override
  String get observationComponent => 'drawer';

  DrawerController({
    List<DrawerSnap> points = const [DrawerSnap.content()],
    DrawerSnap? initial,
    this.side = DrawerSide.bottom,
    this.controlled = false,
    this.onSnapChange,
    this.physics = const DrawerPhysics(),
    this.expandOnScroll = true,
    this.modalAbove,
    this.modal = true,
    super.initialOpen,
    super.controlledOpen,
    super.dismissible,
    super.closeOnOutsidePress,
    super.onPayloadChange,
    super.onOpenChange,
    super.onDismissAttempt,
  }) : points = List.unmodifiable(points) {
    if (points.isEmpty || points.any((p) => !p.value.isFinite || p.value < 0)) {
      throw ArgumentError.value(points);
    }
    _initial = initial ?? points.first;
    if (!points.contains(_initial)) throw ArgumentError.value(initial);
    _snap = _initial;
  }
  final bool modal;
  final DrawerSnap? modalAbove;
  bool get isModal =>
      modal && (modalAbove == null || resolve(snap) > resolve(modalAbove!));
  final DrawerPhysics physics;
  final bool expandOnScroll;
  final DrawerSide side;
  final List<DrawerSnap> points;
  final bool controlled;
  final void Function(ValueChange<DrawerSnap, DrawerSnapReason>)? onSnapChange;
  late final DrawerSnap _initial;
  late DrawerSnap _snap;
  DrawerSnap get snap => _snap;
  double viewport = 1, content = 1, rem = 16;
  double? _drag, _natural, _scrollExtent;
  double resolve(DrawerSnap point) =>
      point.unit == DrawerSnapUnit.content && _natural != null
      ? _natural!.clamp(0.0, math.min(viewport, content))
      : point.resolve(viewport, content, rem);

  /// Records the content's natural size for content snap points.
  ///
  /// Set [follow] when the content transitions its own size, so the sheet
  /// follows it frame by frame: it already animates the change, and a slide
  /// toward each frame's size would trail it.
  void measureContent(double size, {bool follow = false}) {
    if (size.isFinite && size > 0 && size != _natural) {
      final resting = isOpen && !dragging && _natural != null;
      final before = extent;
      _natural = size;
      // A resting sheet whose content grows at once slides to its new size.
      // One whose content shrinks, or transitions its own size, stays on the
      // edge it's attached to.
      final after = extent;
      if (resting && follow) {
        _motion = null;
      } else if (resting && after > before + .5) {
        _motion = SpringMotion(
          from: before,
          to: after,
          response: physics.response,
          dampingRatio: physics.dampingRatio,
        );
      } else if (resting && after < before - .5) {
        _motion = null;
      }
      notifyListeners();
    }
  }

  bool expandFromScroll(double delta) {
    if (!expandOnScroll ||
        !isOpen ||
        delta <= 0 ||
        dragging ||
        snap == ordered.last) {
      return false;
    }
    return step(1, reason: DrawerSnapReason.swipe);
  }

  SpringMotion? _motion;
  SpringMotion? get motion => _motion;
  double get extent {
    if (_scrollExtent case final shown?) return shown;
    final at = _drag;
    if (at == null) return resolve(_snap);
    final bounds = ordered,
        low = resolve(bounds.first),
        high = resolve(bounds.last);
    double band(double d) => rubberBand(
      d,
      physics.rubberBandDimension ?? viewport,
      coefficient: physics.rubberBandCoefficient,
    );
    if (at > high) return high + band(at - high);
    if (!dismissible && at < low) return math.max(0, low - band(low - at));
    return math.max(0, at);
  }

  DrawerOutletState outletAt(double extent) {
    if (!isOpen) return (open: false, progress: 0, expand: 0, dim: 0);
    final stops = ordered.map(resolve).where((v) => v > 0).toSet().toList();
    if (stops.isEmpty) return (open: true, progress: 0, expand: 0, dim: 0);
    final largest = stops.last,
        previous = stops.length < 2 ? 0.0 : stops[stops.length - 2];
    final lower = modalAbove == null ? 0.0 : resolve(modalAbove!);
    final upper = stops.where((v) => v > lower).firstOrNull;
    return (
      open: true,
      progress: (extent / largest).clamp(0, 1).toDouble(),
      expand: ((extent - previous) / (largest - previous))
          .clamp(0, 1)
          .toDouble(),
      dim: upper == null
          ? (extent > lower ? 1.0 : 0.0)
          : ((extent - lower) / (upper - lower)).clamp(0, 1).toDouble(),
    );
  }

  DrawerOutletState get outlet => outletAt(extent);

  @override
  double get stackShare => outlet.progress;

  double _sharedProgress = 0;

  @override
  void notifyListeners() {
    super.notifyListeners();
    final share = isOpen ? outlet.progress : 0.0;
    if (share != _sharedProgress) {
      _sharedProgress = share;
      stackMoved();
    }
  }

  bool get dragging => _drag != null || _scrollExtent != null;
  bool get vertical => side == DrawerSide.top || side == DrawerSide.bottom;
  DrawerSide physical(bool rtl) => switch (side) {
    DrawerSide.start ||
    DrawerSide.inlineStart => rtl ? DrawerSide.right : DrawerSide.left,
    DrawerSide.end ||
    DrawerSide.inlineEnd => rtl ? DrawerSide.left : DrawerSide.right,
    _ => side,
  };
  List<DrawerSnap> get ordered =>
      points.toList()..sort((a, b) => resolve(a).compareTo(resolve(b)));
  void measure(double screen, double limit, {double rootFont = 16}) {
    if (screen <= 0 ||
        limit <= 0 ||
        viewport == screen && content == limit && rem == rootFont) {
      return;
    }
    viewport = screen;
    content = limit;
    rem = rootFont;
    notifyListeners();
  }

  DrawerSnap? _nextOpeningSnap;
  @override
  void prepareOpening() {
    _handle = null;
    _drag = null;
    _scrollExtent = null;
    _motion = null;
    if (!controlled) _snap = _nextOpeningSnap ?? _initial;
    _nextOpeningSnap = null;
  }

  final _snapRequest = ChangeRequest();
  late final _latestSnap = LatestValue<DrawerSnap>(() => _snap);

  void syncSnap(DrawerSnap point) {
    if (!points.contains(point)) return;
    _snapRequest.sync(() {
      _latestSnap.clear();
      if (point == _snap) return;
      _motion = null;
      _snap = point;
      notifyListeners();
    });
  }

  @override
  Map<String, AgentMethod> observationActions() => {
    'setSnapPoint': (args) {
      if (args.length != 1) return false;
      final raw = args.single;
      for (final point in points) {
        final matches = switch (point.unit) {
          DrawerSnapUnit.content => raw == 'content',
          DrawerSnapUnit.fraction => raw == point.value,
          DrawerSnapUnit.pixels || DrawerSnapUnit.rem =>
            raw is String &&
                raw.endsWith(point.unit == DrawerSnapUnit.rem ? 'rem' : 'px') &&
                double.tryParse(
                      raw.substring(
                        0,
                        raw.length - (point.unit == DrawerSnapUnit.rem ? 3 : 2),
                      ),
                    ) ==
                    point.value,
        };
        if (matches) {
          return (isOpen && point == snap) ||
              setSnap(point) && point == snap ||
              !isOpen && _nextOpeningSnap == point;
        }
      }
      return false;
    },
  };

  bool setSnap(
    DrawerSnap point, {
    DrawerSnapReason reason = DrawerSnapReason.imperative,
  }) {
    if (!points.contains(point) ||
        point ==
            (isOpen || controlled ? _latestSnap.value : _nextOpeningSnap)) {
      return false;
    }
    final e = ValueChange(point, reason);
    return _snapRequest.run(
      () {
        onSnapChange?.call(e);
        return !e.cancelled;
      },
      () {
        if (controlled) {
          _latestSnap.ask(point);
        } else {
          if (!isOpen) _nextOpeningSnap = point;
          syncSnap(point);
        }
      },
    );
  }

  bool step(
    int delta, {
    bool cycle = false,
    DrawerSnapReason reason = DrawerSnapReason.keyboard,
  }) {
    final snaps = ordered, i = snaps.indexOf(_latestSnap.value) + delta;
    return setSnap(
      snaps[cycle ? i % snaps.length : i.clamp(0, snaps.length - 1)],
      reason: reason,
    );
  }

  bool key(String key, {bool rtl = false}) {
    if (key == 'Home' || key == 'End') {
      return setSnap(
        key == 'Home' ? ordered.first : ordered.last,
        reason: DrawerSnapReason.keyboard,
      );
    }
    final larger = switch (physical(rtl)) {
      DrawerSide.bottom => 'ArrowUp',
      DrawerSide.top => 'ArrowDown',
      DrawerSide.left => 'ArrowRight',
      _ => 'ArrowLeft',
    };
    if (vertical
        ? !['ArrowUp', 'ArrowDown'].contains(key)
        : !['ArrowLeft', 'ArrowRight'].contains(key)) {
      return false;
    }
    return step(key == larger ? 1 : -1);
  }

  DrawerHandleDrag? _handle;

  DrawerHandleDrag? beginHandleDrag(
    double x,
    double y,
    double time, {
    bool mouse = false,
    bool rtl = false,
    double? visibleExtent,
  }) {
    if (!isOpen || dragging || _handle != null) return null;
    final handle = DrawerHandleDrag._(this, x, y, time, mouse, rtl);
    _handle = handle;
    if (_motion != null &&
        visibleExtent != null &&
        visibleExtent.isFinite &&
        (extent - visibleExtent).abs() > .5) {
      handle._last = handle._origin;
      handle._resume = true;
      _startDrag(visibleExtent);
    }
    return handle;
  }

  /// Mirrors the browser's native scroll position, including its own bounce.
  void trackScrollExtent(double shown) {
    if (!isOpen || !shown.isFinite) return;
    _handle = null;
    _drag = null;
    _motion = null;
    _scrollExtent = shown.clamp(0.0, resolve(ordered.last)).toDouble();
    notifyListeners();
  }

  void cancelScrollTracking() {
    if (_scrollExtent == null) return;
    _scrollExtent = null;
    notifyListeners();
  }

  /// Commits the nearest open snap once native scrolling stops.
  void settleScrollExtent(double shown) {
    if (_scrollExtent == null) return;
    _scrollExtent = null;
    if (isOpen && shown.isFinite) {
      if (dismissible && shown <= 2) {
        close(reason: PopupReason.swipe);
      } else {
        final snaps = ordered;
        var nearest = snaps.first;
        for (final snap in snaps.skip(1)) {
          if ((resolve(snap) - shown).abs() <
              (resolve(nearest) - shown).abs()) {
            nearest = snap;
          }
        }
        setSnap(nearest, reason: DrawerSnapReason.swipe);
      }
    }
    notifyListeners();
  }

  void startDrag({double? visibleExtent}) {
    _handle = null;
    _startDrag(
      visibleExtent != null && visibleExtent.isFinite ? visibleExtent : null,
    );
  }

  void _startDrag([double? shown]) {
    if (!isOpen) return;
    var at = shown ?? extent;
    _scrollExtent = null;
    if (shown != null) {
      final snaps = ordered,
          high = resolve(snaps.last),
          low = resolve(snaps.first);
      double travel(double displacement) => rubberBandInverse(
        displacement,
        physics.rubberBandDimension ?? viewport,
        coefficient: physics.rubberBandCoefficient,
      );
      if (shown > high) at = high + travel(shown - high);
      if (!dismissible && shown < low) at = low - travel(low - shown);
    }
    _motion = null;
    _drag = at;
    notifyListeners();
  }

  void dragBy(double delta, {bool rtl = false}) {
    if (_drag == null) return;
    final edge = physical(rtl),
        sign = edge == DrawerSide.bottom || edge == DrawerSide.right ? -1 : 1;
    if (!delta.isFinite) return;
    _drag = _drag! + delta * sign;
    notifyListeners();
  }

  /// Ends a drag that caught the drawer while it settled, with the finger
  /// still within its slop, and lets the drawer go on to where it was
  /// heading, like after a tap on a button in it. A drag past the slop ends
  /// with [endDrag] instead.
  void resumeDrag() {
    _handle = null;
    if (_drag == null) return;
    final at = extent;
    _drag = null;
    if (isOpen && (at - extent).abs() > .01) {
      _motion = SpringMotion(
        from: at,
        to: extent,
        response: physics.response,
        dampingRatio: physics.dampingRatio,
      );
    }
    notifyListeners();
  }

  void endDrag({bool cancel = false, double velocity = 0, bool rtl = false}) {
    _handle = null;
    if (_drag == null) return;
    final raw = _drag!, at = extent, snaps = ordered;
    final edge = physical(rtl);
    final fingerVelocity = edge == DrawerSide.bottom || edge == DrawerSide.right
        ? -velocity
        : velocity;
    final above = raw - resolve(snaps.last),
        below = dismissible ? 0.0 : resolve(snaps.first) - raw;
    final v = cancel
        ? 0.0
        : fingerVelocity *
              rubberBandSlope(
                math.max(above, below),
                physics.rubberBandDimension ?? viewport,
                coefficient: physics.rubberBandCoefficient,
              );
    _drag = null;
    if (!cancel && isOpen) {
      final candidates = [0.0, ...snaps.map(resolve)];
      final target = physics.target(candidates, at, v);
      if (dismissible && target == 0) {
        close(reason: PopupReason.swipe);
      } else {
        final refused =
            !dismissible &&
            physics.target(candidates, raw, fingerVelocity) == 0;
        if (refused) close(reason: PopupReason.swipe);
        if (isOpen) {
          setSnap(
            snaps[refused ? 0 : math.max(0, target - 1)],
            reason: DrawerSnapReason.swipe,
          );
        }
      }
    }
    // A swipe that dismissed it springs down to closed, as upstream's does,
    // so an exit can follow the sheet from where the finger left it.
    final dismissed = !cancel && !isOpen && at > .01;
    if (dismissed || isOpen && (at - extent).abs() > .01) {
      _motion = SpringMotion(
        from: at,
        to: dismissed ? 0 : extent,
        response: physics.response,
        dampingRatio: v.abs() >= physics.minFlingVelocity
            ? physics.momentumDampingRatio
            : physics.dampingRatio,
        initialVelocity: v,
      );
    }
    notifyListeners();
  }
}

/// Follows a drawer handle along its opening axis after the device threshold.
class DrawerHandleDrag {
  DrawerHandleDrag._(
    this._owner,
    double x,
    double y,
    double time,
    bool mouse,
    this._rtl,
  ) : _origin = _owner.vertical ? y : x,
      _cross = _owner.vertical ? x : y,
      _slop = mouse ? _owner.physics.mouseSlop : _owner.physics.touchSlop,
      _velocity = PointerVelocity(horizon: _owner.physics.velocityHorizon) {
    _velocity.add(time, _origin);
  }
  final DrawerController _owner;
  final bool _rtl;
  final double _origin, _cross, _slop;
  final PointerVelocity _velocity;
  double? _last;

  // Whether it caught the drawer while it settled, and the finger is still
  // within the slop, so a release lets the drawer go on.
  bool _resume = false;

  /// Adds a hardware sample to the release estimate without moving the drawer.
  void addVelocitySample(double x, double y, double time) =>
      _velocity.add(time, _owner.vertical ? y : x);

  bool move(double x, double y, double time) {
    if (_owner._handle != this || !_owner.isOpen) return false;
    final at = _owner.vertical ? y : x;
    _velocity.add(time, at);
    if (_resume &&
        math.max(
              (at - _origin).abs(),
              ((_owner.vertical ? x : y) - _cross).abs(),
            ) >=
            _slop) {
      _resume = false;
    }
    var last = _last;
    if (last == null) {
      final along = at - _origin, across = (_owner.vertical ? x : y) - _cross;
      if (math.max(along.abs(), across.abs()) < _slop) return false;
      if (across.abs() > along.abs()) {
        _owner._handle = null;
        return false;
      }
      last = _origin + along.sign * _slop;
      _owner._startDrag();
    }
    _last = at;
    _owner.dragBy(at - last, rtl: _rtl);
    return true;
  }

  void finish({required double time, bool cancelled = false}) {
    if (_owner._handle != this) return;
    _owner._handle = null;
    if (_last != null && _resume && !cancelled) {
      _owner.resumeDrag();
    } else if (_last != null) {
      _owner.endDrag(
        cancel: cancelled,
        velocity: _velocity.velocity(time),
        rtl: _rtl,
      );
    }
  }
}
