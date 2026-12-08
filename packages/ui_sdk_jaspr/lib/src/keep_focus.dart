import 'dart:async';

import 'package:universal_web/js_interop.dart';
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

/// Restores focus inside an open popup when its focused descendant is removed
/// or stops taking focus during a render.
class PopupFocusRecovery {
  PopupFocusRecovery(
    this.isOpen,
    this.fallback, {
    this.ariaDisabledLosesFocus = false,
  });

  final bool Function() isOpen;
  final web.HTMLElement? Function(web.HTMLElement panel) fallback;
  final bool ariaDisabledLosesFocus;
  web.HTMLElement? _panel, _last;
  web.MutationObserver? _observer;

  late final _focus = ((web.Event event) {
    final target = event.target;
    if (target != null && target.isA<web.HTMLElement>()) {
      _last = target as web.HTMLElement;
    }
  }).toJS;

  bool _available(web.HTMLElement el) =>
      !el.matches(':disabled') &&
      (!ariaDisabledLosesFocus || el.getAttribute('aria-disabled') != 'true') &&
      el.closest('[inert],[hidden]') == null &&
      el.checkVisibility(web.CheckVisibilityOptions(visibilityProperty: true));

  void update(web.HTMLElement? panel) {
    if (panel == _panel) return;
    _panel?.removeEventListener('focusin', _focus);
    _observer?.disconnect();
    _panel = panel;
    _last = null;
    if (panel == null) return;
    final active = panel.ownerDocument?.activeElement;
    if (active != null &&
        active.isA<web.HTMLElement>() &&
        panel.contains(active)) {
      _last = active as web.HTMLElement;
    }
    panel.addEventListener('focusin', _focus);
    _observer =
        web.MutationObserver(
          ((JSArray<web.MutationRecord> records) {
            final last = _last;
            if (last == null ||
                last == panel ||
                !isOpen() ||
                !panel.isConnected) {
              return;
            }
            final doc = panel.ownerDocument;
            final active = doc?.activeElement;
            if (active != null && active != doc?.body && active != last) return;
            final invalid =
                !panel.contains(last) ||
                records.toDart.any(
                      (record) =>
                          record.type == 'attributes' &&
                          record.target.contains(last),
                    ) &&
                    !_available(last);
            if (!invalid) return;
            final next = fallback(panel);
            (next != null && _available(next) ? next : panel).focus(
              web.FocusOptions(preventScroll: true),
            );
          }).toJS,
        )..observe(
          panel,
          web.MutationObserverInit(
            childList: true,
            subtree: true,
            attributes: true,
          ),
        );
  }
}
