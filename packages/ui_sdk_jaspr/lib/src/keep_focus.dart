import 'dart:async';

import 'package:universal_web/web.dart' as web;

// Chrome moves focus off a disabled or inert element a frame later, and
// Safari gives a clicked button's focus to its nearest focusable ancestor.
bool _lost(web.Element active, web.HTMLElement el) =>
    active == el.ownerDocument?.body ||
    !active.isConnected ||
    active.matches(':disabled') ||
    active.closest('[inert]') != null ||
    active.contains(el);

/// Focuses the element [element] returns if focus fell to the page, or sits
/// where it can't stay or on an ancestor of the element, a microtask and a
/// task from now. A focused element that a render moves, or renders anew in
/// another place, loses focus. Call it after a keyboard move.
void keepFocus(web.HTMLElement? Function() element) {
  void restore() {
    final el = element();
    if (el == null) return;
    final active = el.ownerDocument?.activeElement;
    if (active != el && (active == null || _lost(active, el))) el.focus();
  }

  scheduleMicrotask(restore);
  Timer.run(restore);
}
