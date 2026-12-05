import 'package:universal_web/js_interop.dart';

import 'dart:js_interop_unsafe';

import 'package:universal_web/web.dart' as web;

web.Node? _nodeAt(web.Document doc, double x, double y) {
  final d = doc as JSObject;
  if (d.has('caretPositionFromPoint')) {
    final position = d.callMethod<JSObject?>(
      'caretPositionFromPoint'.toJS,
      x.toJS,
      y.toJS,
    );
    return position?.getProperty<web.Node?>('offsetNode'.toJS);
  }
  if (d.has('caretRangeFromPoint')) {
    final range = d.callMethod<web.Range?>(
      'caretRangeFromPoint'.toJS,
      x.toJS,
      y.toJS,
    );
    return range?.startContainer;
  }
  return null;
}

/// Whether a press landed on selectable text, rather than around it. A mouse
/// drag that starts there selects the text, so it doesn't swipe.
bool pressedSelectableText(web.PointerEvent event) {
  final target = event.target;
  if (target == null || !target.isA<web.Node>()) return false;
  final doc = (target as web.Node).ownerDocument;
  if (doc == null) return false;
  final x = event.clientX.toDouble(), y = event.clientY.toDouble();
  final node = _nodeAt(doc, x, y);
  if (node == null || node.nodeType != web.Node.TEXT_NODE) return false;
  // `user-select: auto` takes its parent's, which Firefox doesn't compute.
  for (var el = node.parentElement; el != null; el = el.parentElement) {
    final style = web.window.getComputedStyle(el);
    final own = style.getPropertyValue('user-select');
    final value = own.isNotEmpty
        ? own
        : style.getPropertyValue('-webkit-user-select');
    if (value == 'none') return false;
    if (value.isNotEmpty && value != 'auto') break;
  }
  final range = doc.createRange()..selectNodeContents(node);
  final rects = range.getClientRects();
  for (var i = 0; i < rects.length; i++) {
    final r = rects.item(i)!;
    if (x >= r.left && x <= r.right && y >= r.top && y <= r.bottom) {
      return true;
    }
  }
  return false;
}
