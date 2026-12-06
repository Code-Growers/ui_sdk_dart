import 'dart:async' show Timer;

import 'package:universal_web/web.dart' as web;

import 'modal_touch_guard.dart';
import 'viewport.dart' show isIOS;

typedef _ScrollMetrics = ({
  web.HTMLElement scroller,
  double gutter,
  double padding,
});

/// Holds the document scroll position while a modal is presented. Nested
/// layers share the first holder's measurement and the last holder restores it.
class DocumentScrollLock {
  final _guard = ModalTouchGuard();
  static final _holders = <DocumentScrollLock>{};
  static final _restore = <void Function()>[];

  static _ScrollMetrics? _early;

  // Share the pre-render measurement between dialogs opening in this task.
  static void measureBeforeOpen() {
    if (_holders.isNotEmpty || _early != null) return;
    _early = _measure();
    Timer.run(() => _early = null);
  }

  static _ScrollMetrics _measure() {
    final root = web.document.documentElement! as web.HTMLElement;
    final body = web.document.body;
    final view = web.window;
    final scroller =
        body != null &&
            view.getComputedStyle(root).overflowY != 'visible' &&
            const {
              'auto',
              'scroll',
            }.contains(view.getComputedStyle(body).overflowY)
        ? body
        : root;
    final style = view.getComputedStyle(scroller);
    double pixels(String value) =>
        double.tryParse(value.replaceFirst('px', '')) ?? 0;
    final gutter = scroller == root
        ? (view.innerWidth - root.clientWidth).toDouble()
        : scroller.offsetWidth -
              scroller.clientWidth -
              pixels(style.borderLeftWidth) -
              pixels(style.borderRightWidth);
    return (
      scroller: scroller,
      gutter: gutter,
      padding: pixels(style.paddingRight),
    );
  }

  void update(bool active, {web.HTMLElement? modal}) {
    if (!active) {
      release();
      return;
    }
    _guard.update(modal != null && isIOS ? modal : null);
    if (!_holders.add(this) || _holders.length != 1) return;
    final (scroller: scroller, gutter: gutter, padding: pad) =
        _early ?? _measure();
    final root = web.document.documentElement! as web.HTMLElement;
    void set(web.HTMLElement target, String property, String value) {
      final css = target.style;
      final previous = css.getPropertyValue(property),
          priority = css.getPropertyPriority(property);
      css.setProperty(property, value);
      _restore.add(() {
        if (css.getPropertyValue(property) != value ||
            css.getPropertyPriority(property).isNotEmpty) {
          return;
        }
        if (previous.isEmpty) {
          css.removeProperty(property);
        } else {
          css.setProperty(property, previous, priority);
        }
      });
    }

    set(scroller, 'overflow-x', 'hidden');
    set(scroller, 'overflow-y', 'hidden');
    set(scroller, 'scroll-behavior', 'auto');
    if (gutter > 0) {
      if (web.CSS.supports('scrollbar-gutter', 'stable')) {
        set(scroller, 'scrollbar-gutter', 'stable');
      } else {
        set(scroller, 'padding-right', '${gutter + pad}px');
      }
      set(root, '--scrollbar-width', '${gutter}px');
    }
  }

  void release() {
    _guard.update(null);
    if (!_holders.remove(this) || _holders.isNotEmpty) return;
    for (final restore in _restore.reversed) {
      restore();
    }
    _restore.clear();
  }
}
