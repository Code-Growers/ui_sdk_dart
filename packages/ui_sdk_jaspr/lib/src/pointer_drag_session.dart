import 'package:ui_sdk_core/ui_sdk_core.dart' show isDrag;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'drag_pointer.dart';
import 'drag_press.dart';
import 'drag_session.dart' show DragClickGuard;
import 'pointer_position.dart';

/// Owns one pointer gesture for a control. Call [cancel] when it unmounts.
class PointerDragSession {
  final _owner = DragPressOwner();

  /// A fresh primary press of the same kind cancels a stale gesture before
  /// the caller checks component state. A bubbling repeat of the press is ignored.
  bool accepts(web.PointerEvent down) => _owner.accepts(down);

  bool start(
    web.HTMLElement element,
    web.PointerEvent down, {
    required void Function(PointerSample sample) onMove,
    required void Function(web.PointerEvent event, bool cancelled) onEnd,
    double threshold = 0,
    bool Function(web.PointerEvent event)? onStart,
    bool lock = false,
    bool cancelOnEscape = false,
  }) {
    if (!accepts(down)) return false;
    _follow(
      element,
      down,
      threshold: threshold,
      onStart: onStart,
      lock: lock,
      cancelOnEscape: cancelOnEscape,
      onMove: onMove,
      onEnd: onEnd,
    );
    return true;
  }

  /// Watches the press without capturing it until [pick] returns true. A null
  /// result waits for more movement. A false result yields to another gesture.
  bool startOnMove(
    web.HTMLElement element,
    web.PointerEvent down, {
    required bool? Function(web.PointerEvent move) pick,
    required void Function(PointerSample sample) onMove,
    required void Function(web.PointerEvent event, bool cancelled) onEnd,
    void Function(web.PointerEvent up)? onTap,
    double threshold = 0,
    bool Function(web.PointerEvent event)? onStart,
    bool lock = false,
    bool cancelOnEscape = false,
  }) {
    if (!accepts(down)) return false;
    final doc = element.ownerDocument!;
    late final JSFunction move, release;
    void stopWaiting() {
      doc.removeEventListener('pointermove', move);
      doc.removeEventListener('pointerup', release, true.toJS);
      doc.removeEventListener('pointercancel', release, true.toJS);
      _owner.release();
    }

    move = ((web.PointerEvent event) {
      if (event.pointerId != down.pointerId) return;
      final decision = pick(event);
      if (decision == null || !_owner.owns(down)) return;
      stopWaiting();
      if (!decision) return;
      // Pointer moves use button -1 even while the primary button is held.
      markDragPress(down);
      _follow(
        element,
        event,
        threshold: threshold,
        lock: lock,
        cancelOnEscape: cancelOnEscape,
        onStart: onStart,
        onMove: onMove,
        onEnd: (up, cancelled) {
          bool movedFrom(web.PointerEvent from) => isDrag(
            up.viewportX - from.viewportX,
            up.viewportY - from.viewportY,
          );
          if (!cancelled && movedFrom(down) && !movedFrom(event)) {
            DragClickGuard(doc).arm(pointer: down.pointerId);
          }
          onEnd(up, cancelled);
        },
      );
    }).toJS;
    release = ((web.PointerEvent event) {
      if (event.pointerId != down.pointerId) return;
      stopWaiting();
      if (event.type == 'pointerup') onTap?.call(event);
    }).toJS;
    _owner.claim(down, stopWaiting);
    doc.addEventListener('pointermove', move);
    doc.addEventListener('pointerup', release, true.toJS);
    doc.addEventListener('pointercancel', release, true.toJS);
    return true;
  }

  void _follow(
    web.HTMLElement element,
    web.PointerEvent down, {
    required void Function(PointerSample) onMove,
    required void Function(web.PointerEvent, bool) onEnd,
    required double threshold,
    required bool Function(web.PointerEvent)? onStart,
    required bool lock,
    required bool cancelOnEscape,
  }) {
    final stop = bindDrag(
      element,
      down,
      threshold: threshold,
      lock: lock,
      cancelOnEscape: cancelOnEscape,
      onMove: onMove,
      onStart: onStart == null
          ? null
          : (event) {
              final accepted = onStart(event);
              if (!accepted && _owner.owns(down)) _owner.release();
              return accepted;
            },
      onEnd: (up, cancelled) {
        if (!_owner.owns(down)) return;
        _owner.release();
        onEnd(up, cancelled);
      },
    );
    _owner.claim(down, () {
      _owner.release();
      stop();
      onEnd(down, true);
    });
  }

  void cancel() => _owner.cancel();
}
