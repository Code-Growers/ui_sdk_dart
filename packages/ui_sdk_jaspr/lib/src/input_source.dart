import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Keeps the last trusted input modality so subsequent editor and focus events
/// can be attributed to the interaction that produced them.
class InputSource {
  static final _subscribers = <InputSource>{};
  static ChangeSource _last = ChangeSource.virtual;
  static bool _keyboardFocus = false;
  bool get focusFromKeyboard => _keyboardFocus;
  static final _blur = ((web.Event event) {
    if (event.target == web.window) _keyboardFocus = false;
  }).toJS;
  static const _events = ['keydown', 'pointerdown', 'touchstart'];
  static final _remember = ((web.Event event) {
    if (event.type == 'keydown') {
      final key = event as web.KeyboardEvent;
      if (key.key == 'Tab' ||
          (!key.altKey &&
              !key.ctrlKey &&
              !key.metaKey &&
              !const {'Alt', 'Control', 'Meta', 'Shift'}.contains(key.key))) {
        _keyboardFocus = true;
      }
    } else {
      _keyboardFocus = false;
    }
    // A touchstart can follow a pen or pointer event. Retain its attribution.
    if (event.type == 'touchstart') return;
    if (!event.isTrusted) return;
    _last = event.type == 'keydown'
        ? ChangeSource.keyboard
        : switch ((event as web.PointerEvent).pointerType) {
            'mouse' => ChangeSource.mouse,
            'touch' => ChangeSource.touch,
            'pen' => ChangeSource.pen,
            _ => ChangeSource.virtual,
          };
  }).toJS;

  void attach() {
    if (!_subscribers.add(this) || _subscribers.length > 1) return;
    web.window.addEventListener('blur', _blur);
    for (final type in _events) {
      web.document.addEventListener(type, _remember, true.toJS);
    }
  }

  void dispose() {
    if (!_subscribers.remove(this) || _subscribers.isNotEmpty) return;
    _keyboardFocus = false;
    web.window.removeEventListener('blur', _blur);
    for (final type in _events) {
      web.document.removeEventListener(type, _remember, true.toJS);
    }
    _last = ChangeSource.virtual;
  }

  T run<T>(web.Event event, T Function() action) {
    final current = currentChangeSource;
    if (current != ChangeSource.programmatic || !event.isTrusted)
      return action();
    return withChangeSource(
      event.type.startsWith('key') ? ChangeSource.keyboard : _last,
      action,
    );
  }
}
