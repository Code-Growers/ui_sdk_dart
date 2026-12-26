import 'dart:async';
import 'action.dart' show PopupOpenSignal;
import 'dart:math' as math;
import 'dialog.dart';
import 'change_source.dart';
export 'dialog.dart' show AnchorBox;
import 'matches_sheet_stub.dart'
    if (dart.library.js_interop) 'matches_sheet_web.dart'
    as browser;

/// Whether an automatic popup would open as a sheet in the current browser.
/// Returns false on the server and when media queries are unavailable.
bool matchesSheet() => browser.matchesSheet();

enum PopupPresentation {
  popover,
  sheet,
  auto;

  bool get resolvesToSheet => this == sheet || this == auto && matchesSheet();
}

/// Controls which interaction can reach the background of an open popup.
enum PopupModality { nonmodal, pointer, modal }

bool presentsAsSheet(
  PopupPresentation setting, {
  required double width,
  required bool coarsePointer,
}) =>
    setting == PopupPresentation.sheet ||
    setting == PopupPresentation.auto && coarsePointer && width <= 640;

bool dismissSheetDrag(double distance, double height, {double velocity = 0}) =>
    distance > 0 &&
    (distance >= (height / 3).clamp(24, 120) || velocity >= 700);

/// A side of the anchor. [start] and [end] are logical: left and right,
/// swapped in right-to-left layouts. [inlineStart] and [inlineEnd] are the
/// same sides, as CSS logical values name them.
enum PopupSide {
  top,
  right,
  bottom,
  left,
  start,
  end,
  inlineStart,
  inlineEnd;

  /// Whether this side follows the writing direction.
  bool get isLogical =>
      this == start || this == end || this == inlineStart || this == inlineEnd;

  PopupSide physical(bool rtl) => switch (this) {
    start || inlineStart => rtl ? right : left,
    end || inlineEnd => rtl ? left : right,
    _ => this,
  };
}

enum PopupAlign { start, center, end }

enum PopoverFocus { auto, content, none }

typedef PopupPlacement = ({double x, double y, PopupSide side});

/// Aligns an option's center to the trigger when the whole popup still fits.
double? itemAlignedPopupTop(
  AnchorBox anchor,
  AnchorBox viewport, {
  required double itemCenter,
  required double popupHeight,
}) {
  final top = anchor.y + anchor.height / 2 - itemCenter;
  return top >= viewport.y + 8 &&
          top + popupHeight <= viewport.y + viewport.height - 8
      ? top
      : null;
}

/// Positions an arrow on the edge facing the anchor after collision adjustment.
({int offset, int center, bool clamped}) placePopupArrow({
  required AnchorBox anchor,
  required AnchorBox popup,
  required PopupSide side,
  required double length,
  double padding = 6,
}) {
  final vertical = side == PopupSide.top || side == PopupSide.bottom;
  final center = vertical
      ? anchor.x + anchor.width / 2 - popup.x
      : anchor.y + anchor.height / 2 - popup.y;
  final size = vertical ? popup.width : popup.height;
  final ideal = center - length / 2;
  final offset = math.max(padding, math.min(ideal, size - length - padding));
  return (
    offset: offset.round(),
    center: center.clamp(padding, math.max(padding, size - padding)).round(),
    clamped: (offset - ideal).abs() > .5,
  );
}

typedef PopupPlacementDetails = ({
  double x,
  double y,
  PopupSide side,
  double availableWidth,
  double availableHeight,
  bool inside,
});

/// Computes viewport coordinates in logical pixels for an anchored popup.
PopupPlacement placePopup(
  AnchorBox anchor, {
  required double width,
  required double height,
  required AnchorBox viewport,
  PopupSide side = PopupSide.bottom,
  PopupAlign align = PopupAlign.center,
  double gap = 4,
  double alignOffset = 0,
  double padding = 4,
  bool rtl = false,
  bool flip = true,
  bool shift = true,
  bool inside = false,
}) {
  final result = placePopupDetails(
    anchor,
    width: width,
    height: height,
    viewport: viewport,
    side: side,
    align: align,
    gap: gap,
    alignOffset: alignOffset,
    padding: padding,
    rtl: rtl,
    flip: flip,
    shift: shift,
    inside: inside,
  );
  return (x: result.x, y: result.y, side: result.side);
}

PopupPlacementDetails placePopupDetails(
  AnchorBox anchor, {
  required double width,
  required double height,
  required AnchorBox viewport,
  PopupSide side = PopupSide.bottom,
  PopupAlign align = PopupAlign.center,
  double gap = 4,
  double alignOffset = 0,
  double padding = 4,
  bool rtl = false,
  bool flip = true,
  bool shift = true,
  bool inside = false,
}) {
  side = side.physical(rtl);
  final minX = viewport.x + padding, minY = viewport.y + padding;
  final maxX = viewport.x + viewport.width - padding;
  final maxY = viewport.y + viewport.height - padding;
  final vertical = side == PopupSide.top || side == PopupSide.bottom;
  final physicalAlign = rtl && vertical
      ? switch (align) {
          PopupAlign.start => PopupAlign.end,
          PopupAlign.end => PopupAlign.start,
          PopupAlign.center => PopupAlign.center,
        }
      : align;
  final span = vertical ? anchor.width - width : anchor.height - height;
  final cross = switch (physicalAlign) {
    PopupAlign.start => alignOffset,
    PopupAlign.center => span / 2 + alignOffset,
    PopupAlign.end => span - alignOffset,
  };
  double room(PopupSide edge) => switch (edge) {
    PopupSide.top => anchor.y - gap - minY,
    PopupSide.right => maxX - (anchor.x + anchor.width + gap),
    PopupSide.bottom => maxY - (anchor.y + anchor.height + gap),
    PopupSide.left ||
    PopupSide.start ||
    PopupSide.inlineStart => anchor.x - gap - minX,
    PopupSide.end ||
    PopupSide.inlineEnd => maxX - (anchor.x + anchor.width + gap),
  };
  final opposite = switch (side) {
    PopupSide.top => PopupSide.bottom,
    PopupSide.right || PopupSide.end || PopupSide.inlineEnd => PopupSide.left,
    PopupSide.bottom => PopupSide.top,
    PopupSide.left ||
    PopupSide.start ||
    PopupSide.inlineStart => PopupSide.right,
  };
  final length = vertical ? height : width;
  if (flip && room(side) < length && room(opposite) > room(side)) {
    side = opposite;
  }
  var x =
      anchor.x +
      switch (side) {
        PopupSide.left => -width - gap,
        PopupSide.right => anchor.width + gap,
        _ => cross,
      };
  var y =
      anchor.y +
      switch (side) {
        PopupSide.top => -height - gap,
        PopupSide.bottom => anchor.height + gap,
        _ => cross,
      };
  double clamp(double n, double low, double high) =>
      n.clamp(low, math.max(low, high)).toDouble();
  final fitsInside =
      room(side) < length &&
      length > 0 &&
      ((vertical ? anchor.height : anchor.width) >= length || inside);
  if (vertical) {
    if (fitsInside) {
      y = clamp(
        clamp(y, minY, maxY - height),
        anchor.y,
        anchor.y + anchor.height - height,
      );
    }
    if (shift) {
      final shifted = clamp(x, minX, maxX - width);
      if (shifted != x) {
        x = clamp(shifted, anchor.x - width, anchor.x + anchor.width);
      }
    }
  } else {
    if (fitsInside) {
      x = clamp(
        clamp(x, minX, maxX - width),
        anchor.x,
        anchor.x + anchor.width - width,
      );
    }
    if (shift) {
      final shifted = clamp(y, minY, maxY - height);
      if (shifted != y) {
        y = clamp(shifted, anchor.y - height, anchor.y + anchor.height);
      }
    }
  }
  return (
    x: x,
    y: y,
    side: side,
    inside: fitsInside,
    availableWidth: math.max(
      0,
      vertical || fitsInside ? maxX - minX : room(side),
    ),
    availableHeight: math.max(
      0,
      !vertical || fitsInside ? maxY - minY : room(side),
    ),
  );
}

class PopoverController<P, R> extends DialogController<P, R> {
  @override
  String get observationComponent => 'popover';

  PopoverController({
    super.dismissible,
    super.controlledOpen,
    super.initialOpen,
    super.onOpenChange,
    super.onDismissAttempt,
    this.openOnHover = false,
    this.delay = const Duration(milliseconds: 300),
    this.closeDelay = Duration.zero,
    super.onPayloadChange,
  });
  final bool openOnHover;
  final Duration delay, closeDelay;
  Timer? _timer;
  ({PopupReason reason, ChangeSource source})? _opener;
  @override
  PopupReason? get openingReason =>
      isOpen ? _opener?.reason ?? super.openingReason : null;
  @override
  ChangeSource? get openingSource =>
      isOpen ? _opener?.source ?? super.openingSource : null;
  bool get openedByHover => openingReason == PopupReason.triggerHover;
  @override
  bool get closesOnLeave => openOnHover && openedByHover;

  /// Focus for a newly shown popover, including a delayed controlled opening.
  PopoverFocus resolveInitialFocus(
    PopoverFocus setting, {
    bool hasTarget = false,
  }) {
    if (sessionNumber == 0 || openedByHover) return PopoverFocus.none;
    if (hasTarget) return PopoverFocus.auto;
    if (setting == PopoverFocus.auto &&
        openingReason == PopupReason.triggerPress &&
        openingSource == ChangeSource.touch) {
      return PopoverFocus.content;
    }
    return setting;
  }

  void cancelHover() {
    _timer?.cancel();
    _timer = null;
  }

  void enterTrigger({P? payload}) {
    cancelHover();
    if (!openOnHover || isOpen) return;
    _timer = Timer(delay, () {
      open(payload: payload, reason: PopupReason.triggerHover);
    });
  }

  void enterContent() => cancelHover();
  void leave() {
    cancelHover();
    if (!openOnHover || !openedByHover) return;
    _timer = Timer(closeDelay, () {
      close(reason: PopupReason.triggerHover);
    });
  }

  Object? _activeTrigger;
  Object? get activeTrigger => _activeTrigger;
  void prepareTrigger(Object trigger) {
    if (!isOpen) _activeTrigger = trigger;
  }

  bool prepareHoverTrigger(Object trigger, P? payload, PopupReason reason) {
    if (!isOpen || _activeTrigger == trigger) {
      prepareTrigger(trigger);
      return true;
    }
    return _takeOver(trigger, payload, reason);
  }

  bool _takeOver(Object trigger, P? payload, PopupReason reason) {
    _opener = (reason: reason, source: currentChangeSource);
    _activeTrigger = trigger;
    return updatePayload(payload, reason, trigger: trigger);
  }

  void enterFrom(Object trigger, {P? payload}) {
    if (openOnHover &&
        prepareHoverTrigger(trigger, payload, PopupReason.triggerHover)) {
      enterTrigger(payload: payload);
    }
  }

  /// Whether a trigger press takes over a popup opened from code. Tooltips and
  /// hover cards close on a press instead.
  bool get pressTakesOver => true;

  @override
  void pressFrom(Object trigger, {P? payload, bool shortcut = false}) {
    final previous = _activeTrigger;
    final reason = shortcut ? PopupReason.shortcut : PopupReason.triggerPress;
    // Another trigger takes the open popover over, even one opened from code.
    if (isOpen && previous != trigger && (previous != null || pressTakesOver)) {
      cancelHover();
      _takeOver(trigger, payload, reason);
      return;
    }
    if (!isOpen) _activeTrigger = trigger;
    if (shortcut) {
      pressShortcut(payload: payload);
    } else {
      press(payload: payload);
    }
    if (!isOpen && !hasPendingOpen && previous != trigger) {
      _activeTrigger = previous;
    }
  }

  void pressShortcut({P? payload}) {
    cancelHover();
    if (latestOpen) {
      close(reason: PopupReason.shortcut);
    } else {
      open(payload: payload, reason: PopupReason.shortcut);
    }
  }

  void press({P? payload}) {
    cancelHover();
    if (latestOpen) {
      if (openedByHover) {
        _opener = (
          reason: PopupReason.triggerPress,
          source: currentChangeSource,
        );
        return;
      }
      close(reason: PopupReason.triggerPress);
    } else {
      open(payload: payload, reason: PopupReason.triggerPress);
    }
  }

  @override
  Future<PopupResult<R>>? open({
    P? payload,
    AnchorBox? anchor,
    PopupOpenSignal? signal,
    PopupReason reason = PopupReason.imperative,
  }) {
    if (signal?.cancelled == true) return PopupResult.cancelledOpening<R>();
    cancelHover();
    final previous = _opener;
    if (!isOpen || openedByHover) {
      _opener = (reason: reason, source: currentChangeSource);
    }
    final result = super.open(
      payload: payload,
      anchor: anchor,
      reason: reason,
      signal: signal,
    );
    if (!isOpen) {
      if (!hasPendingOpen) {
        _opener = null;
      } else if (result == null) {
        _opener = previous;
      }
    }
    return result;
  }

  @override
  bool close({R? value, PopupReason reason = PopupReason.imperative}) {
    cancelHover();
    final done = super.close(value: value, reason: reason);
    if (done && !isOpen) {
      _opener = null;
      _activeTrigger = null;
    }
    return done;
  }

  @override
  void syncOpen(bool value) {
    super.syncOpen(value);
    if (!value && !isOpen && !hasPendingOpen) {
      _opener = null;
      _activeTrigger = null;
    }
  }

  @override
  void unmount() {
    cancelHover();
    _opener = null;
    super.unmount();
    _activeTrigger = null;
  }
}

/// Coordinates popovers and hover cards opened by pointer in one renderer.
class PopupHoverPeers<T> {
  final _open =
      <
        PopoverController<dynamic, dynamic>,
        ({T? anchor, bool Function(T?) containsAnchorOrFocus})
      >{};

  void update(
    PopoverController<dynamic, dynamic> popup, {
    required T? anchor,
    required bool Function(T?) containsAnchorOrFocus,
  }) {
    if (!popup.openedByHover) {
      remove(popup);
      return;
    }
    final previous = _open[popup];
    if (previous != null && previous.anchor == anchor) return;
    _open[popup] = (
      anchor: anchor,
      containsAnchorOrFocus: containsAnchorOrFocus,
    );
    // Closing a peer can synchronously unregister it and its descendants.
    for (final other in _open.keys.toList()) {
      if (other == popup) continue;
      if (!other.openedByHover) {
        remove(other);
      } else if (_open[other]?.containsAnchorOrFocus(anchor) == false) {
        other.close(reason: PopupReason.triggerHover);
      }
    }
  }

  void remove(PopoverController<dynamic, dynamic> popup) => _open.remove(popup);
}

typedef PointerPosition = ({double x, double y});

/// Keeps a hover popup open while the pointer travels toward its facing edge.
class PopupHoverBridge {
  PopupHoverBridge({this.restTimeout = const Duration(milliseconds: 100)});
  final Duration restTimeout;
  Timer? _timer;
  PointerPosition? _origin, _last;
  AnchorBox? _trigger;
  bool get active => _origin != null;

  /// Starts at the point the pointer left. With the [trigger]'s box, the
  /// pointer may cross anywhere on or between the trigger and the popup, so
  /// it can leave the trigger by any edge, even sideways.
  void start(
    PointerPosition origin, [
    void Function()? onRest,
    AnchorBox? trigger,
  ]) {
    stop();
    _origin = _last = origin;
    _trigger = trigger;
    if (onRest != null) _arm(onRest);
  }

  void _arm(void Function() onRest) {
    _timer?.cancel();
    _timer = Timer(restTimeout, () {
      stop();
      onRest();
    });
  }

  bool move(
    PointerPosition point,
    AnchorBox target, {
    required bool horizontal,
    required void Function() onRest,
  }) {
    final origin = _origin, last = _last;
    if (origin == null || last == null) return false;
    if (_trigger case final trigger?) {
      if (!popupBridgeBetween(trigger, target)(point.x, point.y)) {
        stop();
        return false;
      }
      _last = point;
      _arm(onRest);
      return true;
    }
    final near = horizontal
        ? (target.x >= origin.x ? target.x : target.x + target.width)
        : (target.y >= origin.y ? target.y : target.y + target.height);
    final a = horizontal
        ? (x: near, y: target.y - 8)
        : (x: target.x - 8, y: near);
    final b = horizontal
        ? (x: near, y: target.y + target.height + 8)
        : (x: target.x + target.width + 8, y: near);
    double side(PointerPosition u, PointerPosition v) =>
        (point.x - v.x) * (u.y - v.y) - (u.x - v.x) * (point.y - v.y);
    final signs = [side(origin, a), side(a, b), side(b, origin)];
    final inside = !(signs.any((s) => s < 0) && signs.any((s) => s > 0));
    double distance(PointerPosition p) =>
        (near - (horizontal ? p.x : p.y)).abs();
    if (!inside || distance(point) > distance(last) + 1) {
      stop();
      return false;
    }
    _last = point;
    _arm(onRest);
    return true;
  }

  void stop() {
    _timer?.cancel();
    _origin = _last = null;
    _trigger = null;
  }
}

/// The area a pointer may cross between a [trigger] and its [popup]: on either,
/// or anywhere between them, as the convex hull of both boxes grown by
/// [padding]. Returns a test for points.
bool Function(double x, double y) popupBridgeBetween(
  AnchorBox trigger,
  AnchorBox popup, {
  double padding = 4,
}) {
  final corners = [
    for (final box in [trigger, popup]) ...[
      (x: box.x - padding, y: box.y - padding),
      (x: box.x + box.width + padding, y: box.y - padding),
      (x: box.x + box.width + padding, y: box.y + box.height + padding),
      (x: box.x - padding, y: box.y + box.height + padding),
    ],
  ];
  double cross(PointerPosition a, PointerPosition b, PointerPosition c) =>
      (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);
  List<PointerPosition> half(Iterable<PointerPosition> points) {
    final chain = <PointerPosition>[];
    for (final point in points) {
      while (chain.length >= 2 &&
          cross(chain[chain.length - 2], chain.last, point) <= 0) {
        chain.removeLast();
      }
      chain.add(point);
    }
    chain.removeLast();
    return chain;
  }

  final sorted = [...corners]
    ..sort((a, b) => a.x != b.x ? a.x.compareTo(b.x) : a.y.compareTo(b.y));
  final hull = [...half(sorted), ...half(sorted.reversed)];
  return (x, y) {
    for (var i = 0; i < hull.length; i++) {
      final from = hull[i], to = hull[(i + 1) % hull.length];
      if ((to.x - from.x) * (y - from.y) - (to.y - from.y) * (x - from.x) < 0) {
        return false;
      }
    }
    return true;
  };
}
