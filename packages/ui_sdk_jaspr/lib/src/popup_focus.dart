import 'input_event.dart' show isKeyEvent;

import 'dart:async';

import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_tree.dart';
import 'dialog_layer.dart' show DialogLayer, PopupFocusOrder;

const _candidates =
    'a[href],area[href],button,input:not([type=hidden]),select,textarea,'
    'iframe,summary,audio[controls],video[controls],[contenteditable]:not([contenteditable=false]),[tabindex]';

Iterable<web.Element> _children(web.HTMLCollection children) sync* {
  for (var i = 0; i < children.length; i++) {
    yield children.item(i)!;
  }
}

// Positive tabindex is relative to each shadow or slot scope.
List<web.HTMLElement> _ordered(
  Iterable<web.Element> children,
  web.Element? skip,
) {
  final groups = <({int priority, int order, List<web.HTMLElement> stops})>[];
  void visit(web.Element el) {
    if (el == skip || el.hasAttribute('inert') || el.hasAttribute('hidden')) {
      return;
    }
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
          skip,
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
  web.Element? skip,
}) {
  final candidates = _ordered(_children(panel.children), skip);
  // A named radio group contributes one stop in each form and tree.
  final radios = <_RadioGroup, web.HTMLElement>{};
  for (final node in candidates) {
    final group = _radioGroup(node);
    if (group != null &&
        (!radios.containsKey(group) ||
            node == active ||
            (node as web.HTMLInputElement).checked)) {
      radios[group] = node;
    }
  }
  return [
    for (final node in candidates)
      if ((radios[_radioGroup(node)] ?? node) == node) node,
  ];
}

/// Keeps keyboard traversal inside the current popup, including embedded frames.
class PopupFocusTrap {
  web.HTMLElement? _panel;
  web.HTMLElement? _frame, _before, _after;
  Timer? _pending, _afterTab;

  void update(web.HTMLElement? panel) {
    final old = _panel;
    if (panel == old) return;
    if (old != null) {
      final doc = old.ownerDocument!;
      doc.defaultView?.removeEventListener('blur', _focusLeft);
      doc.removeEventListener('focusout', _focusLeft);
      doc.removeEventListener('focusin', _focusEntered);
      _pending?.cancel();
      _afterTab?.cancel();
      _clear();
    }
    _panel = panel;
    if (panel != null) {
      final doc = panel.ownerDocument!;
      doc.defaultView?.addEventListener('blur', _focusLeft);
      doc.addEventListener('focusout', _focusLeft);
      doc.addEventListener('focusin', _focusEntered);
      _watch();
    }
  }

  void _clear() {
    _before?.remove();
    _after?.remove();
    _before = _after = _frame = null;
  }

  void _watch() {
    final panel = _panel;
    if (panel == null) return;
    final doc = panel.ownerDocument!;
    final active = deepFocusedElement(doc.activeElement);
    if (active == null ||
        !active.isA<web.HTMLIFrameElement>() ||
        active == _frame ||
        composedClosest(active, 'dialog,[popover],[data-slot=menu-content]') !=
            panel) {
      return;
    }
    _clear();
    final frame = _frame = active as web.HTMLElement;
    web.HTMLElement guard() {
      final el = doc.createElement('span') as web.HTMLElement;
      el.tabIndex = frame.tabIndex > 0 ? frame.tabIndex : 0;
      if (frame.hasAttribute('slot')) el.slot = frame.slot;
      el.setAttribute('aria-hidden', 'true');
      el.style.cssText = 'position:fixed;width:1px;height:1px;opacity:0;pointer-events:none;outline:none';
      return el;
    }

    final parent = frame.parentNode!;
    parent.insertBefore(_before = guard(), frame);
    parent.insertBefore(_after = guard(), frame.nextSibling);
  }

  late final _focusLeft = ((web.Event _) {
    _watch();
    // Some browsers update the parent document's activeElement after blur.
    _pending?.cancel();
    _pending = Timer(Duration.zero, _watch);
  }).toJS;

  late final _focusEntered = ((web.Event event) {
    final target = event.composedPath().toDart.firstOrNull;
    final from = _frame;
    final step = target == _before
        ? -1
        : target == _after
        ? 1
        : 0;
    _clear();
    if (step == 0 || from == null) {
      _watch();
      return;
    }
    final panel = _panel!;
    final stops = popupTabStops(panel);
    final index = stops.indexOf(from);
    final next = index < 0 ? panel : stops[(index + step) % stops.length];
    next.focus(web.FocusOptions(preventScroll: true));
  }).toJS;

  void tab(web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    final panel = _panel;
    if (panel == null || !_isTab(event)) return;
    _afterTab?.cancel();
    final active = deepFocusedElement(panel.ownerDocument!.activeElement);
    if (active == null ||
        composedClosest(active, 'dialog,[popover],[data-slot=menu-content]') !=
            panel) {
      return;
    }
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
        !_entersGroupCheckedElsewhere(active, next)) {
      // With limited keyboard navigation, WebKit can skip every remaining
      // button and move to the page body or an outside text field.
      final order = PopupFocusOrder.current;
      _afterTab = Timer(Duration.zero, () {
        if (event.defaultPrevented ||
            order != PopupFocusOrder.current ||
            !panel.isConnected) {
          return;
        }
        final focused = panel.ownerDocument!.activeElement;
        if (panel.contains(focused) || DialogLayer.isPersistent(focused)) {
          return;
        }
        final current = popupTabStops(panel);
        final destination = backwards
            ? current.lastOrNull
            : current.firstOrNull;
        (destination ?? panel).focus(web.FocusOptions(preventScroll: true));
      });
      return;
    }
    event.preventDefault();
    next.focus(web.FocusOptions(preventScroll: true));
  }
}

/// WebKit and Firefox skip a radio group whose checked radio is behind the
/// popup, so the trap steps into such a group itself.
bool _entersGroupCheckedElsewhere(web.Element active, web.HTMLElement next) {
  if (!next.isA<web.HTMLInputElement>()) return false;
  final radio = next as web.HTMLInputElement;
  if (radio.type != 'radio' || radio.name.isEmpty || radio.checked) {
    return false;
  }
  final form = radio.form;
  const selector = 'input[type=radio]';
  final scope = form != null
      ? form.querySelectorAll(selector)
      : (radio.getRootNode() as web.Document).querySelectorAll(selector);
  var checked = false;
  for (var i = 0; i < scope.length; i++) {
    final other = scope.item(i)! as web.HTMLInputElement;
    if (other.type != 'radio' ||
        other.name != radio.name ||
        other.form != form) {
      continue;
    }
    if (other == active) return false;
    if (other.checked) checked = true;
  }
  return checked;
}

bool _isTab(web.KeyboardEvent event) =>
    event.key == 'Tab' &&
    !event.defaultPrevented &&
    !event.isComposing &&
    !event.ctrlKey &&
    !event.altKey &&
    !event.metaKey;

/// A flowing popup occupies the position just after its trigger in tab order,
/// even when a portal puts its DOM elsewhere in the page.
/// Returns true when the browser will move focus from within the popup.
bool flowPopupTab(
  web.KeyboardEvent event,
  web.HTMLElement panel,
  web.HTMLElement? trigger,
) {
  if (!_isTab(event) || trigger == null || !trigger.isConnected) return false;
  final doc = panel.ownerDocument!;
  final active = deepFocusedElement(doc.activeElement);
  if (active == null) return false;
  if (active == trigger) {
    if (event.shiftKey) return false;
    event.preventDefault();
    (popupTabStops(panel).firstOrNull ?? panel).focus(
      web.FocusOptions(preventScroll: true),
    );
    return false;
  }
  if (composedClosest(active, 'dialog,[popover],[data-slot=menu-content]') !=
      panel) {
    return false;
  }
  final stops = popupTabStops(panel, active: active);
  if (event.shiftKey) {
    if (active != panel && active != stops.firstOrNull) return true;
    event.preventDefault();
    trigger.focus(web.FocusOptions(preventScroll: true));
  } else if (stops.isEmpty || active == stops.last) {
    final scope =
        composedClosest(trigger, ':modal') as web.HTMLElement? ?? doc.body!;
    final outside = popupTabStops(scope, active: trigger, skip: panel);
    final index = outside.indexOf(trigger);
    if (index < 0 || index + 1 >= outside.length) return true;
    event.preventDefault();
    outside[index + 1].focus();
  }
  return !event.defaultPrevented;
}

/// The id of what has focus inside [panel]. A panel whose element changes
/// while open, as when its modality changes, gives focus back by it.
String? focusedIdInside(web.Element? panel) {
  final active = deepFocusedElement(web.document.activeElement);
  if (panel == null || active == null || !panel.contains(active)) return null;
  return active.id.isEmpty ? null : active.id;
}

/// Gives focus back to the element now carrying [id].
void refocusById(String? id) {
  if (id == null || web.document.activeElement?.id == id) return;
  (web.document.getElementById(id) as web.HTMLElement?)?.focus();
}
