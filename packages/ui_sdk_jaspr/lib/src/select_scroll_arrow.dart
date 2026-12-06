import 'dom_tree.dart' show elementInTree;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// A non-focusable hover target at the edge of a Select popup.
class SelectScrollArrow extends StatefulComponent {
  const SelectScrollArrow(this.direction, this.child, {required this.listId});
  final int direction;
  final Component child;
  final String listId;

  @override
  State<SelectScrollArrow> createState() => _SelectScrollArrowState();
}

class _SelectScrollArrowState extends State<SelectScrollArrow> {
  final key = GlobalNodeKey<web.HTMLElement>();
  web.HTMLElement? panel, list, scroller;
  web.ResizeObserver? resize;
  web.MutationObserver? mutations;
  int? frame;
  num? last;
  late final scroll = ((web.Event _) => update()).toJS;

  void stop() {
    if (frame case final id?) web.window.cancelAnimationFrame(id);
    frame = null;
    last = null;
  }

  void update() {
    final arrow = key.currentNode, popup = panel, items = list;
    if (arrow == null || popup == null) return;
    scroller =
        items != null &&
            items.scrollHeight > items.clientHeight &&
            const {
              'auto',
              'scroll',
              'overlay',
            }.contains(web.window.getComputedStyle(items).overflowY)
        ? items
        : popup;
    final el = scroller!;
    final room = component.direction < 0
        ? el.scrollTop
        : el.scrollHeight - el.clientHeight - el.scrollTop;
    final hidden = !popup.hasAttribute('data-open') || room < 1;
    if (arrow.hasAttribute('hidden') != hidden) {
      arrow.toggleAttribute('hidden', hidden);
    }
    if (hidden) stop();
  }

  late final JSFunction step = ((num time) {
    final el = scroller;
    frame = null;
    if (el == null ||
        !mounted ||
        key.currentNode?.hasAttribute('hidden') != false) {
      return;
    }
    final elapsed = last == null ? 16 : time - last!;
    el.scrollTop += component.direction * 0.5 * elapsed;
    last = time;
    update();
    if (last != null) frame = web.window.requestAnimationFrame(step);
  }).toJS;

  void bind() {
    if (!mounted) return;
    final popup = key.currentNode?.closest(
      '[data-slot=choice-popup]',
    ) as web.HTMLElement?;
    final items = popup == null
        ? null
        : elementInTree(popup, component.listId) as web.HTMLElement?;
    if (panel != popup || list != items) {
      detach();
      panel = popup;
      list = items;
      if (popup == null) return;
      resize = web.ResizeObserver((() => update()).toJS)..observe(popup);
      if (items != null) resize!.observe(items);
      mutations = web.MutationObserver((() => update()).toJS)
        ..observe(
          popup,
          web.MutationObserverInit(
            subtree: true,
            childList: true,
            characterData: true,
            attributes: true,
            attributeFilter: ['hidden'.toJS, 'data-open'.toJS].toJS,
          ),
        );
      popup.addEventListener('scroll', scroll, true.toJS);
    }
    update();
  }

  void detach() {
    stop();
    panel?.removeEventListener('scroll', scroll, true.toJS);
    resize?.disconnect();
    mutations?.disconnect();
    scroller = null;
  }

  @override
  void dispose() {
    if (kIsWeb) detach();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    if (kIsWeb) context.binding.addPostFrameCallback(bind);
    final up = component.direction < 0;
    final edge = up ? 'top' : 'bottom';
    return div(
      attributes: {
        'aria-hidden': 'true',
        'style': 'position:sticky;$edge:0;height:0;z-index:1',
      },
      [
        div(
          key: key,
          attributes: {
            'aria-hidden': 'true',
            'data-slot': up ? 'scroll-up-arrow' : 'scroll-down-arrow',
            'hidden': '',
            'style': 'position:absolute;$edge:0;inset-inline:0',
          },
          events: {
            'pointerenter': (event) {
              if ((event as web.PointerEvent).pointerType != 'touch' &&
                  key.currentNode?.hasAttribute('hidden') == false) {
                frame ??= web.window.requestAnimationFrame(step);
              }
            },
            'pointerleave': (_) => stop(),
            'pointerdown': (event) => event.preventDefault(),
          },
          [component.child],
        ),
      ],
    );
  }
}
