import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_tree.dart' show composedClosest, composedParent;
import 'part_styles.dart' show ensureScrollGuardStyle;

// A document has one set of non-passive listeners, including when nested
// modals share a scroll lock. Mark each surface for CSS overscroll containment.
class ModalTouchGuard {
  static final _panels = <web.HTMLElement, ({int count, bool marked})>{};
  static final _listeners = Expando<void Function()>();
  web.HTMLElement? _panel;

  void update(web.HTMLElement? panel) {
    if (_panel == panel) return;
    final oldDoc = _panel?.ownerDocument;
    if (_panel case final old?) {
      final state = _panels[old]!;
      if (state.count == 1) {
        if (state.marked) old.removeAttribute('data-scroll-guard');
        _panels.remove(old);
      } else {
        _panels[old] = (count: state.count - 1, marked: state.marked);
      }
    }
    _panel = panel;
    if (panel != null) {
      final state = _panels[panel];
      final marked = state?.marked ?? !panel.hasAttribute('data-scroll-guard');
      if (state == null) {
        ensureScrollGuardStyle(panel);
        if (marked) panel.setAttribute('data-scroll-guard', '');
      }
      _panels[panel] = (count: (state?.count ?? 0) + 1, marked: marked);
      final doc = panel.ownerDocument!;
      _listeners[doc] ??= _listen(doc);
    }
    if (oldDoc != null &&
        oldDoc != panel?.ownerDocument &&
        !_panels.keys.any((el) => el.ownerDocument == oldDoc)) {
      _listeners[oldDoc]?.call();
      _listeners[oldDoc] = null;
    }
  }

  static bool _canScroll(
    web.Element target,
    web.Document doc,
    web.Window view,
  ) {
    const overflow = {'auto', 'scroll'};
    for (
      web.Element? el = target;
      el != null && el != doc.body && el != doc.documentElement;
      el = composedParent(el)
    ) {
      final css = view.getComputedStyle(el);
      if (el.scrollHeight > el.clientHeight &&
              overflow.contains(css.overflowY) ||
          el.scrollWidth > el.clientWidth && overflow.contains(css.overflowX)) {
        return true;
      }
    }
    return false;
  }

  static void Function() _listen(web.Document doc) {
    final view = doc.defaultView!;
    var block = false, moved = false, tap = true;
    double x = 0, y = 0;
    web.Element? target(web.Event e) {
      final first = e.composedPath().toDart.firstOrNull;
      return first != null && first.isA<web.Element>()
          ? first as web.Element
          : null;
    }

    final start = ((web.TouchEvent e) {
      final touch = e.touches.item(0), el = target(e);
      x = touch?.clientX ?? 0;
      y = touch?.clientY ?? 0;
      moved = false;
      tap = true;
      block =
          e.touches.length == 1 &&
          (view.visualViewport?.scale ?? 1) == 1 &&
          doc.getSelection()?.type != 'Range' &&
          (el == null ||
              composedClosest(el, 'input[type=range]') == null &&
                  !_canScroll(el, doc, view));
    }).toJS;
    final move = ((web.TouchEvent e) {
      final touch = e.touches.item(0);
      if (touch == null) {
        tap = false;
      } else {
        final dx = touch.clientX - x, dy = touch.clientY - y;
        if (dx * dx + dy * dy > 64) tap = false;
      }
      if (block && e.cancelable) {
        e.preventDefault();
        moved = true;
      }
    }).toJS;
    final end = ((web.Event e) {
      if (!moved || !tap || e.defaultPrevented || !e.cancelable) return;
      moved = false;
      final el = target(e);
      if (el == null) return;
      // Safari suppresses the click after a prevented move, even for the small
      // movement of a tap. Restore that activation once.
      e.preventDefault();
      final field = composedClosest(
        el,
        'input,textarea,select,[contenteditable]',
      );
      if (field != null && field.isA<web.HTMLElement>()) {
        (field as web.HTMLElement).focus(web.FocusOptions(preventScroll: true));
      }
      if (el.isA<web.HTMLElement>()) {
        (el as web.HTMLElement).click();
      } else {
        el.dispatchEvent(
          web.MouseEvent(
            'click',
            web.MouseEventInit(bubbles: true, cancelable: true, composed: true),
          ),
        );
      }
    }).toJS;
    doc.addEventListener(
      'touchstart',
      start,
      web.AddEventListenerOptions(capture: true, passive: true),
    );
    final options = web.AddEventListenerOptions(passive: false);
    doc.addEventListener('touchmove', move, options);
    doc.addEventListener('touchend', end, options);
    return () {
      doc.removeEventListener('touchstart', start, true.toJS);
      doc.removeEventListener('touchmove', move);
      doc.removeEventListener('touchend', end);
    };
  }
}
