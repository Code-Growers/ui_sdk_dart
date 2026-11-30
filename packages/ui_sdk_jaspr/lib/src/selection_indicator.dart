import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Measures a selection relative to its list, including scroll and CSS scale.
class SelectionIndicator extends StatefulComponent {
  const SelectionIndicator({
    required this.id,
    required this.slot,
    required this.prefix,
    required this.item,
    required this.selected,
    required this.vertical,
    required this.followHover,
    this.child,
  });
  final String id, slot, prefix, item, selected;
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
  late final over = ((web.PointerEvent e) {
    if (!component.followHover || e.pointerType == 'touch') return;
    final target = (e.target as web.Element?)?.closest(component.item);
    hover =
        target == null ||
            target.matches('[aria-disabled=true]') ||
            target.querySelector('input:disabled') != null
        ? null
        : target;
    measure();
  }).toJS;
  late final leave = ((web.Event _) {
    hover = null;
    measure();
  }).toJS;
  void measure() {
    final list = root, el = indicator;
    if (!mounted || el == null || list == null) return;
    final active = list.querySelector(component.selected);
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
    el.setAttribute('data-activation-direction', direction);
    final target =
        component.followHover && hover != null && list.contains(hover)
        ? hover
        : active;
    final box = target?.getBoundingClientRect(),
        base = list.getBoundingClientRect();
    final shown = box != null && target!.getClientRects().length != 0;
    el.toggleAttribute('data-visible', shown);
    final sx = list.offsetWidth == 0 || base.width == 0
        ? 1
        : base.width / list.offsetWidth;
    final sy = list.offsetHeight == 0 || base.height == 0
        ? 1
        : base.height / list.offsetHeight;
    final left =
        ((box?.left ?? base.left) - base.left) / sx -
        list.clientLeft +
        list.scrollLeft;
    final top =
        ((box?.top ?? base.top) - base.top) / sy -
        list.clientTop +
        list.scrollTop;
    final width = (box?.width ?? 0) / sx, height = (box?.height ?? 0) / sy;
    for (final entry in {
      'left': left,
      'top': top,
      'width': width,
      'height': height,
      'right': list.clientWidth - left - width,
      'bottom': list.clientHeight - top - height,
    }.entries) {
      final name = '--${component.prefix}-${entry.key}';
      if (shown) {
        el.style.setProperty(name, '${entry.value}px');
      } else {
        el.style.removeProperty(name);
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
      resize?.observe(items.item(i) as web.Element);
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
            attributeFilter: ['data-selected'.toJS, 'data-checked'.toJS].toJS,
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
