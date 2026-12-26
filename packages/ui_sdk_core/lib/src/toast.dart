import 'dart:math' as math;
import 'dart:async';
import 'controller.dart';
import 'observation.dart';
import 'shortcuts.dart';

bool matchesToastShortcut(
  ShortcutPress press,
  String keys, {
  required bool apple,
}) {
  final functionKey = RegExp(r'^F\d+$', caseSensitive: false).hasMatch(keys);
  return (functionKey || press.allowedInInput()) &&
      matchesShortcut(press, keys, apple: apple);
}

/// One region's hold on the shortcut that moves focus into it. Regions on one
/// page can share a key, like the default F6. That key then goes to the region
/// focus is in, or else to the one showing the newest toast.
class ToastShortcutRegion {
  ToastShortcutRegion({
    required this.keys,
    required this.newest,
    required this.focused,
  });

  /// The region's shortcut, or null while it has none.
  final String? Function() keys;

  /// The [ToastEntry.order] of the newest toast it shows, or null while it
  /// shows none or is off the page.
  final int? Function() newest;

  /// Whether focus is in the region.
  final bool Function() focused;

  static final _regions = <ToastShortcutRegion>[];

  void attach() {
    if (!_regions.contains(this)) _regions.add(this);
  }

  void detach() => _regions.remove(this);

  /// Whether [press] is this region's shortcut and goes to this region.
  bool takes(ShortcutPress press, {required bool apple}) {
    ToastShortcutRegion? best;
    var order = -1;
    for (final region in _regions) {
      final keys = region.keys(), newest = region.newest();
      if (keys == null ||
          newest == null ||
          !matchesToastShortcut(press, keys, apple: apple)) {
        continue;
      }
      if (region.focused()) return identical(region, this);
      if (newest > order) {
        best = region;
        order = newest;
      }
    }
    return identical(best, this);
  }
}

// Counted across toasters, so regions of different ones compare.
int _toastOrder = 0;

enum ToastType { normal, success, error, info, warning, loading }

enum ToastDismissReason {
  timeout,
  closePress,
  swipe,
  escapeKey,
  action,
  imperative,
}

class ToastAction {
  const ToastAction(
    this.label, {
    this.run,
    this.dismiss = true,
    this.href,
    this.confirm,
  });
  final String label;
  final FutureOr<void> Function()? run;
  final bool dismiss;
  final String? href;

  /// What a person must approve before an agent presses this button, like "Restores the old version".
  final String? confirm;
}

class ToastEntry {
  const ToastEntry._(
    this.id,
    this.order,
    this.version,
    this.title,
    this.description,
    this.type,
    this.duration,
    this.assertive,
    this.dismissible,
    this.action,
    this.cancel,
    this.onDismiss,
  );
  final String id, title;
  final String? description;
  final ToastType type;
  final int version;

  /// When it was added, relative to the toasts of every toaster. Newer toasts
  /// have a higher order.
  final int order;
  final Duration? duration;
  final bool assertive, dismissible;
  final ToastAction? action, cancel;
  final void Function(ValueChange<String, ToastDismissReason>)? onDismiss;
}

class Toaster with ControllerNotifications {
  Toaster({this.defaultDuration = const Duration(seconds: 5)});

  /// How long a toast shows while nothing pauses it, unless it says otherwise.
  final Duration defaultDuration;

  int _regions = 0;

  /// Whether a region shows this toaster's toasts.
  bool get hasRegion => _regions > 0;

  /// Runs before a toast shows while no region does, like an overlay host
  /// mounting one. An app that placed its own region keeps it from running.
  void Function()? needsRegion;

  /// Tells the toaster a region shows its toasts. Returns the detach.
  void Function() attachRegion() {
    _regions++;
    var attached = true;
    return () {
      if (!attached) return;
      attached = false;
      _regions--;
    };
  }

  List<ToastEntry> _entries = const [];
  List<ToastEntry> get entries => _entries;
  final _pending = <String, Object>{}, _errors = <String, Object>{};
  int _sequence = 0;
  bool pending(String id) => _pending.containsKey(id);
  Object? error(String id) => _errors[id];
  ToastEntry? entry(String id) => _entries.where((t) => t.id == id).firstOrNull;
  String _nextId() {
    while (true) {
      final id = 'toast-${++_sequence}';
      if (entry(id) == null) return id;
    }
  }

  /// Shows a toast, or updates the one with [id], and returns its id.
  ///
  /// [duration] is how long it shows while nothing pauses it. Zero or less
  /// closes it as soon as it shows, and [persistent] keeps it until dismissed.
  String show(
    String title, {
    String? id,
    String? description,
    ToastType? type,
    Duration? duration,
    bool? persistent,
    bool? assertive,
    bool? dismissible,
    ToastAction? action,
    ToastAction? cancel,
    void Function(ValueChange<String, ToastDismissReason>)? onDismiss,
  }) {
    if (_regions == 0) needsRegion?.call();
    final key = id ?? _nextId(),
        old = entry(key),
        kind = type ?? old?.type ?? ToastType.normal;
    final changed = old == null || kind != old.type;
    final timeout = persistent == true
        ? null
        : duration ??
              (!changed && persistent == null
                  ? old.duration
                  : kind == ToastType.loading && persistent != false
                  ? null
                  : defaultDuration);
    final next = ToastEntry._(
      key,
      old?.order ?? ++_toastOrder,
      (old?.version ?? 0) + 1,
      title,
      description ?? old?.description,
      kind,
      timeout,
      assertive ?? (!changed ? old.assertive : kind == ToastType.error),
      dismissible ?? old?.dismissible ?? true,
      action ?? old?.action,
      cancel ?? old?.cancel,
      onDismiss ?? old?.onDismiss,
    );
    _entries = List.unmodifiable(
      old == null
          ? [next, ..._entries]
          : [for (final t in _entries) t == old ? next : t],
    );
    _pending.remove(key);
    _errors.remove(key);
    notifyListeners();
    return key;
  }

  bool update(
    String id, {
    String? title,
    String? description,
    ToastType? type,
    Duration? duration,
    bool? persistent,
    ToastAction? action,
  }) {
    final old = entry(id);
    if (old == null) return false;
    show(
      title ?? old.title,
      id: id,
      description: description,
      type: type,
      duration: duration,
      persistent: persistent,
      action: action,
    );
    return true;
  }

  bool dismiss(
    String id, {
    ToastDismissReason reason = ToastDismissReason.imperative,
  }) {
    final old = entry(id);
    if (old == null) return false;
    if (!old.dismissible &&
        (reason == ToastDismissReason.swipe ||
            reason == ToastDismissReason.escapeKey)) {
      return false;
    }
    final event = ValueChange(id, reason);
    old.onDismiss?.call(event);
    if (event.cancelled || entry(id) != old) return false;
    _entries = List.unmodifiable(_entries.where((t) => t != old));
    _pending.remove(id);
    _errors.remove(id);
    notifyListeners();
    return true;
  }

  void dismissAll() {
    for (final t in entries) {
      dismiss(t.id);
    }
  }

  Future<bool> activate(String id, {bool cancel = false}) async {
    final old = entry(id), action = cancel ? old?.cancel : old?.action;
    if (old == null || action == null || pending(id)) {
      return false;
    }
    final token = Object();
    _pending[id] = token;
    _errors.remove(id);
    notifyListeners();
    try {
      await action.run?.call();
      if (_pending[id] != token) return false;
      if (action.dismiss) {
        dismiss(
          id,
          reason: cancel
              ? ToastDismissReason.closePress
              : ToastDismissReason.action,
        );
      }
      return true;
    } catch (error) {
      if (_pending[id] == token) _errors[id] = error;
      return false;
    } finally {
      if (_pending[id] == token) {
        _pending.remove(id);
        notifyListeners();
      }
    }
  }

  String promise<T>(
    Future<T> Function() operation, {
    required String loading,
    String Function(T)? success,
    String Function(Object)? failure,
    String? Function(T)? successDescription,
    String? Function(Object)? failureDescription,
    String? id,
  }) {
    final key = show(loading, id: id, type: ToastType.loading),
        old = entry(key);
    void settle(String? message, String? description, ToastType type) {
      if (entry(key) != old) return;
      if (message == null) {
        dismiss(key);
      } else {
        update(key, title: message, description: description, type: type);
      }
    }

    Future.sync(operation).then(
      (value) => settle(
        success?.call(value),
        successDescription?.call(value),
        ToastType.success,
      ),
      onError: (Object error, StackTrace stack) => settle(
        failure?.call(error),
        failureDescription?.call(error),
        ToastType.error,
      ),
    );
    return key;
  }
}

class _Countdown {
  _Countdown(this.version, this.remaining);
  final int version;
  Duration remaining;
  Duration? started;
  Timer? timer;
  void stop(Duration now) {
    timer?.cancel();
    timer = null;
    if (started case final start?) {
      remaining -= now - start;
      started = null;
    }
  }
}

/// A mounted region owns countdowns. Updating a toast restarts its timer, while
/// hiding it behind newer entries preserves the remaining time.
typedef ToastRegionItem = ({ToastEntry toast, int index, bool leaving});

/// Where focus goes when the focused toast of [toasts] closes: the next
/// toast, else the one before, else [fallback], like the element that had
/// focus before the region took it.
T? focusAfterClose<T>(List<T> toasts, T closing, T? fallback) {
  final index = toasts.indexOf(closing);
  final rest = [
    for (final toast in toasts)
      if (toast != closing) toast,
  ];
  if (rest.isEmpty) return fallback;
  return rest[index.clamp(0, rest.length - 1)];
}

/// The countdown of a timed toast. [fraction] is the portion still remaining.
typedef ToastProgressState = ({
  Duration duration,
  Duration remaining,
  double fraction,
  bool paused,
});

class ToastRegionController with ControllerNotifications {
  ToastRegionController(
    this.toaster, {
    int maxVisible = 3,
    bool pauseOnHover = true,
    bool pauseOnWindowBlur = true,
    Duration Function()? now,
  }) : _pauseOnHover = pauseOnHover,
       _pauseOnWindowBlur = pauseOnWindowBlur,
       _maxVisible = maxVisible,
       _now = now ?? _monotonic() {
    _refreshItems();
    toaster.addListener(_sync);
  }
  static Duration Function() _monotonic() {
    final clock = Stopwatch()..start();
    return () => clock.elapsed;
  }

  final Toaster toaster;
  final Duration Function() _now;
  final _timers = <String, _Countdown>{}, _pauses = <String>{};
  List<ToastRegionItem> _items = const [];
  List<ToastRegionItem> get items => _items;
  Timer? _announcementTimer;

  /// A persistent toast has no countdown. Exiting toasts keep their last sample.
  ToastProgressState? progress(String id) {
    final row = _items.where((item) => item.toast.id == id).firstOrNull;
    final duration = row?.toast.duration;
    if (row == null || duration == null) return null;
    final timer = _timers[id];
    final start = timer?.started;
    var remaining = timer?.remaining ?? duration;
    if (start != null) remaining -= _now() - start;
    if (remaining.isNegative) remaining = Duration.zero;
    return (
      duration: duration,
      remaining: remaining,
      fraction: duration <= Duration.zero
          ? 0
          : (remaining.inMicroseconds / duration.inMicroseconds).clamp(
              0.0,
              1.0,
            ),
      paused: row.leaving || start == null,
    );
  }

  bool _announcePending = false;
  bool get announcePending => _announcePending;
  void _refreshItems() {
    final active = visible, shown = active.map((t) => t.id).toSet();
    final next = [
      for (final (i, t) in active.indexed) (toast: t, index: i, leaving: false),
      for (final row in _items)
        if (!shown.contains(row.toast.id))
          (toast: row.toast, index: row.index, leaving: true),
    ]..sort((a, b) => b.toast.order.compareTo(a.toast.order));
    _items = List.unmodifiable(next);
  }

  void finishExit(ToastEntry entry) {
    if (!_items.any((r) => r.leaving && identical(r.toast, entry))) return;
    _items = List.unmodifiable(_items.where((r) => !identical(r.toast, entry)));
    if (toaster.entry(entry.id) == null) _timers.remove(entry.id);
    notifyListeners();
  }

  void _pendingStatus() {
    if (visible.any((t) => toaster.pending(t.id))) {
      if (!_announcePending && _announcementTimer == null) {
        _announcementTimer = Timer(const Duration(seconds: 1), () {
          _announcementTimer = null;
          _announcePending = true;
          notifyListeners();
        });
      }
    } else {
      _announcementTimer?.cancel();
      _announcementTimer = null;
      _announcePending = false;
    }
  }

  bool _attached = false;
  int _maxVisible;
  int get maxVisible => _maxVisible;
  set maxVisible(int n) {
    if (n != _maxVisible) {
      _maxVisible = n;
      _sync();
    }
  }

  List<ToastEntry> get visible => toaster.entries
      .take(_maxVisible.clamp(0, toaster.entries.length))
      .toList(growable: false);
  bool _pauseOnHover, _pauseOnWindowBlur;

  // Keep the live reasons even when ignored. Hover still expands the stack
  // and a settings change applies immediately, without another pointer event.
  void updatePauses({required bool hover, required bool windowBlur}) {
    final wasPaused = paused;
    _pauseOnHover = hover;
    _pauseOnWindowBlur = windowBlur;
    if (wasPaused != paused) _sync();
  }

  bool get paused => _pauses.any(
    (reason) => switch (reason) {
      'hover' => _pauseOnHover,
      'window' || 'app' => _pauseOnWindowBlur,
      _ => true,
    },
  );
  bool get expanded => _pauses.contains('focus') || _pauses.contains('hover');
  void Function()? _detachRegion;
  void attach() {
    _attached = true;
    _detachRegion ??= toaster.attachRegion();
    _sync();
  }

  void pause(String reason) {
    if (_pauses.add(reason)) _sync();
  }

  void bindObservation(
    ValueObservationBinding<List<String>> binding,
    ObservationRegistry? registry, {
    required String label,
  }) {
    binding.bind(
      visible.isEmpty ? null : registry,
      this,
      component: 'toast',
      key: 'items',
      label: label,
      read: () => visible.map((entry) => entry.id).toList(),
      write: (_) => false,
      locked: () => visible.isEmpty,
      extraActions: () => {
        'pause': (args) {
          if (args.length != 1 || args.first is! String) return false;
          final reason = switch (args.first as String) {
            'item-hover' => 'hover',
            'focus-in' => 'focus',
            'window-blur' => 'window',
            'page-hide' => 'page',
            final reason => reason,
          };
          pause(reason);
          return true;
        },
      },
    );
  }

  void resume(String reason) {
    if (_pauses.remove(reason)) _sync();
  }

  void _sync() {
    _refreshItems();
    _pendingStatus();
    final now = _now(), ids = visible.map((t) => t.id).toSet();
    _timers.removeWhere((id, timer) {
      final toast =
          toaster.entry(id) ??
          _items.where((row) => row.toast.id == id).firstOrNull?.toast;
      if (toast == null ||
          toast.duration == null ||
          toast.version != timer.version) {
        timer.stop(now);
        return true;
      }
      return false;
    });
    for (final e in _timers.entries) {
      if (!ids.contains(e.key) || paused || toaster.pending(e.key)) {
        e.value.stop(now);
      }
    }
    for (final t in visible) {
      final duration = t.duration;
      if (duration == null) continue;
      final timer = _timers.putIfAbsent(
        t.id,
        () => _Countdown(t.version, duration),
      );
      if (!_attached ||
          paused ||
          toaster.pending(t.id) ||
          timer.started != null) {
        continue;
      }
      timer.started = now;
      timer.timer = Timer(timer.remaining, () {
        timer.started = null;
        timer.timer = null;
        timer.remaining = Duration.zero;
        if (!toaster.dismiss(t.id, reason: ToastDismissReason.timeout) &&
            identical(_timers[t.id], timer)) {
          timer.remaining = duration;
          _sync();
        }
      });
    }
    notifyListeners();
  }

  void dispose() {
    toaster.removeListener(_sync);
    _announcementTimer?.cancel();
    for (final t in _timers.values) {
      t.timer?.cancel();
    }
    _timers.clear();
    _attached = false;
    _detachRegion?.call();
    _detachRegion = null;
  }
}

enum ToastSide { top, bottom }

enum ToastAlign { start, center, end }

/// A direction a swipe can dismiss a toast toward.
enum SwipeDirection { up, down, left, right }

/// The axis a press became a swipe along, or [none] when it moved along an
/// axis without a direction, so it stays a press.
enum SwipeAxis { x, y, none }

/// Where a toast can be swiped to dismiss it: toward the edge its region sits
/// on, and toward the side it's aligned to. Start and end follow the writing
/// direction.
List<SwipeDirection> toastSwipeDirections(
  ToastSide side,
  ToastAlign align, {
  bool rtl = false,
}) => [
  side == ToastSide.top ? SwipeDirection.up : SwipeDirection.down,
  if (align == ToastAlign.end) rtl ? SwipeDirection.left : SwipeDirection.right,
  if (align == ToastAlign.start)
    rtl ? SwipeDirection.right : SwipeDirection.left,
];

const _swipeSlop = 8.0;

/// Whether a press that moved by ([x], [y]) became a swipe: null until it
/// moves past a few pixels, then the axis it moved most along, or
/// [SwipeAxis.none] when that axis has no direction.
SwipeAxis? swipeAxis(double x, double y, List<SwipeDirection> directions) {
  if (math.sqrt(x * x + y * y) < _swipeSlop) return null;
  final horizontal = x.abs() > y.abs();
  final allowed = directions.any(
    (d) => horizontal
        ? d == SwipeDirection.left || d == SwipeDirection.right
        : d == SwipeDirection.up || d == SwipeDirection.down,
  );
  if (!allowed) return SwipeAxis.none;
  return horizontal ? SwipeAxis.x : SwipeAxis.y;
}

double _resist(double distance) =>
    distance.sign * 4 * math.log(1 + distance.abs() / 4);

/// Where a swiped toast shows, from how far the pointer moved along [axis]:
/// freely toward an allowed direction, and resisting on the rest of that
/// axis. The other axis stays put.
({double x, double y}) swipeOffset(
  double x,
  double y,
  SwipeAxis axis,
  List<SwipeDirection> directions,
) {
  double free(double value, SwipeDirection negative, SwipeDirection positive) =>
      value < 0 && directions.contains(negative) ||
          value > 0 && directions.contains(positive)
      ? value
      : _resist(value);
  return switch (axis) {
    SwipeAxis.x => (
      x: free(x, SwipeDirection.left, SwipeDirection.right),
      y: 0.0,
    ),
    SwipeAxis.y => (x: 0.0, y: free(y, SwipeDirection.up, SwipeDirection.down)),
    SwipeAxis.none => (x: 0.0, y: 0.0),
  };
}

bool toastSwipeDismisses(
  double dx,
  double dy, {
  required double vx,
  required double vy,
  required ToastSide side,
  required ToastAlign align,
  required bool rtl,
}) {
  final horizontal = dx.abs() > dy.abs();
  if (horizontal && align == ToastAlign.center) return false;
  final positive = horizontal
      ? (align == ToastAlign.end) != rtl
      : side == ToastSide.bottom;
  final distance = (horizontal ? dx : dy) * (positive ? 1 : -1),
      speed = (horizontal ? vx : vy) * (positive ? 1 : -1);
  return distance >= 40 || distance > 8 && speed >= 0.3;
}
