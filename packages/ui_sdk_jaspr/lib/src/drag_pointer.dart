import 'input_event.dart' show isKeyEvent;

import 'package:ui_sdk_core/ui_sdk_core.dart' show isDrag;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'drag_press.dart';
import 'drag_session.dart' show DragClickGuard;
import 'pointer_position.dart';

/// The latest pointer position and the movement accumulated since the last frame.
typedef PointerSample = ({
  double x,
  double y,
  double movementX,
  double movementY,
  bool locked,
  web.PointerEvent event,
});

final _lockOwner = Expando<_PointerDrag>();

/// Follows one pointer in its document. The release is heard before it reaches
/// the element, so a handler in the page that stops the event can't leave the
/// drag running. Pending moves flush before the end
/// callback. Calling the returned cleanup discards them and detaches silently.
void Function() bindDrag(
  web.HTMLElement element,
  web.PointerEvent down, {
  required void Function(PointerSample sample) onMove,
  required void Function(web.PointerEvent event, bool cancelled) onEnd,
  double threshold = 0,
  bool Function(web.PointerEvent event)? onStart,
  bool lock = false,
  bool cancelOnEscape = false,
}) {
  final drag = _PointerDrag(
    element,
    down,
    onMove,
    onEnd,
    threshold,
    onStart,
    lock,
    cancelOnEscape,
  );
  drag.bind();
  return drag.stop;
}

class _PointerDrag {
  _PointerDrag(
    this.element,
    this.down,
    this.onMove,
    this.onEnd,
    this.threshold,
    this.onStart,
    this.lock,
    this.cancelOnEscape,
  ) : last = down,
      x = down.viewportX,
      y = down.viewportY,
      started = threshold == 0 && onStart == null;
  final web.HTMLElement element;
  final web.PointerEvent down;
  final void Function(PointerSample) onMove;
  final void Function(web.PointerEvent, bool) onEnd;
  final double threshold;
  final bool Function(web.PointerEvent)? onStart;
  final bool lock, cancelOnEscape;
  late final doc = element.ownerDocument!;
  late final view = doc.defaultView ?? web.window;
  late final guard = DragClickGuard(doc);
  web.PointerEvent last;
  bool started, dragged = false, stopped = false, locked = false;
  double x, y, dx = 0, dy = 0;
  int? frame;

  void bind() {
    markDragPress(down);
    if (threshold == 0) capture();
    doc.addEventListener('pointermove', move);
    doc.addEventListener('pointerup', release, true.toJS);
    doc.addEventListener('pointercancel', release, true.toJS);
    view.addEventListener('blur', blur);
    if (started && cancelOnEscape) {
      doc.addEventListener('keydown', escape, true.toJS);
    }
  }

  void capture() {
    try {
      capturePointer(element, down.pointerId);
    } catch (_) {
      // Document listeners also handle synthetic and uncaptured pointers.
    }
  }

  Future<void> requestLock() async {
    _lockOwner[element] = this;
    try {
      await element.requestPointerLock().toDart;
      if (stopped &&
          _lockOwner[element] == this &&
          doc.pointerLockElement == element) {
        doc.exitPointerLock();
      }
    } catch (_) {
      // Relative sampling is optional when pointer lock is unavailable.
    } finally {
      if (_lockOwner[element] == this) _lockOwner[element] = null;
    }
  }

  late final move = ((web.PointerEvent event) {
    if (event.pointerId != down.pointerId) return;
    if (event.pointerType == 'mouse' && event.buttons == 0) {
      end(event, false);
      return;
    }
    final nextX = event.viewportX, nextY = event.viewportY;
    final fromX = nextX - down.viewportX, fromY = nextY - down.viewportY;
    if (!started) {
      if (fromX.abs() < threshold && fromY.abs() < threshold) return;
      started = true;
      if (onStart?.call(event) == false || stopped) {
        stop();
        return;
      }
      if (threshold > 0) capture();
      if (cancelOnEscape) doc.addEventListener('keydown', escape, true.toJS);
    }
    if (!dragged && isDrag(fromX, fromY)) {
      dragged = true;
      if (lock && down.pointerType == 'mouse') requestLock();
    }
    locked = doc.pointerLockElement == element;
    dx += locked ? event.movementX : nextX - x;
    dy += locked ? event.movementY : nextY - y;
    x = nextX;
    y = nextY;
    last = event;
    frame ??= view.requestAnimationFrame(report);
  }).toJS;

  late final report = ((num _) => flush()).toJS;
  void flush() {
    if (frame == null) return;
    frame = null;
    final sample = (
      x: x,
      y: y,
      movementX: dx,
      movementY: dy,
      locked: locked,
      event: last,
    );
    dx = dy = 0;
    onMove(sample);
  }

  late final release = ((web.PointerEvent event) {
    if (event.pointerId != down.pointerId) return;
    final cancelled = event.type == 'pointercancel';
    if (dragged && !cancelled) guard.arm(pointer: down.pointerId);
    end(event, cancelled);
  }).toJS;

  late final escape = ((web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    if (event.key != 'Escape') return;
    event.preventDefault();
    event.stopPropagation();
    if (dragged) guard.arm(pointer: down.pointerId, untilRelease: true);
    end(last, true);
  }).toJS;

  late final blur = ((web.Event _) => end(last, true)).toJS;

  void end(web.PointerEvent event, bool cancelled) {
    final pending = frame;
    if (pending != null) view.cancelAnimationFrame(pending);
    try {
      flush();
    } finally {
      if (!stopped) {
        stop();
        onEnd(event, cancelled);
      }
    }
  }

  void stop() {
    if (stopped) return;
    stopped = true;
    if (frame case final id?) view.cancelAnimationFrame(id);
    frame = null;
    doc.removeEventListener('pointermove', move);
    doc.removeEventListener('pointerup', release, true.toJS);
    doc.removeEventListener('pointercancel', release, true.toJS);
    view.removeEventListener('blur', blur);
    doc.removeEventListener('keydown', escape, true.toJS);
    if (element.hasPointerCapture(down.pointerId)) {
      element.releasePointerCapture(down.pointerId);
    }
    if (lock && doc.pointerLockElement == element) doc.exitPointerLock();
  }
}
