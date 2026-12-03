import 'dart:async';

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Keeps the last trusted input modality so subsequent editor and focus events
/// can be attributed to the interaction that produced them.
class InputSource {
  static final _subscribers = <InputSource>{};
  static ChangeSource _lastPointer = ChangeSource.mouse;
  static web.Node? _keyTarget;
  static Timer? _forgetKey, _forgetPointer;
  static bool _keyboardFocus = false, _usingKeyboard = false;
  bool get focusFromKeyboard => _keyboardFocus;
  static final _blur = ((web.Event event) {
    if (event.target == web.window) _keyboardFocus = false;
  }).toJS;
  static const _events = ['keydown', 'keyup', 'pointerdown', 'touchstart'];
  static final _remember = ((web.Event event) {
    if (event.type.startsWith('key')) {
      final key = event as web.KeyboardEvent;
      if (event.isTrusted && (key.key == 'Enter' || key.key == ' ')) {
        _keyTarget = key.target as web.Node?;
        _forgetKey?.cancel();
        _forgetKey = Timer(Duration.zero, () => _keyTarget = null);
      }
      if (event.type == 'keyup') return;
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
    if (!event.isTrusted) return;
    _usingKeyboard = _keyboardFocus;
    if (event.type == 'pointerdown') {
      _lastPointer = _pointerSource(event as web.PointerEvent);
      _forgetPointer?.cancel();
      _forgetPointer = Timer(Duration.zero, () => _forgetPointer = null);
    } else if (event.type == 'touchstart' && _forgetPointer == null) {
      _lastPointer = ChangeSource.touch;
    }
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
    _usingKeyboard = false;
    web.window.removeEventListener('blur', _blur);
    for (final type in _events) {
      web.document.removeEventListener(type, _remember, true.toJS);
    }
    _forgetPointer?.cancel();
    _forgetPointer = null;
    _forgetKey?.cancel();
    _forgetKey = null;
    _keyTarget = null;
    _lastPointer = ChangeSource.mouse;
  }

  static ChangeSource _pointerSource(web.PointerEvent event) {
    if (event.type != 'pointermove' &&
        event.pressure == 0 &&
        (event.width == 0 && event.height == 0 ||
            event.pointerType == 'mouse' &&
                event.width == 1 &&
                event.height == 1 &&
                event.detail == 0)) {
      return ChangeSource.virtual;
    }
    return switch (event.pointerType) {
      'mouse' => ChangeSource.mouse,
      'touch' => ChangeSource.touch,
      'pen' => ChangeSource.pen,
      _ => ChangeSource.virtual,
    };
  }

  static ChangeSource _sourceOf(web.Event event) {
    if (!event.isTrusted) return ChangeSource.programmatic;
    if (event.type.startsWith('key')) return ChangeSource.keyboard;
    if (event.type.startsWith('touch')) return ChangeSource.touch;
    if (event.type == 'click' && event.isA<web.MouseEvent>()) {
      if ((event as web.MouseEvent).detail > 0) return _lastPointer;
      final target = event.target;
      return target != null &&
              target.isA<web.Node>() &&
              _keyTarget?.contains(target as web.Node) == true
          ? ChangeSource.keyboard
          : ChangeSource.virtual;
    }
    if (event.isA<web.PointerEvent>() &&
        (event as web.PointerEvent).pointerType.isNotEmpty) {
      return _pointerSource(event);
    }
    if (event.isA<web.MouseEvent>()) return _lastPointer;
    return _usingKeyboard ? ChangeSource.keyboard : _lastPointer;
  }

  static ChangeSource ofEvent(web.Event event) {
    final current = currentChangeSource;
    if (current == ChangeSource.agent) return current;
    final source = _sourceOf(event);
    return source == ChangeSource.programmatic ? current : source;
  }

  static ActionInput actionInput(web.Event event) {
    if (event.isA<web.KeyboardEvent>()) {
      final key = event as web.KeyboardEvent;
      return ActionInput(
        event: event,
        control: key.ctrlKey,
        alt: key.altKey,
        meta: key.metaKey,
        shift: key.shiftKey,
      );
    }
    if (event.isA<web.MouseEvent>()) {
      final mouse = event as web.MouseEvent;
      return ActionInput(
        event: event,
        control: mouse.ctrlKey,
        alt: mouse.altKey,
        meta: mouse.metaKey,
        shift: mouse.shiftKey,
      );
    }
    return ActionInput(event: event);
  }

  /// Carries the initiating event through controller callbacks and delayed work.
  static T run<T>(web.Event event, T Function() action) =>
      withChangeSource(ofEvent(event), action);
}
