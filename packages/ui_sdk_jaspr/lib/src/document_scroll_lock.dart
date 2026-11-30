import 'package:universal_web/web.dart' as web;

/// Holds the document scroll position while a modal is presented. Nested
/// layers share the first holder's measurement and the last holder restores it.
class DocumentScrollLock {
  static final _holders = <DocumentScrollLock>{};
  static final _restore = <void Function()>[];

  void update(bool active) {
    if (!active) {
      release();
      return;
    }
    if (!_holders.add(this) || _holders.length != 1) return;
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
    final pad = pixels(style.paddingRight);
    void set(web.HTMLElement target, String property, String value) {
      final css = target.style;
      final previous = css.getPropertyValue(property),
          priority = css.getPropertyPriority(property);
      css.setProperty(property, value);
      _restore.add(() {
        if (css.getPropertyValue(property) != value ||
            css.getPropertyPriority(property).isNotEmpty)
          return;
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
    if (!_holders.remove(this) || _holders.isNotEmpty) return;
    for (final restore in _restore.reversed) {
      restore();
    }
    _restore.clear();
  }
}
