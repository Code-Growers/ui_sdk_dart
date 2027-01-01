import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'layout_box.dart';

/// Measures a selection relative to its list in local layout coordinates.
class SelectionIndicator extends StatefulComponent {
  const SelectionIndicator({
    required this.id,
    required this.slot,
    required this.prefix,
    required this.item,
    required this.selected,
    required this.vertical,
    required this.followHover,
    this.fallback,
    this.child,
  });
  final String id, slot, prefix, item, selected;

  /// What the indicator marks when nothing matches [selected], like the link
  /// to the current page.
  final String? fallback;
  final bool vertical, followHover;
  final Component? child;
  @override
  State<SelectionIndicator> createState() => _IndicatorState();
}

class _IndicatorState extends State<SelectionIndicator> {
  web.HTMLElement? root, indicator;
  web.Element? previous, hover;
  web.ResizeObserver? resize;
  web.MutationObserver? changes, directionChanges;
  String direction = 'none';
  Map<String, num>? lastBox;
  late final over = ((web.PointerEvent e) {
    if (!component.followHover || e.pointerType == 'touch') return;
    final target = (e.target as web.Element?)?.closest(component.item);
    if (target == null ||
        root?.contains(target) != true ||
        target.matches(':disabled, [aria-disabled=true]') ||
        target.querySelector('input:disabled') != null) {
      return;
    }
    hover = target;
    measure();
  }).toJS;
  late final leave = ((web.Event _) {
    hover = null;
    measure();
  }).toJS;
  void measure() {
    final list = root, el = indicator;
    if (!mounted || el == null || list == null) return;
    if (list.getClientRects().length == 0) {
      // Jaspr may patch away the measured attributes during a hidden rebuild.
      if (lastBox != null) write(el, lastBox);
      return;
    }
    final active =
        list.querySelector(component.selected) ??
        switch (component.fallback) {
          final fallback? => list.querySelector(fallback),
          null => null,
        };
    if (active != previous) {
      final old = previous?.getBoundingClientRect(),
          next = active?.getBoundingClientRect();
      final delta = old == null || next == null
          ? 0
          : component.vertical
          ? next.top - old.top
          : next.left - old.left;
      direction = delta == 0
          ? 'none'
          : component.vertical
          ? (delta > 0 ? 'down' : 'up')
          : (delta > 0 ? 'right' : 'left');
      previous = active;
    }
    final target =
        component.followHover && hover != null && list.contains(hover)
        ? hover
        : active;
    lastBox =
        target != null &&
            target.isA<web.HTMLElement>() &&
            target.getClientRects().length != 0
        ? layoutBox(target as web.HTMLElement, list)
        : null;
    write(el, lastBox);
  }

  void write(web.HTMLElement el, Map<String, num>? box) {
    el.setAttribute('data-activation-direction', direction);
    el.toggleAttribute('data-visible', box != null);
    for (final side in const [
      'left',
      'top',
      'width',
      'height',
      'right',
      'bottom',
    ]) {
      final name = '--${component.prefix}-$side';
      if (box == null) {
        el.style.removeProperty(name);
      } else {
        el.style.setProperty(name, '${box[side]}px');
      }
    }
  }

  void observeItems() {
    final list = root;
    if (list == null) return;
    resize?.disconnect();
    resize?.observe(list);
    final items = list.querySelectorAll(component.item);
    for (var i = 0; i < items.length; i++) {
      // An item's padding moves the items after it and changes only its
      // border box. The list's padding may change only its content box.
      resize?.observe(
        items.item(i) as web.Element,
        web.ResizeObserverOptions(box: 'border-box'),
      );
    }
    measure();
  }

  void bind() {
    if (!mounted) return;
    final el = web.document.getElementById(component.id) as web.HTMLElement?;
    final list = el?.parentElement as web.HTMLElement?;
    if (list == null) return;
    if (list != root || el != indicator) {
      detach();
      root = list;
      indicator = el;
      list.addEventListener('pointerover', over);
      list.addEventListener('pointerleave', leave);
      resize = web.ResizeObserver((() => measure()).toJS);
      changes = web.MutationObserver((() => observeItems()).toJS)
        ..observe(
          list,
          web.MutationObserverInit(
            childList: true,
            attributes: true,
            subtree: true,
            attributeFilter: [
              'data-selected'.toJS,
              'data-checked'.toJS,
              'aria-current'.toJS,
            ].toJS,
          ),
        );
      directionChanges = web.MutationObserver((() => measure()).toJS)
        ..observe(
          web.document.documentElement!,
          web.MutationObserverInit(
            attributes: true,
            subtree: true,
            attributeFilter: ['dir'.toJS].toJS,
          ),
        );
    }
    observeItems();
  }

  void detach() {
    root?.removeEventListener('pointerover', over);
    root?.removeEventListener('pointerleave', leave);
    resize?.disconnect();
    changes?.disconnect();
    directionChanges?.disconnect();
    root = indicator = null;
    previous = hover = null;
    lastBox = null;
    direction = 'none';
  }

  @override
  void dispose() {
    if (kIsWeb) detach();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    if (kIsWeb) context.binding.addPostFrameCallback(bind);
    return span(
      id: component.id,
      attributes: {
        'role': 'presentation',
        'aria-hidden': 'true',
        'data-slot': component.slot,
        'data-orientation': component.vertical ? 'vertical' : 'horizontal',
      },
      [if (component.child case final child?) child],
    );
  }
}
