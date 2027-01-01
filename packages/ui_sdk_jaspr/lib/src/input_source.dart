import 'input_event.dart' show isKeyEvent;

import 'dart:async';

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Keeps the last trusted input modality so subsequent editor and focus events
/// can be attributed to the interaction that produced them.
class InputSource {
  static final _documents = <web.Document, int>{};
  web.Document? _document;
  static ChangeSource _lastPointer = ChangeSource.mouse;
  static web.Node? _keyTarget;
  static Timer? _forgetKey, _forgetPointer;
  static bool _keyboardFocus = false, _usingKeyboard = false;
  bool get focusFromKeyboard => _keyboardFocus;
  static web.Element? _pressed;

  /// What was pressed last, until a key is used. Safari doesn't focus a button
  /// it presses, so this stands in for focus there.
  static web.Element? get lastPressed => _pressed;
  static final _blur = ((web.Event event) {
    if (event.target == event.currentTarget) _keyboardFocus = false;
  }).toJS;
  static const _events = ['keydown', 'keyup', 'pointerdown', 'touchstart'];
  static final _remember = ((web.Event event) {
    if (event.type.startsWith('key')) {
      // A keydown with no key, like the one autofill sends, isn't a key.
      if (!isKeyEvent(event)) return;
      final key = event as web.KeyboardEvent;
      if (event.isTrusted && (key.key == 'Enter' || key.key == ' ')) {
        _keyTarget = key.target as web.Node?;
        _forgetKey?.cancel();
        _forgetKey = Timer(Duration.zero, () => _keyTarget = null);
      }
      if (event.type == 'keyup') return;
      _pressed = null;
      if (key.key == 'Tab' ||
          (!key.altKey &&
              !key.ctrlKey &&
              !key.metaKey &&
              !const {'Alt', 'Control', 'Meta', 'Shift'}.contains(key.key))) {
        _keyboardFocus = true;
      }
    } else {
      _keyboardFocus = false;
      final target = event.composedPath().toDart.firstOrNull;
      _pressed = target != null && target.isA<web.Element>()
          ? target as web.Element
          : null;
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

  // The modality is shared, but each document needs its own capture listeners.
  void attach([web.Document? document]) {
    final doc = document ?? web.document;
    if (_document == doc) return;
    dispose();
    _document = doc;
    final count = _documents[doc] ?? 0;
    _documents[doc] = count + 1;
    if (count != 0) return;
    doc.defaultView?.addEventListener('blur', _blur);
    for (final type in _events) {
      doc.addEventListener(type, _remember, true.toJS);
    }
  }

  void dispose() {
    final doc = _document;
    if (doc == null) return;
    _document = null;
    final count = _documents[doc]!;
    if (count > 1) {
      _documents[doc] = count - 1;
      return;
    }
    _documents.remove(doc);
    doc.defaultView?.removeEventListener('blur', _blur);
    for (final type in _events) {
      doc.removeEventListener(type, _remember, true.toJS);
    }
    if (_documents.isNotEmpty) return;
    _keyboardFocus = false;
    _usingKeyboard = false;
    _forgetPointer?.cancel();
    _forgetPointer = null;
    _forgetKey?.cancel();
    _forgetKey = null;
    _keyTarget = null;
    _pressed = null;
    _lastPointer = ChangeSource.mouse;
  }

  static ChangeSource _pointerSource(web.PointerEvent event) => _pointerKind(
    type: event.type,
    touchScreen: web.window.navigator.maxTouchPoints > 0,
    pointerType: event.pointerType,
    width: event.width,
    height: event.height,
    pressure: event.pressure,
    detail: event.detail,
  );

  static ChangeSource _sourceOf(web.Event event) {
    final pointer = event.isA<web.PointerEvent>()
        ? event as web.PointerEvent
        : null;
    final mouse = event.isA<web.MouseEvent>() ? event as web.MouseEvent : null;
    final target = event.target;
    return classify(
      type: event.type,
      touchScreen: web.window.navigator.maxTouchPoints > 0,
      isTrusted: event.isTrusted,
      mouse: mouse != null,
      pointerType: pointer?.pointerType,
      width: pointer?.width ?? 0,
      height: pointer?.height ?? 0,
      pressure: pointer?.pressure,
      detail: mouse?.detail ?? 0,
      button: mouse?.button,
      ctrlKey: mouse?.ctrlKey ?? false,
      fromKeyTarget:
          target != null &&
          target.isA<web.Node>() &&
          _keyTarget?.contains(target as web.Node) == true,
    );
  }

  /// Says where an event with these facts came from, the way [ofEvent] does
  /// before it falls back to the ambient source for programmatic events.
  ///
  /// Pure so that tests can describe trusted events, which a page can't
  /// dispatch. [mouse] says the event is a mouse event (pointer events are);
  /// [pointerType] is set for pointer events only; [fromKeyTarget] says the
  /// target sits inside the element a trusted Enter or Space just pressed.
  static ChangeSource classify({
    required String type,
    bool isTrusted = true,
    bool mouse = false,
    bool touchScreen = false,
    String? pointerType,
    num width = 0,
    num height = 0,
    num? pressure,
    int detail = 0,
    int? button,
    bool ctrlKey = false,
    bool fromKeyTarget = false,
  }) {
    if (!isTrusted) return ChangeSource.programmatic;
    if (type.startsWith('key') ||
        (type == 'contextmenu' &&
            button != null &&
            button != 2 &&
            !ctrlKey &&
            pointerType != 'touch' &&
            pointerType != 'pen')) {
      return ChangeSource.keyboard;
    }
    if (type.startsWith('touch')) return ChangeSource.touch;
    if (type == 'click' && (mouse || pointerType != null)) {
      // Firefox gives Enter on a link a click count of 1.
      if (fromKeyTarget) return ChangeSource.keyboard;
      return detail > 0 ? _lastPointer : ChangeSource.virtual;
    }
    if (pointerType != null && pointerType.isNotEmpty) {
      return _pointerKind(
        type: type,
        touchScreen: touchScreen,
        pointerType: pointerType,
        width: width,
        height: height,
        pressure: pressure,
        detail: detail,
      );
    }
    if (mouse || pointerType != null) return _lastPointer;
    return _usingKeyboard ? ChangeSource.keyboard : _lastPointer;
  }

  // A pointer with no size and no pressure, or a 1x1 mouse on a touch screen with neither
  // pressure nor clicks, is one a screen reader made up.
  static ChangeSource _pointerKind({
    required String type,
    required String pointerType,
    required bool touchScreen,
    required num width,
    required num height,
    required num? pressure,
    required int detail,
  }) {
    if (type != 'pointermove' &&
        pressure == 0 &&
        (width == 0 && height == 0 ||
            touchScreen &&
                pointerType == 'mouse' &&
                width == 1 &&
                height == 1 &&
                detail == 0)) {
      return ChangeSource.virtual;
    }
    return switch (pointerType) {
      'mouse' => ChangeSource.mouse,
      'touch' => ChangeSource.touch,
      'pen' => ChangeSource.pen,
      _ => ChangeSource.virtual,
    };
  }

  static ChangeSource ofEvent(web.Event event) {
    final current = currentChangeSource;
    if (current == ChangeSource.agent) return current;
    final source = _sourceOf(event);
    return source == ChangeSource.programmatic ? current : source;
  }

  static ActionInput actionInput(web.Event event) {
    if (isKeyEvent(event)) {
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
