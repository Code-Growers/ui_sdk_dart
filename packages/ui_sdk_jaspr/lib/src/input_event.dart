import 'package:ui_sdk_core/ui_sdk_core.dart' show deferListComposition;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Autofill and scripted edits can dispatch a plain Event for an input change.
bool isComposingInput(web.Event event) =>
    event.isA<web.InputEvent>() && (event as web.InputEvent).isComposing;

/// Some IMEs report the final candidate key only through keyCode 229.
bool isComposingKey(web.KeyboardEvent event) =>
    event.isComposing || event.keyCode == 229;

bool isDeferredListInput(web.Event event) =>
    isComposingInput(event) &&
    deferListComposition(
      (event as web.InputEvent).data ?? '',
      android: web.window.navigator.userAgent.contains('Android'),
    );
