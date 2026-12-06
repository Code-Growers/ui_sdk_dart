import 'dart:async';

import 'input_event.dart' show isKeyEvent;

import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

@JS('Reflect.has')
external bool _has(JSObject target, String property);

@JS('CloseWatcher')
extension type _CloseWatcher._(JSObject _) implements web.EventTarget {
  external _CloseWatcher();
  external void destroy();
}

/// The frontmost Android dialog owns system Back, including nonmodal dialogs.
class DialogBack {
  web.HTMLDialogElement? _panel;
  _CloseWatcher? _watcher;
  web.KeyboardEvent? _escape;

  bool get android => web.window.navigator.userAgent.contains('Android');

  late final _key = ((web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    if (event.key == 'Escape') _escape = event;
  }).toJS;

  bool get handledEscape {
    final event = _escape;
    return event != null &&
        event.defaultPrevented &&
        web.window.performance.now() - event.timeStamp < 100;
  }

  void update(web.HTMLDialogElement? panel, void Function(web.Event) close) {
    if (panel == _panel || !android) return;
    if (_panel == null) {
      web.window.addEventListener('keydown', _key, true.toJS);
    }
    _watcher?.destroy();
    _watcher = null;
    _panel = panel;
    if (panel == null) {
      web.window.removeEventListener('keydown', _key, true.toJS);
      _escape = null;
      return;
    }

    if (!_has(web.window, 'CloseWatcher')) return;
    void arm() {
      if (_panel != panel) return;
      final _CloseWatcher watcher;
      try {
        watcher = _CloseWatcher();
      } catch (_) {
        return;
      }
      // The SDK handles Escape and this watcher handles system Back. A second
      // native close request could bypass a controller's veto.
      if (!panel.hasAttribute('closedby')) {
        panel.setAttribute('closedby', 'none');
      }
      _watcher = watcher;
      watcher.addEventListener(
        'close',
        ((web.Event event) {
          if (_watcher != watcher) return;
          _watcher = null;
          if (!handledEscape) close(event);
          // CloseWatcher is one-shot. A controlled owner or a veto can keep
          // the dialog open through this request.
          if (_panel == panel && _watcher == null) arm();
        }).toJS,
      );
    }

    arm();
  }
}

List<void Function()>? _answering;
web.KeyboardEvent? _lastEscape;
var _listeningEscape = false;

/// Whether this close request is the first of one back gesture. One gesture
/// asks every watcher made with no user activation between them, newest
/// first, like a menu's and its submenu's opened by hover, and a dialog's
/// around them. Only the topmost answers; the others watch again after it.
bool claimBackGesture() {
  if (_answering != null) return false;
  final rewatch = _answering = [];
  Timer.run(() {
    _answering = null;
    for (final watch in rewatch.reversed) {
      watch();
    }
  });
  return true;
}

/// Android's back gesture for a popup that isn't a dialog, like a menu,
/// select, combobox or popover, through a CloseWatcher. A Back the popup
/// refuses keeps the watcher while the page has a user activation to spend;
/// without one, the next Back leaves the page.
class PopupBack {
  web.Element? _panel;
  _CloseWatcher? _watcher;

  static bool get android => web.window.navigator.userAgent.contains('Android');

  static final _key = ((web.KeyboardEvent event) {
    if (isKeyEvent(event) && event.key == 'Escape') _lastEscape = event;
  }).toJS;

  // A close request for an Escape a popup just handled is ignored, so one
  // key press never closes two popups.
  static bool get _handledEscape {
    final event = _lastEscape;
    return event != null &&
        event.defaultPrevented &&
        web.window.performance.now() - event.timeStamp < 100;
  }

  /// Watches Back while [panel] is open; [close] asks the popup to close.
  void update(web.Element? panel, void Function(web.Event) close) {
    if (panel == _panel) return;
    _watcher?.destroy();
    _watcher = null;
    _panel = panel;
    if (panel == null || !android || !_has(web.window, 'CloseWatcher')) return;
    if (!_listeningEscape) {
      _listeningEscape = true;
      web.window.addEventListener('keydown', _key, true.toJS);
    }
    void watch() {
      if (_panel != panel) return;
      final _CloseWatcher watcher;
      try {
        watcher = _CloseWatcher();
      } catch (_) {
        return;
      }
      _watcher = watcher;
      var answered = false;
      watcher.addEventListener(
        'cancel',
        ((web.Event event) {
          if (claimBackGesture() && !_handledEscape) {
            answered = true;
            close(event);
          }
          // The popup stays open until it renders closed, and the others keep
          // their watchers.
          event.preventDefault();
        }).toJS,
      );
      watcher.addEventListener(
        'close',
        ((web.Event event) {
          if (_watcher == watcher) _watcher = null;
          if (answered) return;
          // Without a user activation, the request skips cancel.
          if (claimBackGesture() && !_handledEscape) {
            close(event);
          } else {
            _answering?.add(watch);
          }
        }).toJS,
      );
    }

    watch();
  }
}
