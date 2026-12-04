import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Lets a native bottom sheet take the vertical scroll until its largest snap.
class SheetScrollAreas {
  web.HTMLElement? _surface;
  bool _expanded = false;
  web.MutationObserver? _observer;
  final _areas = <web.HTMLElement, _AreaStyles>{};

  void bind(web.HTMLElement? surface, {required bool expanded}) {
    if (_surface == surface && _expanded == expanded) return;
    if (_surface != surface) dispose();
    _surface = surface;
    _expanded = expanded;
    if (surface != null) _sync();
  }

  void _sync() {
    final surface = _surface;
    if (surface == null) return;
    final observer = _observer ??= web.MutationObserver((() => _sync()).toJS);
    observer.disconnect();
    final live = <web.HTMLElement>{};
    final nodes = surface.querySelectorAll('*');
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes.item(i)!;
      if (!node.isA<web.HTMLElement>()) continue;
      final el = node as web.HTMLElement;
      if (el.closest('[data-slot=drawer-surface]') != surface) continue;
      final existing = _areas[el];
      if (_expanded) existing?.overflow.set(false);
      if (existing?.overflow.applied != true) {
        final overflow = web.window.getComputedStyle(el).overflowY;
        if (overflow != 'auto' && overflow != 'scroll') continue;
      }
      live.add(el);
      final styles = existing ?? (_areas[el] = _AreaStyles(el.style));
      styles.overflow.set(!_expanded);
      final popup = el.closest('[popover], dialog');
      final chain = popup == null || !surface.contains(popup);
      styles.chainX.set(chain);
      styles.chainY.set(chain);
    }
    _areas.removeWhere((el, styles) {
      if (live.contains(el)) return false;
      styles.restore();
      return true;
    });
    observer.observe(
      surface,
      web.MutationObserverInit(
        childList: true,
        subtree: true,
        attributes: true,
        attributeFilter: ['class'.toJS, 'style'.toJS, 'popover'.toJS].toJS,
      ),
    );
  }

  void dispose() {
    _observer?.disconnect();
    for (final styles in _areas.values) {
      styles.restore();
    }
    _areas.clear();
    _surface = null;
  }
}

class _AreaStyles {
  _AreaStyles(web.CSSStyleDeclaration style)
    : overflow = _StyleOverride(style, 'overflow-y', 'hidden'),
      chainX = _StyleOverride(style, 'overscroll-behavior-x', 'auto'),
      chainY = _StyleOverride(style, 'overscroll-behavior-y', 'auto');
  final _StyleOverride overflow, chainX, chainY;
  void restore() {
    overflow.set(false);
    chainX.set(false);
    chainY.set(false);
  }
}

class _StyleOverride {
  _StyleOverride(this.style, this.name, this.replacement);
  final web.CSSStyleDeclaration style;
  final String name, replacement;
  (String, String)? saved;
  bool get applied =>
      saved != null &&
      style.getPropertyValue(name) == replacement &&
      style.getPropertyPriority(name) == 'important';

  void set(bool enabled) {
    if (!applied) saved = null;
    if (enabled && saved == null) {
      saved = (style.getPropertyValue(name), style.getPropertyPriority(name));
      style.setProperty(name, replacement, 'important');
    } else if (!enabled && saved != null) {
      style.setProperty(name, saved!.$1, saved!.$2);
      saved = null;
    }
  }
}
