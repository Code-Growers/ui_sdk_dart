import 'input_event.dart' show isKeyEvent;

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'pointer_position.dart';
import 'drag_session.dart';

/// Binds a hold to an existing element. Short pointer presses retain their
/// native click, and a short configured key press activates the element once.
/// Calling the returned cleanup stops timers and removes all event listeners.
void Function() bindHold(
  web.HTMLElement element, {
  Duration delay = const Duration(milliseconds: 500),
  Duration? repeat,
  double tolerance = 10,
  List<String> keys = const [' ', 'Enter'],
  bool Function()? disabled,
  bool? Function(HoldDetails<web.Event>)? onPress,
  bool? Function(HoldDetails<web.Event>, int count)? onHold,
  void Function(HoldEndDetails<web.Event>)? onEnd,
}) {
  final doc = element.ownerDocument!, view = doc.defaultView ?? web.window;
  final clicks = DragClickGuard(doc);
  final gesture = HoldGesture<web.Event>(
    delay: delay,
    repeat: repeat,
    tolerance: tolerance,
    disabled: disabled,
    onPress: onPress,
    onHold: (details, count) {
      element.setAttribute('data-held', '');
      return onHold?.call(details, count);
    },
  );
  int? pointer;
  String? key, blockedKey;
  final binding = web.AbortController();
  web.AbortController? session;
  void listen(
    web.EventTarget target,
    String type,
    JSFunction callback,
    web.AbortController group, {
    bool capture = false,
  }) {
    target.addEventListener(
      type,
      callback,
      web.AddEventListenerOptions(signal: group.signal, capture: capture),
    );
  }

  void finish(web.Event event, {bool cancelled = false}) {
    if (session == null) return;
    final end = gesture.end(event, cancelled: cancelled);
    if (end == null) return;
    final id = pointer, pressedKey = key;
    session?.abort();
    session = null;
    pointer = null;
    key = null;
    element.removeAttribute('data-holding');
    element.removeAttribute('data-held');
    if (id != null &&
        (end.held || cancelled) &&
        event.type != 'pointercancel') {
      final released =
          event.type == 'pointerup' ||
          event.type == 'pointermove' && !cancelled;
      clicks.arm(
        pointer: released ? null : id,
        untilRelease: !released,
        touch: end.input == HoldInput.touch,
      );
    }
    if (pressedKey != null && cancelled && doc.activeElement == element) {
      blockedKey = pressedKey;
    }
    onEnd?.call(end);
    if (pressedKey != null && !end.held && !cancelled) element.click();
  }

  web.AbortController attach() {
    final group = session = web.AbortController();
    element.setAttribute('data-holding', '');
    listen(
      doc,
      'keydown',
      ((web.KeyboardEvent event) {
        if (!isKeyEvent(event)) return;
        if (event.key != 'Escape') return;
        event.preventDefault();
        event.stopPropagation();
        finish(event, cancelled: true);
      }).toJS,
      group,
      capture: true,
    );
    listen(
      view,
      'blur',
      ((web.Event event) => finish(event, cancelled: true)).toJS,
      group,
    );
    return group;
  }

  listen(
    element,
    'pointerdown',
    ((web.PointerEvent event) {
      if (event.defaultPrevented ||
          event.button != 0 ||
          !event.isPrimary && event.pointerType != 'mouse') {
        return;
      }
      final input = switch (event.pointerType) {
        'touch' => HoldInput.touch,
        'pen' => HoldInput.pen,
        _ => HoldInput.mouse,
      };
      if (!gesture.start(event, input)) return;
      pointer = event.pointerId;
      final group = attach();
      listen(
        doc,
        'pointermove',
        ((web.PointerEvent move) {
          if (move.pointerId != pointer) return;
          if (input == HoldInput.mouse && move.buttons == 0) {
            finish(move);
          } else if (gesture.exceedsTolerance(
            move.viewportX - event.viewportX,
            move.viewportY - event.viewportY,
          )) {
            finish(move, cancelled: true);
          }
        }).toJS,
        group,
      );
      // Heard in capture, before a handler in the page can stop the release.
      for (final type in ['pointerup', 'pointercancel']) {
        listen(
          doc,
          type,
          ((web.PointerEvent up) {
            if (up.pointerId == pointer) {
              finish(up, cancelled: type == 'pointercancel');
            }
          }).toJS,
          group,
          capture: true,
        );
      }
      if (input != HoldInput.mouse) {
        listen(
          doc,
          'contextmenu',
          ((web.Event menu) => menu.preventDefault()).toJS,
          group,
        );
      }
    }).toJS,
    binding,
  );
  listen(
    element,
    'keydown',
    ((web.KeyboardEvent event) {
      if (!isKeyEvent(event)) return;
      if (event.target != element || !keys.contains(event.key)) return;
      if (blockedKey == event.key || gesture.input == HoldInput.keyboard) {
        event.preventDefault();
        return;
      }
      if (event.repeat ||
          event.defaultPrevented ||
          event.altKey ||
          event.ctrlKey ||
          event.metaKey) {
        return;
      }
      if (!gesture.start(event, HoldInput.keyboard)) return;
      key = event.key;
      attach();
      event.preventDefault();
    }).toJS,
    binding,
  );
  listen(
    element,
    'keyup',
    ((web.KeyboardEvent event) {
      if (!isKeyEvent(event)) return;
      if (event.key == blockedKey) {
        blockedKey = null;
        event.preventDefault();
      } else if (event.key == key) {
        event.preventDefault();
        finish(event);
      }
    }).toJS,
    binding,
  );
  listen(
    element,
    'blur',
    ((web.Event event) {
      finish(event, cancelled: true);
      blockedKey = null;
    }).toJS,
    binding,
  );

  element.style.setProperty('--hold-delay', '${delay.inMilliseconds}ms');
  element.style.setProperty('-webkit-touch-callout', 'none');
  return () {
    binding.abort();
    session?.abort();
    gesture.dispose();
    clicks.clear();
    element.removeAttribute('data-holding');
    element.removeAttribute('data-held');
    element.style.removeProperty('--hold-delay');
    element.style.removeProperty('-webkit-touch-callout');
  };
}
