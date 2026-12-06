import 'input_event.dart' show isKeyEvent;

import 'dart:async';

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'pointer_position.dart';
import 'hold.dart';

/// Binds repeating activation to an element, including a single step for
/// screen reader and programmatic clicks. Returns a listener and timer cleanup.
void Function() bindRepeat(
  web.HTMLElement element, {
  Duration delay = const Duration(milliseconds: 400),
  Duration repeat = const Duration(milliseconds: 60),
  List<String> keys = const [' ', 'Enter'],
  bool Function()? disabled,
  bool? Function(HoldDetails<web.Event>)? onPress,
  bool? Function(RepeatDetails<web.Event>)? onStep,
  void Function(RepeatDetails<web.Event>)? onEnd,
}) {
  final doc = element.ownerDocument!;
  bool bound = true, afterKey = false;
  web.AbortController? refusedKey, follow;
  RepeatSequence<web.Event>? sequence;

  // A refused Enter may still generate a native click on each repeat, and a
  // refused Space can click on keyup, after the keyup listener has run.
  void refuse(HoldDetails<web.Event> details) {
    if (details.input != HoldInput.keyboard || !bound) return;
    refusedKey?.abort();
    final block = refusedKey = web.AbortController();
    if (!isKeyEvent(details.event)) return;
    final key = (details.event as web.KeyboardEvent).key;
    void clear() {
      block.abort();
      if (refusedKey == block) refusedKey = null;
    }

    final options = web.AddEventListenerOptions(signal: block.signal);
    doc.addEventListener(
      'keyup',
      ((web.KeyboardEvent e) {
        if (!isKeyEvent(e)) return;
        if (e.key == key) Timer.run(clear);
      }).toJS,
      options,
    );
    element.addEventListener('blur', ((web.Event _) => clear()).toJS, options);
  }

  final unbind = bindHold(
    element,
    delay: delay,
    repeat: repeat,
    keys: keys,
    tolerance: double.infinity,
    disabled: disabled,
    onPress: (down) {
      if (onPress?.call(down) == false) {
        refuse(down);
        return false;
      }
      if (!bound) return false;
      final press = sequence = RepeatSequence<web.Event>(down.input, onStep);
      web.Event? blurred;
      final blur = ((web.Event e) {
        blurred = e;
      }).toJS;
      element.addEventListener('blur', blur);
      try {
        press.press(down.event);
      } finally {
        element.removeEventListener('blur', blur);
      }
      if (!bound) return false;
      if (blurred case final event?) {
        sequence = null;
        refuse(down);
        onEnd?.call(
          press.end(event, held: false, cancelled: true, disabled: false),
        );
        return false;
      }
      if (down.input != HoldInput.keyboard) {
        final id = (down.event as web.PointerEvent).pointerId;
        final bounds = element.getBoundingClientRect();
        final track = follow = web.AbortController();
        doc.addEventListener(
          'pointermove',
          ((web.PointerEvent move) {
            if (move.pointerId != id) return;
            press.inside =
                move.viewportX >= bounds.left &&
                move.viewportX <= bounds.right &&
                move.viewportY >= bounds.top &&
                move.viewportY <= bounds.bottom;
          }).toJS,
          web.AddEventListenerOptions(signal: track.signal),
        );
      }
      return true;
    },
    onHold: (hold, _) => sequence?.hold(hold.event),
    onEnd: (end) {
      follow?.abort();
      follow = null;
      final press = sequence;
      sequence = null;
      if (press == null) return;
      if (end.input == HoldInput.keyboard) {
        afterKey = true;
        scheduleMicrotask(() => afterKey = false);
      }
      final result = press.end(
        end.event,
        held: end.held,
        cancelled: end.cancelled,
        disabled: disabled?.call() == true,
      );
      onEnd?.call(result);
    },
  );
  final click = ((web.MouseEvent e) {
    if (e.detail != 0 ||
        e.defaultPrevented ||
        afterKey ||
        refusedKey != null ||
        disabled?.call() == true) {
      return;
    }
    final details = (event: e as web.Event, input: RepeatInput.click, count: 1);
    onStep?.call(details);
    onEnd?.call(details);
  }).toJS;
  element.addEventListener('click', click);
  return () {
    bound = false;
    unbind();
    element.removeEventListener('click', click);
    follow?.abort();
    refusedKey?.abort();
    sequence = null;
  };
}
