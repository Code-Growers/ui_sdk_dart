import 'dart:math' as math;
import 'change_request.dart';
import 'controller.dart';
import 'spring.dart';
import 'dialog.dart';
import 'observation.dart';

enum DrawerSide { top, bottom, left, right, start, end }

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
  }) : assert(response > 0),
       assert(dampingRatio >= 0),
       assert(momentumDampingRatio >= 0),
       assert(rubberBandCoefficient >= 0),
       assert(rubberBandDimension == null || rubberBandDimension > 0),
       assert(projectionRate >= 0 && projectionRate < 1),
       assert(minFlingVelocity >= 0),
       assert(dim >= 0 && dim <= 1);
  final double response,
      dampingRatio,
      momentumDampingRatio,
      rubberBandCoefficient;
  final double? rubberBandDimension;
  final double projectionRate, minFlingVelocity, dim;
  final bool skipSnapPoints;

  int target(List<double> points, double extent, double velocity) {
    final flinging = velocity.abs() >= minFlingVelocity && velocity != 0;
    final projected =
        extent +
        (flinging ? velocity * projectionRate / (1 - projectionRate) : 0);
    var best = 0;
    for (var i = 1; i < points.length; i++)
      if ((points[i] - projected).abs() < (points[best] - projected).abs())
        best = i;
    if (!flinging) return best;
    final beyond = velocity > 0
        ? points.indexWhere((p) => p > extent + .5)
        : points.lastIndexWhere((p) => p < extent - .5);
    if (beyond < 0) return best;
    if (!skipSnapPoints ||
        (velocity > 0
            ? points[best] <= extent + .5
            : points[best] >= extent - .5))
      return beyond;
    return best;
  }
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
    if (points.isEmpty || points.any((p) => !p.value.isFinite || p.value < 0))
      throw ArgumentError.value(points);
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
  double? _drag, _natural;
  double resolve(DrawerSnap point) =>
      point.unit == DrawerSnapUnit.content && _natural != null
      ? _natural!.clamp(0.0, math.min(viewport, content))
      : point.resolve(viewport, content, rem);
  void measureContent(double size) {
    if (size.isFinite && size > 0 && size != _natural) {
      _natural = size;
      notifyListeners();
    }
  }

  bool expandFromScroll(double delta) {
    if (!expandOnScroll ||
        !isOpen ||
        delta <= 0 ||
        dragging ||
        snap == ordered.last)
      return false;
    return step(1, reason: DrawerSnapReason.swipe);
  }

  SpringMotion? _motion;
  SpringMotion? get motion => _motion;
  double get extent {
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
  bool get dragging => _drag != null;
  bool get vertical => side == DrawerSide.top || side == DrawerSide.bottom;
  DrawerSide physical(bool rtl) => switch (side) {
    DrawerSide.start => rtl ? DrawerSide.right : DrawerSide.left,
    DrawerSide.end => rtl ? DrawerSide.left : DrawerSide.right,
    _ => side,
  };
  List<DrawerSnap> get ordered =>
      points.toList()..sort((a, b) => resolve(a).compareTo(resolve(b)));
  void measure(double screen, double limit, {double rootFont = 16}) {
    if (screen <= 0 ||
        limit <= 0 ||
        viewport == screen && content == limit && rem == rootFont)
      return;
    viewport = screen;
    content = limit;
    rem = rootFont;
    notifyListeners();
  }

  DrawerSnap? _nextOpeningSnap;
  @override
  void prepareOpening() {
    _drag = null;
    _motion = null;
    if (!controlled) _snap = _nextOpeningSnap ?? _initial;
    _nextOpeningSnap = null;
  }

  final _snapRequest = ChangeRequest();

  void syncSnap(DrawerSnap point) {
    if (!points.contains(point)) return;
    _snapRequest.sync(() {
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
        if (matches)
          return (isOpen && point == snap) ||
              setSnap(point) && point == snap ||
              !isOpen && _nextOpeningSnap == point;
      }
      return false;
    },
  };

  bool setSnap(
    DrawerSnap point, {
    DrawerSnapReason reason = DrawerSnapReason.imperative,
  }) {
    if (!points.contains(point) ||
        point == (isOpen || controlled ? _snap : _nextOpeningSnap))
      return false;
    final e = ValueChange(point, reason);
    return _snapRequest.run(
      () {
        onSnapChange?.call(e);
        return !e.cancelled;
      },
      () {
        if (!controlled) {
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
    final snaps = ordered, i = snaps.indexOf(snap) + delta;
    return setSnap(
      snaps[cycle ? i % snaps.length : i.clamp(0, snaps.length - 1)],
      reason: reason,
    );
  }

  bool key(String key, {bool rtl = false}) {
    if (key == 'Home' || key == 'End')
      return setSnap(
        key == 'Home' ? ordered.first : ordered.last,
        reason: DrawerSnapReason.keyboard,
      );
    final larger = switch (physical(rtl)) {
      DrawerSide.bottom => 'ArrowUp',
      DrawerSide.top => 'ArrowDown',
      DrawerSide.left => 'ArrowRight',
      _ => 'ArrowLeft',
    };
    if (vertical
        ? !['ArrowUp', 'ArrowDown'].contains(key)
        : !['ArrowLeft', 'ArrowRight'].contains(key))
      return false;
    return step(key == larger ? 1 : -1);
  }

  void startDrag() {
    if (isOpen) {
      _motion = null;
      _drag = extent;
      notifyListeners();
    }
  }

  void dragBy(double delta, {bool rtl = false}) {
    if (_drag == null) return;
    final edge = physical(rtl),
        sign = edge == DrawerSide.bottom || edge == DrawerSide.right ? -1 : 1;
    if (!delta.isFinite) return;
    _drag = _drag! + delta * sign;
    notifyListeners();
  }

  void endDrag({bool cancel = false, double velocity = 0, bool rtl = false}) {
    if (!dragging) return;
    final at = extent;
    _drag = null;
    if (!cancel && isOpen) {
      final snaps = ordered, edge = physical(rtl);
      final expanding = edge == DrawerSide.bottom || edge == DrawerSide.right
          ? -velocity
          : velocity;
      final candidates = [0.0, ...snaps.map(resolve)];
      final target = physics.target(candidates, at, expanding);
      if (target == 0)
        close(reason: PopupReason.swipe);
      else
        setSnap(snaps[target - 1], reason: DrawerSnapReason.swipe);
    }
    if (isOpen && (at - extent).abs() > .01) {
      final edge = physical(rtl);
      final v = cancel
          ? 0.0
          : edge == DrawerSide.bottom || edge == DrawerSide.right
          ? -velocity
          : velocity;
      _motion = SpringMotion(
        from: at,
        to: extent,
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
