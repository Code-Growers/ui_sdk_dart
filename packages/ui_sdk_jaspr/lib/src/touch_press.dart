import 'dart:async';

import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// A touch press in a list whose field may blur before the press's click.
///
/// Some touch browsers, like iOS in-app webviews, blur the field at the end
/// of a tap on an item even though the item canceled its press, before the
/// tap's click. Acting on that blur once the press ends lets the click land
/// on the item that was pressed.
class TouchPress {
  static const wait = Duration(seconds: 1);
  static const _ends = ['click', 'pointercancel', 'pointerdown'];

  JSFunction? _listener;
  Timer? _timer;
  void Function()? _held;

  /// Starts following a press on the list, when it's a touch.
  void start(web.Event event) {
    if (!event.isA<web.PointerEvent>() ||
        (event as web.PointerEvent).pointerType != 'touch') {
      return;
    }
    cancel();
    final listener = ((web.Event _) => _end()).toJS;
    _listener = listener;
    for (final type in _ends) {
      web.document.addEventListener(type, listener, true.toJS);
    }
  }

  /// Runs [leave] once the touch press in progress ends, and says whether one is.
  bool hold(void Function() leave) {
    if (_listener == null) return false;
    _held = leave;
    _timer?.cancel();
    _timer = Timer(wait, _end);
    return true;
  }

  void _end() {
    final leave = _held;
    cancel();
    // After the click's own handlers.
    if (leave != null) Timer.run(leave);
  }

  void cancel() {
    if (_listener case final listener?) {
      for (final type in _ends) {
        web.document.removeEventListener(type, listener, true.toJS);
      }
    }
    _listener = null;
    _timer?.cancel();
    _timer = null;
    _held = null;
  }
}
