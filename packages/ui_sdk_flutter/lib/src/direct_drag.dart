import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart' show CanvasPoint, DragModifiers;

CanvasPoint dragPoint(PointerEvent e) => (x: e.position.dx, y: e.position.dy);
DragModifiers get dragModifiers {
  final keyboard = HardwareKeyboard.instance;
  return DragModifiers(
    alt: keyboard.isAltPressed,
    control: keyboard.isControlPressed,
    shift: keyboard.isShiftPressed,
    meta: keyboard.isMetaPressed,
  );
}

String? dragArrow(LogicalKeyboardKey key) => switch (key) {
  LogicalKeyboardKey.arrowLeft => 'ArrowLeft',
  LogicalKeyboardKey.arrowRight => 'ArrowRight',
  LogicalKeyboardKey.arrowUp => 'ArrowUp',
  LogicalKeyboardKey.arrowDown => 'ArrowDown',
  _ => null,
};

/// Participates in Flutter's gesture arena as soon as the controller considers
/// the press a drag. A child tap can still win on an ordinary release.
class DirectDragSurface extends StatelessWidget {
  const DirectDragSurface({
    super.key,
    required this.start,
    required this.move,
    required this.end,
    required this.child,
    this.escapeAfterThreshold = false,
  });
  final bool Function(PointerDownEvent) start;
  final bool Function(PointerMoveEvent) move;
  final void Function(bool cancelled) end;
  final Widget child;
  final bool escapeAfterThreshold;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    gestures: {
      _DirectDrag: GestureRecognizerFactoryWithHandlers<_DirectDrag>(
        _DirectDrag.new,
        (recognizer) => recognizer
          ..escapeAfterThreshold = escapeAfterThreshold
          ..start = start
          ..move = move
          ..end = end,
      ),
    },
    child: child,
  );
}

class _DirectDrag extends OneSequenceGestureRecognizer {
  _DirectDrag()
    : super(allowedButtonsFilter: (buttons) => buttons == kPrimaryButton);
  late bool Function(PointerDownEvent) start;
  late bool Function(PointerMoveEvent) move;
  late void Function(bool cancelled) end;
  bool escapeAfterThreshold = false;
  int? _pointer;
  bool _dragged = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_pointer != null || !start(event)) return;
    _pointer = event.pointer;
    _dragged = false;
    HardwareKeyboard.instance.addHandler(_key);
    super.addAllowedPointer(event);
  }

  @override
  void handleNonAllowedPointer(PointerDownEvent event) {}

  bool _key(KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.escape ||
        event is KeyUpEvent ||
        escapeAfterThreshold && !_dragged)
      return false;
    _finish(cancelled: true);
    return true;
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent && move(event) && !_dragged) {
      _dragged = true;
      resolve(GestureDisposition.accepted);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _finish(cancelled: event is PointerCancelEvent);
    }
  }

  void _finish({required bool cancelled}) {
    final pointer = _pointer;
    if (pointer == null) return;
    _pointer = null;
    HardwareKeyboard.instance.removeHandler(_key);
    stopTrackingPointer(pointer);
    resolve(
      _dragged ? GestureDisposition.accepted : GestureDisposition.rejected,
    );
    end(cancelled);
  }

  @override
  void rejectGesture(int pointer) {
    if (pointer == _pointer) _finish(cancelled: true);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}
  @override
  String get debugDescription => 'direct drag';
  @override
  void dispose() {
    _finish(cancelled: true);
    super.dispose();
  }
}
