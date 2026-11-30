import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Keeps the last trusted input modality so subsequent editor and focus events
/// can be attributed to the interaction that produced them.
class InputSource {
  static final _subscribers = <InputSource>{};
  static ChangeSource _last = ChangeSource.virtual;
  static final _remember = ((web.Event event) {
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
    for (final type in const ['keydown', 'pointerdown']) {
      web.document.addEventListener(type, _remember, true.toJS);
    }
  }

  void dispose() {
    if (!_subscribers.remove(this) || _subscribers.isNotEmpty) return;
    for (final type in const ['keydown', 'pointerdown']) {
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
