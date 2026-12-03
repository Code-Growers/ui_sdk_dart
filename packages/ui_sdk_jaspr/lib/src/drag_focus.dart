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
        now != null && now != doc.body && now != doc.documentElement)
      return;
    final child = index < 0
        ? null
        : node.querySelectorAll(selector).item(index) as web.HTMLElement?;
    (child != null && !child.matches(':disabled') ? child : node).focus(
      web.FocusOptions(preventScroll: true),
    );
  };
}
