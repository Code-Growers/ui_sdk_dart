import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_tree.dart';

const _candidates =
    'a[href],area[href],button,input:not([type=hidden]),select,textarea,'
    'iframe,summary,audio[controls],video[controls],[contenteditable]:not([contenteditable=false]),[tabindex]';

Iterable<web.Element> _children(web.HTMLCollection children) sync* {
  for (var i = 0; i < children.length; i++) {
    yield children.item(i)!;
  }
}

// Positive tabindex is relative to each shadow or slot scope.
List<web.HTMLElement> _ordered(Iterable<web.Element> children) {
  final groups = <({int priority, int order, List<web.HTMLElement> stops})>[];
  void visit(web.Element el) {
    if (el.hasAttribute('inert') || el.hasAttribute('hidden')) return;
    final shadow = el.shadowRoot;
    final node = el.isA<web.HTMLElement>() ? el as web.HTMLElement : null;
    final index = node?.tabIndex ?? -1;
    if (shadow != null && el.hasAttribute('tabindex') && index < 0) return;
    final stops = <web.HTMLElement>[];
    if (node != null &&
        node.matches(_candidates) &&
        index >= 0 &&
        shadow?.delegatesFocus != true &&
        !node.matches(':disabled') &&
        node.getClientRects().length > 0 &&
        web.window.getComputedStyle(node).visibility == 'visible') {
      stops.add(node);
    }
    final slot = el.isA<web.HTMLSlotElement>()
        ? el as web.HTMLSlotElement
        : null;
    if (shadow != null || slot != null) {
      final assigned = slot?.assignedElements().toDart;
      stops.addAll(
        _ordered(
          assigned != null && assigned.isNotEmpty
              ? assigned
              : _children(shadow?.children ?? el.children),
        ),
      );
    }
    if (stops.isNotEmpty) {
      groups.add((
        priority: index > 0 ? index : 0x7fffffff,
        order: groups.length,
        stops: stops,
      ));
    }
    if (shadow == null && slot == null) {
      _children(el.children).forEach(visit);
    }
  }

  children.forEach(visit);
  groups.sort(
    (a, b) => a.priority == b.priority
        ? a.order.compareTo(b.order)
        : a.priority.compareTo(b.priority),
  );
  return [for (final group in groups) ...group.stops];
}

typedef _RadioGroup = (web.Node, web.HTMLFormElement?, String);

_RadioGroup? _radioGroup(web.HTMLElement node) {
  if (!node.isA<web.HTMLInputElement>()) return null;
  final input = node as web.HTMLInputElement;
  return input.type == 'radio' && input.name.isNotEmpty
      ? (node.getRootNode(), input.form, input.name)
      : null;
}

List<web.HTMLElement> popupTabStops(
  web.HTMLElement panel, {
  web.Element? active,
}) {
  final candidates = _ordered(_children(panel.children));
  // A named radio group contributes one stop in each form and tree.
  final radios = <_RadioGroup, web.HTMLElement>{};
  for (final node in candidates) {
    final group = _radioGroup(node);
    if (group != null &&
        (!radios.containsKey(group) ||
            node == active ||
            (node as web.HTMLInputElement).checked))
      radios[group] = node;
  }
  return [
    for (final node in candidates)
      if ((radios[_radioGroup(node)] ?? node) == node) node,
  ];
}

web.Element? focusedPopupElement(web.Document doc) {
  var active = doc.activeElement;
  while (active?.shadowRoot?.activeElement != null) {
    active = active!.shadowRoot!.activeElement;
  }
  return active;
}

void trapPopupTab(web.KeyboardEvent event, web.HTMLElement panel) {
  if (event.key != 'Tab' ||
      event.defaultPrevented ||
      event.isComposing ||
      event.ctrlKey ||
      event.altKey ||
      event.metaKey)
    return;
  final active = focusedPopupElement(panel.ownerDocument!);
  if (active == null ||
      composedClosest(active, 'dialog,[popover],[data-slot=menu-content]') !=
          panel)
    return;
  final stops = popupTabStops(panel, active: active);
  final index = stops.indexWhere((node) => node == active);
  final backwards = event.shiftKey;
  final next = stops.isEmpty
      ? panel
      : index < 0
      ? (backwards ? stops.last : stops.first)
      : stops[(index + (backwards ? -1 : 1)) % stops.length];
  // Leave native traversal between ordinary stops, including embedded frames.
  final edge = backwards ? index <= 0 : index == stops.length - 1;
  if (!edge &&
      active != panel &&
      (active as web.HTMLElement).tabIndex <= 0 &&
      next.tabIndex <= 0 &&
      !next.matches('input[type=radio]'))
    return;
  event.preventDefault();
  next.focus(web.FocusOptions(preventScroll: true));
}
