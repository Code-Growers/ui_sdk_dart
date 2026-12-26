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

// A custom scrollbar beside [el], like a scroll area's, as [target].
bool _scrollbarBeside(web.Element el, web.EventTarget? target) {
  if (target == null || !target.isA<web.Element>()) return false;
  final bar = (target as web.Element).closest(
    '[role="scrollbar"],[aria-hidden="true"]',
  );
  return bar != null &&
      !bar.contains(el) &&
      el.parentElement?.contains(bar) == true;
}

/// Has [log] follow [el]'s end until the returned cleanup runs, the way a
/// chat or a build log keeps its newest line in view. It watches the rows,
/// inside any single wrapper of their own like a scroll area's content, as
/// they come, go and change size, hears the reader's wheel, touch, keys and
/// presses, also on a scrollbar beside [el], and turns the browser's own scroll anchoring off on [el], which would
/// fight the following. A scroll up without any such input goes back to the
/// end, so call [StickToBottom.release] before scrolling up from code.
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
  // Only the reader lets go: a scroll up with no input near it is none of
  // theirs, like the position the browser cuts short when content shrinks and
  // grows back within one frame.
  Duration? inputAt;
  final clock = Stopwatch()..start();
  var pressed = false;
  void input() => inputAt = clock.elapsed;
  bool reading() {
    final at = inputAt;
    return pressed ||
        at != null && clock.elapsed - at < const Duration(seconds: 1);
  }

  final scroll = ((web.Event _) => log.scrolled(fromReader: reading())).toJS;
  final wheel = ((web.WheelEvent e) {
    input();
    log.wheel(e.deltaY.toDouble());
  }).toJS;
  final touch = ((web.Event _) {
    input();
    log.touchMove();
  }).toJS;
  final press = ((web.Event e) {
    final target = e.target;
    if (target != null &&
            target.isA<web.Node>() &&
            el.contains(target as web.Node) ||
        _scrollbarBeside(el, target)) {
      pressed = true;
      input();
    }
  }).toJS;
  final lift = ((web.Event _) {
    if (!pressed) return;
    pressed = false;
    input();
  }).toJS;
  final wheelBeside = ((web.Event e) {
    if (_scrollbarBeside(el, e.target)) input();
  }).toJS;
  // Focus moving to a row scrolls too.
  final focus = ((web.Event _) => input()).toJS;
  final key = ((web.KeyboardEvent e) {
    input();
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
  el.addEventListener('focusin', focus);
  final doc = el.ownerDocument!;
  final capture = web.AddEventListenerOptions(capture: true, passive: true);
  doc.addEventListener('pointerdown', press, capture);
  doc.addEventListener('pointerup', lift, capture);
  doc.addEventListener('pointercancel', lift, capture);
  doc.addEventListener('wheel', wheelBeside, capture);
  final disconnect = log.connect(_DomScroller(el));
  return () {
    sizes.disconnect();
    children.disconnect();
    el.removeEventListener('scroll', scroll, passive);
    el.removeEventListener('wheel', wheel, passive);
    el.removeEventListener('touchmove', touch, passive);
    el.removeEventListener('keydown', key);
    el.removeEventListener('focusin', focus);
    doc.removeEventListener('pointerdown', press, capture);
    doc.removeEventListener('pointerup', lift, capture);
    doc.removeEventListener('pointercancel', lift, capture);
    doc.removeEventListener('wheel', wheelBeside, capture);
    disconnect();
  };
}
