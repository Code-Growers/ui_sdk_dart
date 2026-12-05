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
      if (!panel.hasAttribute('closedby'))
        panel.setAttribute('closedby', 'none');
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
