import 'dart:async';

import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart' show NumberFormEvent;
import 'package:universal_web/web.dart' as web;

/// Dispatches from the form proxy after a controlled owner has rendered.
void dispatchNumberFormEvent(
  GlobalNodeKey<web.HTMLInputElement> proxy,
  NumberFormEvent event,
  String? Function() readValue,
) {
  final input = proxy.currentNode;
  if (input == null) return;
  scheduleMicrotask(() {
    if (!input.isConnected || proxy.currentNode != input) return;
    final value = readValue();
    if (value == null) return;
    input.value = value;
    input.dispatchEvent(
      web.Event(
        event.name,
        web.EventInit(bubbles: true, composed: event == NumberFormEvent.input),
      ),
    );
  });
}
