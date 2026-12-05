@TestOn('browser')
library;

import 'dart:js_interop_unsafe';

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Ports of the pinned upstream experiment-blocks.test.ts `bindLayer` cases
/// that need a document: bindLayerElement listens on its element's own.

void main() {
  test('Escape and an outside press ask the topmost layer to close', () {
    final outer = web.HTMLDivElement(), inner = web.HTMLDivElement();
    final outside = web.HTMLButtonElement();
    web.document.body!.append(outer);
    web.document.body!.append(inner);
    web.document.body!.append(outside);
    addTearDown(() {
      outer.remove();
      inner.remove();
      outside.remove();
    });
    final outerCalls = <(LayerDismissReason, String)>[];
    final innerCalls = <(LayerDismissReason, String)>[];
    final offOuter = bindLayerElement(
      outer,
      onDismiss: (reason, event) => outerCalls.add((reason, event.type)),
    );
    final offInner = bindLayerElement(
      inner,
      onDismiss: (reason, event) => innerCalls.add((reason, event.type)),
    );
    web.document.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'Escape', bubbles: true),
      ),
    );
    expect(innerCalls, [(LayerDismissReason.escapeKey, 'keydown')]);
    expect(outerCalls, isEmpty);
    offInner();
    outside.dispatchEvent(
      web.PointerEvent(
        'pointerdown',
        web.PointerEventInit(bubbles: true, composed: true),
      ),
    );
    expect(outerCalls, [(LayerDismissReason.outsidePress, 'pointerdown')]);
    offOuter();
  });

  test('a layer in an iframe hears Escape and outside presses there', () {
    final frame = web.HTMLIFrameElement();
    web.document.body!.append(frame);
    addTearDown(() => frame.remove());
    final doc = frame.contentDocument!;
    final panel = doc.createElement('div');
    final outside = doc.createElement('button');
    doc.body!.append(panel);
    doc.body!.append(outside);
    // The iframe's own event classes, as its document's events are.
    final view = frame.contentWindow! as JSObject;
    web.Event make(String kind, String type, Map<String, Object> init) =>
        (view[kind]! as JSFunction).callAsConstructor<web.Event>(
          type.toJS,
          init.jsify(),
        );
    final dismissed = <LayerDismissReason>[];
    final off = bindLayerElement(
      panel,
      onDismiss: (reason, _) => dismissed.add(reason),
    );
    panel.dispatchEvent(
      make('KeyboardEvent', 'keydown', {'key': 'Escape', 'bubbles': true}),
    );
    outside.dispatchEvent(
      make('PointerEvent', 'pointerdown', {'bubbles': true, 'composed': true}),
    );
    expect(dismissed, [
      LayerDismissReason.escapeKey,
      LayerDismissReason.outsidePress,
    ]);
    off();
    // Once unbound, the iframe's presses reach nothing.
    outside.dispatchEvent(
      make('PointerEvent', 'pointerdown', {'bubbles': true, 'composed': true}),
    );
    expect(dismissed, hasLength(2));
  });
}
