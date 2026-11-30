import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Autofill and scripted edits can dispatch a plain Event for an input change.
bool isComposingInput(web.Event event) =>
    event.isA<web.InputEvent>() && (event as web.InputEvent).isComposing;
