import 'input_event.dart' show isKeyEvent;

import 'package:ui_sdk_core/ui_sdk_core.dart'
    show StickToBottom, StickToBottomScroller;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Rows can sit in a wrapper of their own, like Scroll Area's content: one
// child with children of its own is a wrapper, all the way down.
web.Element _rowsOf(web.Element el) {
  var parent = el;
  while (parent.children.length == 1 &&
      parent.children.item(0)!.children.length > 0) {
    parent = parent.children.item(0)!;
  }
  return parent;
}

/// A scrolling element as a [StickToBottom] reads it.
class _DomScroller implements StickToBottomScroller<web.Element> {
  _DomScroller(this.el);
  final web.HTMLElement el;

  @override
  double get scrollTop => el.scrollTop.toDouble();
  @override
  set scrollTop(double value) => el.scrollTop = value;
  @override
  double get scrollHeight => el.scrollHeight.toDouble();
  @override
  double get clientHeight => el.clientHeight.toDouble();

  @override
  void smoothScrollTo(double top) =>
      el.scrollTo(web.ScrollToOptions(top: top, behavior: 'smooth'));

  @override
  List<web.Element> get rows {
    final children = _rowsOf(el).children;
    return [for (var i = 0; i < children.length; i++) children.item(i)!];
  }

  @override
  ({double top, double bottom})? rowBox(web.Element row) {
    // A row that draws no box, like a hidden one, can't say where it is.
    if (row.getClientRects().length == 0) return null;
    final rect = row.getBoundingClientRect(),
        top = el.getBoundingClientRect().top;
    return (top: rect.top - top, bottom: rect.bottom - top);
  }

  @override
  bool contains(web.Element row) => el.contains(row);
}

bool _editing(web.EventTarget? target) {
  if (target == null || !target.isA<web.Element>()) return false;
  final el = target as web.Element;
  return el.matches('input,textarea,select') ||
      el.isA<web.HTMLElement>() && (el as web.HTMLElement).isContentEditable;
}

/// Has [log] follow [el]'s end until the returned cleanup runs, the way a
/// chat or a build log keeps its newest line in view. It watches the rows,
/// inside any single wrapper of their own like a scroll area's content, as
/// they come, go and change size, hears the reader's wheel, touch and keys,
/// and turns the browser's own scroll anchoring off on [el], which would
/// fight the following.
void Function() connectStickToBottom(
  StickToBottom<web.Element> log,
  web.HTMLElement el,
) {
  el.style.setProperty('overflow-anchor', 'none');
  final sizes = web.ResizeObserver(((JSAny _, JSAny _) => log.resized()).toJS);
  void watch() {
    sizes.disconnect();
    sizes.observe(el);
    for (var i = 0; i < el.children.length; i++) {
      sizes.observe(el.children.item(i)!);
    }
  }

  late final web.MutationObserver children;
  void observeRows() {
    children.disconnect();
    for (web.Element parent = el; ; parent = parent.children.item(0)!) {
      children.observe(parent, web.MutationObserverInit(childList: true));
      if (parent.children.length != 1) break;
    }
  }

  children = web.MutationObserver(
    ((JSAny _, JSAny _) {
      watch();
      observeRows();
      log.resized();
    }).toJS,
  );
  watch();
  observeRows();
  final scroll = ((web.Event _) => log.scrolled()).toJS;
  final wheel = ((web.WheelEvent e) => log.wheel(e.deltaY.toDouble())).toJS;
  final touch = ((web.Event _) => log.touchMove()).toJS;
  final key = ((web.KeyboardEvent e) {
    if (!isKeyEvent(e)) return;
    log.keydown(
      e.key,
      defaultPrevented: e.defaultPrevented,
      editing: _editing(e.target),
    );
  }).toJS;
  final passive = web.AddEventListenerOptions(passive: true);
  el.addEventListener('scroll', scroll, passive);
  el.addEventListener('wheel', wheel, passive);
  el.addEventListener('touchmove', touch, passive);
  el.addEventListener('keydown', key);
  final disconnect = log.connect(_DomScroller(el));
  return () {
    sizes.disconnect();
    children.disconnect();
    el.removeEventListener('scroll', scroll, passive);
    el.removeEventListener('wheel', wheel, passive);
    el.removeEventListener('touchmove', touch, passive);
    el.removeEventListener('keydown', key);
    disconnect();
  };
}
