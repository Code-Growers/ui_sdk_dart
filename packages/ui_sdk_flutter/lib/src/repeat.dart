import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'hold.dart';

/// A repeat button. Each press reports the steps it took before release.
/// Touch and pen taps wait for release so a scroll can take the gesture.
class SdkRepeat extends StatefulWidget {
  const SdkRepeat({
    super.key,
    required this.child,
    this.label,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
    this.delay = const Duration(milliseconds: 400),
    this.repeat = const Duration(milliseconds: 60),
    this.keys = const [LogicalKeyboardKey.space, LogicalKeyboardKey.enter],
    this.onPress,
    this.onStep,
    this.onEnd,
    this.builder,
  });

  final Widget child;
  final String? label;
  final bool enabled, autofocus;
  final FocusNode? focusNode;
  final Duration delay, repeat;
  final List<LogicalKeyboardKey> keys;
  final bool? Function(HoldDetails<Object>)? onPress;
  final bool? Function(RepeatDetails<Object>)? onStep;
  final void Function(RepeatDetails<Object>)? onEnd;
  final Widget Function(BuildContext, bool holding, bool held, Widget child)?
  builder;

  @override
  State<SdkRepeat> createState() => _RepeatState();
}

class _RepeatState extends State<SdkRepeat> {
  RepeatSequence<Object>? sequence;
  Rect? bounds;
  int? pointer;
  bool afterPress = false;

  bool start(HoldDetails<Object> down) {
    if (widget.onPress?.call(down) == false) return false;
    final press = sequence = RepeatSequence<Object>(
      down.input,
      (step) => widget.onStep?.call(step),
    );
    if (down.event case final PointerDownEvent event) {
      final box = context.findRenderObject() as RenderBox;
      bounds = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      pointer = event.pointer;
    }
    press.press(down.event);
    return true;
  }

  void move(PointerMoveEvent event) {
    final rect = bounds;
    if (rect == null || event.pointer != pointer) return;
    final point = event.position;
    sequence?.inside =
        point.dx >= rect.left &&
        point.dx <= rect.right &&
        point.dy >= rect.top &&
        point.dy <= rect.bottom;
  }

  void finish(HoldEndDetails<Object> end) {
    final press = sequence;
    sequence = null;
    bounds = null;
    pointer = null;
    if (press == null) return;
    // The short press also activates SdkHold. Its step already belongs to this press.
    afterPress = true;
    scheduleMicrotask(() => afterPress = false);
    final details = press.end(
      end.event,
      held: end.held,
      cancelled: end.cancelled,
      disabled: !widget.enabled,
    );
    widget.onEnd?.call(details);
  }

  void click() {
    if (!widget.enabled || afterPress) return;
    final details = (
      event: const ActivateIntent() as Object,
      input: RepeatInput.click,
      count: 1,
    );
    widget.onStep?.call(details);
    widget.onEnd?.call(details);
  }

  @override
  Widget build(BuildContext context) => Shortcuts(
    shortcuts: {
      for (final key in [LogicalKeyboardKey.space, LogicalKeyboardKey.enter])
        if (!widget.keys.contains(key))
          SingleActivator(key): const ActivateIntent(),
    },
    child: Actions(
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            click();
            return null;
          },
        ),
      },
      child: Listener(
        onPointerMove: move,
        child: SdkHold(
          label: widget.label,
          enabled: widget.enabled,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          delay: widget.delay,
          repeat: widget.repeat,
          tolerance: double.infinity,
          keys: widget.keys,
          onPress: start,
          onHold: (details, _) => sequence?.hold(details.event),
          onEnd: finish,
          onTap: click,
          builder: widget.builder,
          child: widget.child,
        ),
      ),
    ),
  );
}
