import 'package:universal_web/web.dart' as web;

final _followed = Expando<bool>();

void markDragPress(web.Event down) => _followed[down] = true;

/// Whether a child drag already claimed this bubbling press.
bool isDragPress(web.Event event) => _followed[event] == true;

/// Tracks one press through listener replacement, including a missed release.
class DragPressOwner {
  web.PointerEvent? _down;
  void Function()? _stop;
  bool owns(web.PointerEvent event) => _down == event;

  bool accepts(web.PointerEvent event) {
    if (event.button != 0 ||
        event.defaultPrevented ||
        !event.isPrimary &&
            event.pointerType != 'mouse' &&
            event.pointerType.isNotEmpty) {
      return false;
    }
    final old = _down;
    if (old != null && old != event && old.pointerType == event.pointerType) {
      cancel();
    }
    return _down == null;
  }

  void claim(web.PointerEvent event, void Function() stop) {
    _down = event;
    _stop = stop;
  }

  void release() {
    _down = null;
    _stop = null;
  }

  void cancel() => _stop?.call();
}
