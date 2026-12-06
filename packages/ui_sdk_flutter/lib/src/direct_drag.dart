import 'dart:ui' show ViewFocusEvent, ViewFocusState;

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
    this.claimMove,
    this.end,
    this.endWithEvent,
    required this.child,
    this.escapeAfterThreshold = false,
    this.claimRelease = false,
  }) : assert((end == null) != (endWithEvent == null));
  final bool Function(PointerDownEvent) start;
  final bool Function(PointerMoveEvent) move;

  /// Lets an ancestor arbitrate an axis with nested scrollables before either
  /// recognizer processes this move on the pointer router.
  final bool Function(PointerMoveEvent)? claimMove;
  final void Function(bool cancelled)? end;
  final void Function(bool cancelled, Object? event)? endWithEvent;
  final Widget child;
  final bool escapeAfterThreshold, claimRelease;

  @override
  Widget build(BuildContext context) {
    late _DirectDrag active;
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      gestures: {
        _DirectDrag: GestureRecognizerFactoryWithHandlers<_DirectDrag>(
          _DirectDrag.new,
          (recognizer) {
            active = recognizer
              ..claimRelease = claimRelease
              ..escapeAfterThreshold = escapeAfterThreshold
              ..earlyMoves = claimMove != null
              ..start = start
              ..move = move
              ..end = endWithEvent ?? (cancelled, _) => end!(cancelled);
          },
        ),
      },
      child: claimMove == null
          ? child
          : Listener(
              behavior: HitTestBehavior.opaque,
              onPointerMove: (event) => active.earlyMove(event, claimMove!),
              child: child,
            ),
    );
  }
}

class _DirectDrag extends OneSequenceGestureRecognizer
    with WidgetsBindingObserver {
  _DirectDrag()
    : super(allowedButtonsFilter: (buttons) => buttons == kPrimaryButton);
  late bool Function(PointerDownEvent) start;
  late bool Function(PointerMoveEvent) move;
  late void Function(bool cancelled, Object? event) end;
  bool escapeAfterThreshold = false, claimRelease = false;
  int? _pointer, _viewId;
  bool _dragged = false, earlyMoves = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_pointer != null || !start(event)) return;
    _pointer = event.pointer;
    _viewId = event.viewId;
    WidgetsBinding.instance.addObserver(this);
    _dragged = false;
    FocusManager.instance.addEarlyKeyEventHandler(_key);
    HardwareKeyboard.instance.addHandler(_hardwareKey);
    super.addAllowedPointer(event);
  }

  @override
  void handleNonAllowedPointer(PointerDownEvent event) {}

  @override
  void didChangeViewFocus(ViewFocusEvent event) {
    if (event.viewId == _viewId && event.state == ViewFocusState.unfocused) {
      _finish(cancelled: true, event: event);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _finish(cancelled: true, event: state);
    }
  }

  // Bare canvas widgets can receive hardware input before any focus node is primary.
  bool _hardwareKey(KeyEvent event) => _key(event) == KeyEventResult.handled;

  KeyEventResult _key(KeyEvent event) {
    if (_pointer == null ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        event is KeyUpEvent ||
        escapeAfterThreshold && !_dragged) {
      return KeyEventResult.ignored;
    }
    _finish(cancelled: true, event: event);
    return KeyEventResult.handled;
  }

  void earlyMove(
    PointerMoveEvent event,
    bool Function(PointerMoveEvent) claim,
  ) {
    if (event.pointer != _pointer) return;
    if (!_dragged) {
      if (!claim(event)) return;
      _dragged = true;
      resolve(GestureDisposition.accepted);
    }
    if (event.pointer == _pointer) move(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent && !earlyMoves && move(event) && !_dragged) {
      _dragged = true;
      resolve(GestureDisposition.accepted);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _finish(cancelled: event is PointerCancelEvent, event: event);
    }
  }

  void _finish({required bool cancelled, Object? event}) {
    final pointer = _pointer;
    if (pointer == null) return;
    _pointer = null;
    _viewId = null;
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance.removeEarlyKeyEventHandler(_key);
    HardwareKeyboard.instance.removeHandler(_hardwareKey);
    stopTrackingPointer(pointer);
    resolve(
      _dragged || claimRelease && !cancelled
          ? GestureDisposition.accepted
          : GestureDisposition.rejected,
    );
    end(cancelled, event);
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
