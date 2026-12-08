import 'package:ui_sdk_core/ui_sdk_core.dart' show deferListComposition;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Autofill and scripted edits can dispatch a plain Event for an input change.
bool isComposingInput(web.Event event) =>
    event.isA<web.InputEvent>() && (event as web.InputEvent).isComposing;

/// Whether [event] is a key event with a key. A keydown with no key, like
/// the one Chrome's autofill sends, isn't one, and a key event from another
/// frame, like an iframe's, still is.
bool isKeyEvent(web.Event event) =>
    _MaybeKey(event as JSObject).key.typeofEquals('string');

extension type _MaybeKey(JSObject _) implements JSObject {
  external JSAny? get key;
}

/// Some IMEs report the final candidate key only through keyCode 229.
bool isComposingKey(web.KeyboardEvent event) =>
    event.isComposing || event.keyCode == 229;

bool isDeferredListInput(web.Event event) =>
    isComposingInput(event) &&
    deferListComposition(
      (event as web.InputEvent).data ?? '',
      android: web.window.navigator.userAgent.contains('Android'),
    );

/// Whether a wheel event scrolls the given axis, including Shift+wheel.
bool wheelOnAxis(web.WheelEvent event, {required bool vertical}) {
  final shifted = event.shiftKey && event.deltaX == 0;
  return vertical
      ? !shifted && event.deltaY != 0
      : (shifted ? event.deltaY : event.deltaX) != 0;
}
