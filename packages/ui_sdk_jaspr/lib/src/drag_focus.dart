import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'focusable_descendants.dart';

/// Remembers the control inside a sortable item before a render moves it.
void Function()? keepDragFocus(
  web.HTMLElement? item,
  web.HTMLElement? Function() findItem,
) {
  final active = item?.ownerDocument?.activeElement;
  if (active == null || item == null || !item.contains(active)) return null;
  const selector = FocusableDescendants.focusables;
  final children = item.querySelectorAll(selector);
  var index = -1;
  for (var i = 0; i < children.length; i++) {
    if (children.item(i) == active) {
      index = i;
      break;
    }
  }
  return () {
    final node = findItem();
    if (node == null) return;
    final doc = node.ownerDocument!, now = doc.activeElement;
    if (now == active ||
        now != null && now != doc.body && now != doc.documentElement) {
      return;
    }
    final child = index < 0
        ? null
        : node.querySelectorAll(selector).item(index) as web.HTMLElement?;
    (child != null && !child.matches(':disabled') ? child : node).focus(
      web.FocusOptions(preventScroll: true),
    );
  };
}

/// Watches focus while the keyboard holds a sortable item. Focus landing
/// outside the item calls [leave] once, as Tab does. Returns the cleanup.
void Function() watchDragFocus(
  web.HTMLElement item,
  web.HTMLElement? Function() findItem,
  void Function() leave,
) {
  final doc = item.ownerDocument;
  if (doc == null) return () {};
  late final web.EventListener listener;
  var active = true;
  void stop() {
    if (!active) return;
    active = false;
    doc.removeEventListener('focusin', listener, true.toJS);
  }

  listener = ((web.Event event) {
    final node = findItem();
    if (node != null && event.composedPath().toDart.contains(node)) return;
    stop();
    leave();
  }).toJS;
  doc.addEventListener('focusin', listener, true.toJS);
  return stop;
}

/// Whether a key a held sortable item swallows keeps its browser default.
/// A modified key that only the page's shortcuts would hear, like an undo,
/// stops propagating but still reaches the browser.
bool keepsBrowserDefault(web.KeyboardEvent event, {required bool held}) =>
    held &&
    (event.altKey || event.ctrlKey || event.metaKey) &&
    !const {' ', 'Enter', 'Escape', 'Tab'}.contains(event.key);
