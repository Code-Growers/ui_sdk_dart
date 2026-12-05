import 'dart:math' as math;

import 'canvas_viewport.dart';
import 'controller.dart';

/// The connection being drawn: where it starts, the port it would land on,
/// and its loose end in the owner's units.
typedef ConnectDraft = ({
  String from,
  String? to,
  double x,
  double y,
  bool keyboard,
});

/// Why a connection was made: a pointer let go on a port, or a key.
enum ConnectReason { drag, connectKey }

/// A port's part in the connection being drawn.
enum ConnectRole { source, target, candidate }

enum ConnectMessageType { start, target, connect, cancel }

/// What screen readers hear, by step. [to] is set for target and connect.
typedef ConnectMessage = ({ConnectMessageType type, String from, String? to});

/// The English messages [ConnectController] announces unless given its own.
String connectMessage(ConnectMessage message, String Function(String) label) =>
    switch (message.type) {
      ConnectMessageType.start =>
        'Connecting from ${label(message.from)}. Arrows choose a port, '
            'Enter connects, Escape cancels.',
      ConnectMessageType.target => 'To ${label(message.to!)}.',
      ConnectMessageType.connect =>
        'Connected ${label(message.from)} to ${label(message.to!)}.',
      ConnectMessageType.cancel => 'Canceled.',
    };

const _arrows = <String, (int, int)>{
  'ArrowUp': (0, -1),
  'ArrowDown': (0, 1),
  'ArrowLeft': (-1, 0),
  'ArrowRight': (1, 0),
};

CanvasPoint _center(CanvasRect box) =>
    (x: (box.left + box.right) / 2, y: (box.top + box.bottom) / 2);

// The key of the box nearest `from` in a direction, preferring boxes inside a
// 45° cone ahead, with distance to the side counted double.
String? _nearestInDirection(
  CanvasRect from,
  Iterable<(String, CanvasRect)> candidates,
  (int, int) direction,
) {
  final (dx, dy) = direction;
  final c = _center(from);
  ({String key, double score, bool cone})? best;
  for (final (key, rect) in candidates) {
    final at = _center(rect);
    final x = at.x - c.x, y = at.y - c.y;
    final ahead = x * dx + y * dy;
    if (ahead <= 0) continue;
    final aside = (dx != 0 ? y : x).abs();
    final cone = aside <= ahead;
    final score = ahead + aside * 2;
    if (best == null ||
        (cone && !best.cone) ||
        (cone == best.cone && score < best.score)) {
      best = (key: key, score: score, cone: cone);
    }
  }
  return best?.key;
}

/// Drawing a connection from one port to another: wiring nodes, linking
/// cards, joining steps of a flow. A pointer drags a loose line out of a port
/// and it snaps to the nearest port within [radius] that can take it; letting
/// go there connects. The keyboard starts from a port with [start], arrows go
/// to the nearest port that can take it in their direction, Enter or Space
/// connects and Escape or Tab lets go.
///
/// [ports] gives each port's box on screen; it is read when a drag starts,
/// and per arrow key.
class ConnectController with ControllerNotifications {
  ConnectController({
    required this.ports,
    required this.connect,
    this.canConnect,
    this.point,
    this.radius,
    this.label,
    this.message,
    this.announce,
  });

  final Map<String, CanvasRect> Function() ports;

  /// Makes the connection and returns whether it went through.
  final bool Function(String from, String to, ConnectReason reason) connect;

  /// Whether `from` can connect to `to`. Defaults to any other port.
  final bool Function(String from, String to)? canConnect;

  /// Turns a screen point into the owner's units, like a viewport's
  /// `toCanvas`. Defaults to screen pixels.
  final CanvasPoint Function(double x, double y)? point;

  /// How near, in screen pixels, a pointer snaps to a port. Defaults to 28.
  final double Function()? radius;
  final String Function(String key)? label;
  final String Function(ConnectMessage message, String Function(String) label)?
  message;
  final void Function(String message)? announce;

  ConnectDraft? _draft;
  int? _pointer;
  List<(String, CanvasPoint)> _targets = const [];

  /// The connection being drawn, or null.
  ConnectDraft? get draft => _draft;

  /// Whether a connection is being drawn.
  bool get active => _draft != null;

  CanvasPoint _point(double x, double y) => point?.call(x, y) ?? (x: x, y: y);
  String _label(String key) => label?.call(key) ?? key;
  bool _can(String from, String to) =>
      from != to && (canConnect?.call(from, to) ?? true);
  void _say(ConnectMessage m) =>
      announce?.call((message ?? connectMessage)(m, _label));

  void _set(ConnectDraft? value) {
    if (_draft == value) return;
    _draft = value;
    notifyListeners();
  }

  ConnectDraft _at(String from, String? to, CanvasPoint p, bool keyboard) =>
      (from: from, to: to, x: p.x, y: p.y, keyboard: keyboard);

  /// Starts a connection from a port with the keyboard. Returns whether it
  /// started: a port no other port can take doesn't.
  bool start(String from) {
    final all = ports();
    final box = all[from];
    if (box == null || !all.keys.any((key) => _can(from, key))) return false;
    final c = _center(box);
    _set(_at(from, null, _point(c.x, c.y), true));
    _say((type: ConnectMessageType.start, from: from, to: null));
    return true;
  }

  /// Points the connection at a port, or at none.
  bool target(String? to) {
    final current = _draft;
    if (current == null || (to != null && !_can(current.from, to))) {
      return false;
    }
    final box = to == null ? null : ports()[to];
    final p = box == null ? (x: current.x, y: current.y) : _center(box);
    _set(
      _at(
        current.from,
        to,
        box == null ? p : _point(p.x, p.y),
        current.keyboard,
      ),
    );
    if (to != null) {
      _say((type: ConnectMessageType.target, from: current.from, to: to));
    }
    return true;
  }

  /// Makes the connection the draft points at, and ends it.
  bool commit({ConnectReason reason = ConnectReason.connectKey}) {
    final current = _draft;
    _pointer = null;
    _set(null);
    final to = current?.to;
    if (current == null || to == null) return false;
    final done = connect(current.from, to, reason);
    if (done) {
      _say((type: ConnectMessageType.connect, from: current.from, to: to));
    }
    return done;
  }

  /// Lets go of the connection without making it.
  void cancel() {
    final current = _draft;
    _pointer = null;
    _set(null);
    if (current?.keyboard == true) {
      _say((type: ConnectMessageType.cancel, from: current!.from, to: null));
    }
  }

  /// While connecting: arrows go to the nearest port that can take it in
  /// their direction, Enter or Space connects, Escape and Tab let go. Returns
  /// whether it handled the key, in which case the caller prevents its
  /// default (except Tab's).
  bool keydown(String key) {
    final current = _draft;
    if (current == null) return false;
    final direction = _arrows[key];
    if (direction != null) {
      final all = ports();
      final from = all[current.to ?? current.from];
      if (from == null) return true;
      final next = _nearestInDirection(from, [
        for (final MapEntry(:key, :value) in all.entries)
          if (key != current.to && _can(current.from, key)) (key, value),
      ], direction);
      if (next != null) target(next);
      return true;
    }
    if (key == 'Enter' || key == ' ') {
      if (current.to != null) commit();
      return true;
    }
    if (key == 'Escape' || key == 'Tab') {
      cancel();
      return true;
    }
    return false;
  }

  /// Drags a loose line out of a port from a press at screen ([x], [y]).
  /// A second finger's press is ignored while a drag runs.
  bool pointerDown(
    String from,
    double x,
    double y, {
    int pointerId = 1,
    bool primary = true,
  }) {
    if (!primary) return false;
    if (_pointer != null) cancel();
    _targets = [
      for (final MapEntry(:key, :value) in ports().entries)
        if (_can(from, key)) (key, _center(value)),
    ];
    _pointer = pointerId;
    _set(_at(from, null, _point(x, y), false));
    return true;
  }

  /// Moves the loose end; near a port that can take it, it snaps onto it.
  void pointerMove(double x, double y, {int pointerId = 1}) {
    final current = _draft;
    if (pointerId != _pointer || current == null) return;
    final r = radius?.call() ?? 28;
    (String, CanvasPoint)? near;
    var best = double.infinity;
    for (final target in _targets) {
      final d = math.sqrt(
        math.pow(target.$2.x - x, 2) + math.pow(target.$2.y - y, 2),
      );
      if (d <= r && d < best) {
        best = d;
        near = target;
      }
    }
    _set(
      _at(
        current.from,
        near?.$1,
        near == null ? _point(x, y) : _point(near.$2.x, near.$2.y),
        false,
      ),
    );
  }

  /// Letting go connects to the port the line snapped to, if any.
  void pointerUp(double x, double y, {int pointerId = 1}) {
    if (pointerId != _pointer) return;
    pointerMove(x, y, pointerId: pointerId);
    commit(reason: ConnectReason.drag);
  }

  void pointerCancel({int pointerId = 1}) {
    if (pointerId == _pointer) cancel();
  }

  /// A port's part in the connection being drawn, or null.
  ConnectRole? role(String key) {
    final current = _draft;
    if (current == null) return null;
    if (current.from == key) return ConnectRole.source;
    if (current.to == key) return ConnectRole.target;
    return _can(current.from, key) ? ConnectRole.candidate : null;
  }
}
