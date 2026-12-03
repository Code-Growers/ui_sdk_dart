import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_tree.dart';
import 'popup_focus.dart' show popupTabStops;

typedef _Caret = ({web.Range range, bool backward});

typedef _Step = ({web.Element node, web.Element? next, web.Element? previous});

/// Remembers the trigger's position even if a renderer removes its whole row.
class PopupReturnPath {
  final _steps = <_Step>[];

  web.HTMLElement? get anchor => _steps.firstOrNull?.node as web.HTMLElement?;

  void remember(web.HTMLElement? trigger) {
    if (trigger == null || !trigger.isConnected || trigger == anchor) return;
    _steps.clear();
    for (web.Element? el = trigger; el != null; el = composedParent(el)) {
      _steps.add((
        node: el,
        next: el.nextElementSibling,
        previous: el.previousElementSibling,
      ));
      if (el == el.ownerDocument?.body) break;
    }
  }

  Iterable<web.HTMLElement> nearby(
    web.Element? panel, {
    required bool strict,
  }) sync* {
    final trigger = anchor;
    if (trigger == null || panel?.contains(trigger) == true) return;
    final index = _steps.indexWhere((step) => step.node.isConnected);
    if (index < 0) return;
    final removed = index == 0 ? null : _steps[index - 1];
    final parent = _steps[index].node;
    bool inPlace(web.Element? el) =>
        el != null && el.isConnected && composedParent(el) == parent;
    final next = removed?.next, previous = removed?.previous;
    if (removed != null && strict) {
      final gap = inPlace(next)
          ? next!.previousElementSibling == previous
          : next == null &&
                (previous == null
                    ? parent.firstElementChild == null
                    : inPlace(previous) && previous.nextElementSibling == null);
      if (!gap) return;
    }
    final pivot = removed == null
        ? trigger
        : inPlace(next)
        ? next!
        : inPlace(previous)
        ? previous!
        : parent;
    final includePivot = removed != null && (pivot == next || pivot == parent);
    final position = DomObservationPosition.of(pivot);
    if (position == null) return;
    for (final step in _steps.skip(index == 0 ? 1 : index)) {
      if (!step.node.isConnected || !step.node.isA<web.HTMLElement>()) continue;
      final stops = popupTabStops(step.node as web.HTMLElement, skip: panel);
      final before = <web.HTMLElement>[];
      for (final stop in stops) {
        if (pivot.contains(stop)) {
          if (includePivot) yield stop;
          if (pivot == previous) before.add(stop);
        } else {
          final other = DomObservationPosition.of(stop);
          if (other == null) continue;
          if (position.compareTo(other) < 0) {
            yield stop;
          } else {
            before.add(stop);
          }
        }
      }
      yield* before.reversed;
    }
  }
}

/// Focus and selection in the editor or control that invoked a popup.
class PopupFocusOrigin {
  PopupFocusOrigin._(this.element, this._caret);
  final web.HTMLElement element;
  final _Caret? _caret;

  static PopupFocusOrigin? capture({bool shortcut = false}) {
    final active = deepFocusedElement(web.document.activeElement);
    if (active == null ||
        active == web.document.body ||
        !active.isA<web.HTMLElement>())
      return null;
    if (shortcut &&
        composedClosest(active, 'dialog,[popover],[data-slot=menu-content]') !=
            null)
      return null;
    final el = active as web.HTMLElement;
    return PopupFocusOrigin._(el, _selection(el));
  }

  static _Caret? _selection(web.HTMLElement el) {
    if (!el.isContentEditable) return null;
    final selection = el.ownerDocument!.getSelection();
    if (selection == null ||
        selection.rangeCount == 0 ||
        !el.contains(selection.anchorNode) ||
        !el.contains(selection.focusNode))
      return null;
    final range = selection.getRangeAt(0).cloneRange();
    return (
      range: range,
      backward:
          !range.collapsed &&
          selection.anchorNode == range.endContainer &&
          selection.anchorOffset == range.endOffset,
    );
  }

  static void restore({
    web.HTMLElement? chosen,
    PopupFocusOrigin? origin,
    web.HTMLElement? trigger,
    web.HTMLElement? alternate,
    PopupReturnPath? path,
    web.Element? panel,
    web.HTMLElement? fallback,
    bool strict = false,
  }) {
    Iterable<web.HTMLElement> candidates() sync* {
      yield* [chosen, origin?.element, trigger, alternate].nonNulls;
      if (path != null) yield* path.nearby(panel, strict: strict);
      if (fallback != null) yield fallback;
    }

    final tried = <web.HTMLElement>{};
    for (final el in candidates()) {
      if (!tried.add(el) ||
          !el.isConnected ||
          el.matches(':disabled') ||
          panel?.contains(el) == true)
        continue;
      // Preserve a selection the app set while the popup was open.
      final saved = el == origin?.element
          ? _selection(el) ?? origin?._caret
          : null;
      el.focus(web.FocusOptions(preventScroll: true));
      final doc = el.ownerDocument!;
      if (deepFocusedElement(doc.activeElement) != el &&
          doc.activeElement != el)
        continue;
      if (saved != null &&
          el.contains(saved.range.startContainer) &&
          el.contains(saved.range.endContainer)) {
        final r = saved.range;
        if (saved.backward) {
          doc.getSelection()?.setBaseAndExtent(
            r.endContainer,
            r.endOffset,
            r.startContainer,
            r.startOffset,
          );
        } else {
          doc.getSelection()?.setBaseAndExtent(
            r.startContainer,
            r.startOffset,
            r.endContainer,
            r.endOffset,
          );
        }
      }
      return;
    }
  }
}
