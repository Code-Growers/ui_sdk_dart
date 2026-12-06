import 'dart:ui' show ViewFocusEvent, ViewFocusState;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Makes a child a press-and-hold control. The optional builder receives
/// the pressed and held states so it can draw progress or other feedback.
class SdkHold extends StatefulWidget {
  const SdkHold({
    super.key,
    required this.child,
    this.label,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
    this.delay = const Duration(milliseconds: 500),
    this.repeat,
    this.tolerance = 10,
    this.keys = const [LogicalKeyboardKey.enter, LogicalKeyboardKey.space],
    this.onPress,
    this.onHold,
    this.onEnd,
    this.onTap,
    this.builder,
  });

  final Widget child;
  final String? label;
  final bool enabled, autofocus;
  final FocusNode? focusNode;
  final Duration delay;
  final Duration? repeat;
  final double tolerance;
  final List<LogicalKeyboardKey> keys;
  final bool? Function(HoldDetails<Object>)? onPress;
  final bool? Function(HoldDetails<Object>, int count)? onHold;
  final void Function(HoldEndDetails<Object>)? onEnd;
  final VoidCallback? onTap;
  final Widget Function(BuildContext, bool holding, bool held, Widget child)?
  builder;

  @override
  State<SdkHold> createState() => _HoldState();
}

class _HoldState extends State<SdkHold> with WidgetsBindingObserver {
  HoldGesture<Object>? gesture;
  _HoldPointer? pointer;
  LogicalKeyboardKey? key, blockedKey;
  int? viewId;
  final ownFocus = FocusNode();
  FocusNode get focus => widget.focusNode ?? ownFocus;

  bool start(Object down, HoldInput input) {
    if (gesture != null || !widget.enabled) return false;
    final next = HoldGesture<Object>(
      delay: widget.delay,
      repeat: widget.repeat,
      tolerance: widget.tolerance,
      disabled: () => !widget.enabled,
      onPress: widget.onPress,
      onHold: (details, count) {
        pointer?.claim();
        setState(() {});
        return widget.onHold?.call(details, count);
      },
    );
    gesture = next;
    try {
      if (!next.start(down, input)) return false;
    } finally {
      if (!next.active && identical(gesture, next)) gesture = null;
    }
    viewId = View.of(context).viewId;
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addEarlyKeyEventHandler(escape);
    HardwareKeyboard.instance.addHandler(hardwareEscape);
    setState(() {});
    return true;
  }

  void detach() {
    gesture?.dispose();
    gesture = null;
    key = null;
    pointer = null;
    viewId = null;
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance.removeEarlyKeyEventHandler(escape);
    HardwareKeyboard.instance.removeHandler(hardwareEscape);
  }

  void finish(Object event, bool cancelled) {
    final end = gesture?.end(event, cancelled: cancelled);
    if (end == null) return;
    if (cancelled && focus.hasPrimaryFocus) blockedKey = key;
    final tap = !cancelled && !end.held && widget.enabled;
    pointer?.stop(accept: end.held || tap && widget.onTap != null);
    detach();
    setState(() {});
    widget.onEnd?.call(end);
    if (tap) widget.onTap?.call();
  }

  KeyEventResult escape(KeyEvent e) {
    if (gesture == null ||
        e.logicalKey != LogicalKeyboardKey.escape ||
        e is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    finish(e, true);
    return KeyEventResult.handled;
  }

  bool hardwareEscape(KeyEvent e) => escape(e) == KeyEventResult.handled;

  @override
  void didChangeViewFocus(ViewFocusEvent event) {
    if (event.viewId == viewId && event.state == ViewFocusState.unfocused) {
      finish(event, true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) finish(state, true);
  }

  KeyEventResult handleKey(FocusNode node, KeyEvent event) {
    if (!node.hasPrimaryFocus) return KeyEventResult.ignored;
    final pressed = event.logicalKey;
    if (pressed == blockedKey) {
      if (event is KeyUpEvent) blockedKey = null;
      return KeyEventResult.handled;
    }
    if (key == pressed && event is KeyUpEvent) {
      finish(event, false);
      return KeyEventResult.handled;
    }
    if (!widget.keys.contains(pressed) || event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    if (key != null) return KeyEventResult.handled;
    final kb = HardwareKeyboard.instance;
    if (event is KeyRepeatEvent ||
        kb.isAltPressed ||
        kb.isControlPressed ||
        kb.isMetaPressed ||
        !start(event, HoldInput.keyboard)) {
      return KeyEventResult.ignored;
    }
    key = pressed;
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    pointer?.stop(accept: false);
    detach();
    ownFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    enabled: widget.enabled,
    button: true,
    label: widget.label,
    onTap: widget.enabled ? widget.onTap : null,
    child: Focus(
      focusNode: focus,
      autofocus: widget.autofocus,
      canRequestFocus: widget.enabled,
      onKeyEvent: handleKey,
      onFocusChange: (focused) {
        if (!focused) {
          finish(focus, true);
          blockedKey = null;
        }
      },
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: {
          _HoldPointer: GestureRecognizerFactoryWithHandlers<_HoldPointer>(
            _HoldPointer.new,
            (r) {
              r.start = (down) {
                final input = switch (down.kind) {
                  PointerDeviceKind.stylus ||
                  PointerDeviceKind.invertedStylus => HoldInput.pen,
                  PointerDeviceKind.touch => HoldInput.touch,
                  _ => HoldInput.mouse,
                };
                if (!start(down, input)) return false;
                pointer = r;
                if (input == HoldInput.mouse) focus.requestFocus();
                return true;
              };
              r.movedTooFar = (delta) =>
                  gesture?.exceedsTolerance(delta.dx, delta.dy) ?? false;
              r.end = finish;
            },
          ),
        },
        child:
            widget.builder?.call(
              context,
              gesture?.active == true,
              gesture?.held == true,
              widget.child,
            ) ??
            widget.child,
      ),
    ),
  );
}

/// Waits in the gesture arena until the hold fires. A parent scrollable can
/// take the pointer first, in which case the pending hold ends as canceled.
class _HoldPointer extends OneSequenceGestureRecognizer {
  _HoldPointer()
    : super(allowedButtonsFilter: (buttons) => buttons == kPrimaryButton);
  late bool Function(PointerDownEvent) start;
  late bool Function(Offset) movedTooFar;
  late void Function(Object, bool) end;
  PointerDownEvent? down;
  PointerEvent? last;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (down != null || !start(event)) return;
    down = event;
    last = event;
    super.addAllowedPointer(event);
  }

  @override
  void handleNonAllowedPointer(PointerDownEvent event) {}

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != down?.pointer) return;
    last = event;
    if (event is PointerUpEvent) {
      end(event, false);
    } else if (event is PointerCancelEvent ||
        event is PointerMoveEvent &&
            movedTooFar(event.position - down!.position)) {
      end(event, true);
    }
  }

  void claim() => resolve(GestureDisposition.accepted);
  void stop({required bool accept}) {
    final press = down;
    if (press == null) return;
    down = null;
    last = null;
    stopTrackingPointer(press.pointer);
    resolve(accept ? GestureDisposition.accepted : GestureDisposition.rejected);
  }

  @override
  void rejectGesture(int pointer) {
    if (pointer == down?.pointer) end(last!, true);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}
  @override
  String get debugDescription => 'hold';
  @override
  void dispose() {
    stop(accept: false);
    super.dispose();
  }
}
