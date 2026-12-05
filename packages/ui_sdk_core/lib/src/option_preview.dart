import 'canvas_viewport.dart';
import 'controller.dart';

/// Why the preview changed.
enum PreviewReason {
  itemHover,
  listNavigation,
  escapeKey,
  focusOut,
  itemPress,
  imperative,
}

/// Trying an option before choosing it: a theme, a font, a layout. The
/// preview is its own state beside the value, so the page renders
/// `preview ?? value` and choosing is a separate step. A pointer can press an
/// option and slide across the others, each previewing in turn; letting go
/// on one chooses it, and off them puts the page back. Call [show] as
/// keyboard focus moves, with [PreviewReason.listNavigation]; Enter keeps,
/// Escape puts back.
class OptionPreview with ControllerNotifications {
  OptionPreview({
    required this.choose,
    this.set,
    this.value,
    this.disabled,
    this.boxes,
    this.label,
    this.message,
    this.announce,
  });

  /// Chooses an option. Returns whether it went through.
  final bool Function(String key) choose;

  /// Asks for a new preview, like the owner's change callback. Without it,
  /// the preview is kept here.
  final bool Function(String? value, PreviewReason reason)? set;

  /// The chosen option now, which previews as nothing.
  final String? Function()? value;

  /// Whether an option can't be previewed or chosen.
  final bool Function(String key)? disabled;

  /// Each option's box on screen, read once on press, for sliding.
  final Map<String, CanvasRect> Function()? boxes;
  final String Function(String key)? label;

  /// What screen readers hear when the keyboard previews one.
  final String Function(String label)? message;
  final void Function(String message)? announce;

  String? _preview;
  int? _pointer;
  Map<String, CanvasRect> _boxes = const {};

  /// The previewed option, or null.
  String? get preview => _preview;

  /// Whether a pointer is pressed and sliding across the options.
  bool get dragging => _pointer != null;

  /// Sets the preview as the owner's state changed it.
  void sync(String? preview) {
    if (_preview == preview) return;
    _preview = preview;
    notifyListeners();
  }

  bool _set(String? next, PreviewReason reason) {
    final done = set?.call(next, reason) ?? true;
    if (done) sync(next);
    return done;
  }

  /// Shows an option without choosing it. The chosen option and disabled
  /// ones show as nothing. Returns whether the preview changed.
  bool show(String? key, {PreviewReason reason = PreviewReason.imperative}) {
    final next =
        key != null && disabled?.call(key) != true && key != value?.call()
        ? key
        : null;
    if (next == _preview) return false;
    final done = _set(next, reason);
    if (done && next != null && reason == PreviewReason.listNavigation) {
      final name = label?.call(next) ?? next;
      announce?.call(
        message?.call(name) ?? 'Previewing $name. Enter to keep it.',
      );
    }
    return done;
  }

  /// Puts the page back.
  bool clear({PreviewReason reason = PreviewReason.imperative}) =>
      _preview != null && _set(null, reason);

  /// Chooses the previewed option, or [key], and ends the preview.
  bool keep([String? key]) {
    final target = key ?? _preview;
    if (target == null || disabled?.call(target) == true) return false;
    final done = choose(target);
    clear(reason: PreviewReason.itemPress);
    return done;
  }

  /// Enter or Space keeps the preview, or chooses [optionKey]; Escape puts
  /// the page back. Returns whether it handled the key.
  bool keydown(String key, String optionKey) {
    if (key == 'Enter' || key == ' ') {
      keep(_preview ?? optionKey);
      return true;
    }
    if (key == 'Escape' && _preview != null) {
      clear(reason: PreviewReason.escapeKey);
      return true;
    }
    return false;
  }

  String? _under(double x, double y) {
    for (final MapEntry(:key, value: box) in _boxes.entries) {
      if (x >= box.left && x <= box.right && y >= box.top && y <= box.bottom) {
        return key;
      }
    }
    return null;
  }

  /// Starts a press and slide from an option.
  bool pointerDown(String key, {int pointerId = 1, bool primary = true}) {
    if (!primary) return false;
    _boxes = boxes?.call() ?? const {};
    _pointer = pointerId;
    show(key, reason: PreviewReason.itemHover);
    return true;
  }

  void pointerMove(double x, double y, {int pointerId = 1}) {
    if (pointerId != _pointer) return;
    final next = _under(x, y);
    if (next != _preview) show(next, reason: PreviewReason.itemHover);
  }

  /// Letting go on an option chooses it, and off them puts the page back.
  void pointerUp(double x, double y, {int pointerId = 1}) {
    if (pointerId != _pointer) return;
    _end(_under(x, y));
  }

  void pointerCancel({int pointerId = 1}) {
    if (pointerId == _pointer) _end(null);
  }

  void _end(String? landed) {
    _pointer = null;
    if (landed != null && landed != value?.call()) {
      keep(landed);
    } else {
      clear(
        reason: landed != null
            ? PreviewReason.itemPress
            : PreviewReason.focusOut,
      );
    }
  }
}
