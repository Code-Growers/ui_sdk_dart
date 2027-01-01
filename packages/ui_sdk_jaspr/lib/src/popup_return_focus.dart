import 'dart:async';

import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_tree.dart';
import 'dialog_layer.dart' show PopupFocusOrder;
import 'focusable_descendants.dart';
import 'input_source.dart';
import 'popup_focus.dart' show popupTabStops;

typedef _Caret = ({web.Range range, bool backward});

typedef _Step = ({web.Element node, web.Element? next, web.Element? previous});

/// Remembers the trigger's position even if a renderer removes its whole row.
class PopupReturnPath {
  final _steps = <_Step>[];

  static final _panels = Expando<PopupReturnPath>();
  static web.HTMLElement? _lastClosed;
  web.HTMLElement? _before, _lastTarget;
  PopupReturnPath? _parent;
  bool _beforeFirst = false;

  /// Capture this before presenting the new layer moves focus away.
  void open({required bool preferBefore}) {
    _steps.clear();
    final active = deepFocusedElement(web.document.activeElement);
    _before = active == null || active == web.document.body
        // An item that closed its menu left its own target.
        ? (_lastClosed == null ? _pressed() : null)
        : active.isA<web.HTMLElement>()
        ? active as web.HTMLElement
        : null;
    _parent = _ownerOf(_before ?? active);
    _lastTarget = _parent == null ? _lastClosed : null;
    _beforeFirst = preferBefore;
  }

  // Safari leaves focus on the page when it presses a button.
  static web.HTMLElement? _pressed() {
    final pressed = InputSource.lastPressed;
    if (pressed == null || !pressed.isConnected) return null;
    final focusable = composedClosest(pressed, FocusableDescendants.focusables);
    return focusable != null && focusable.isA<web.HTMLElement>()
        ? focusable as web.HTMLElement
        : null;
  }

  PopupReturnPath? _ownerOf(web.Element? node) {
    for (var el = node; el != null; el = composedParent(el)) {
      final owner = _panels[el];
      if (owner != null && owner != this) return owner;
    }
    return null;
  }

  final _bound = <web.Element>{};
  void bind(web.Element? panel) {
    if (panel == null) return;
    _panels[panel] = this;
    _bound.add(panel);
  }

  void restoreOnUnmount({
    String? selector,
    web.HTMLElement? Function()? resolveChosen,
  }) {
    if (_bound.isEmpty) return;
    final active = web.document.activeElement;
    final panel =
        _bound.where((el) => el.contains(active)).firstOrNull ?? _bound.first;
    PopupFocusOrder.restoreOnUnmount(
      panel,
      anchor,
      selector,
      resolveChosen: resolveChosen,
      path: this,
    );
  }

  void close() {
    if (_bound.isEmpty) return;
    for (final panel in _bound) {
      if (_panels[panel] == this) _panels[panel] = null;
    }
    _bound.clear();
    // An item can close its menu before the next popup captures its opener.
    final target = targets()
        .where(
          (el) =>
              el.isConnected &&
              !el.matches(':disabled') &&
              composedClosest(el, '[hidden],[inert]') == null,
        )
        .firstOrNull;
    _lastClosed = target;
    Timer.run(() {
      if (_lastClosed == target) _lastClosed = null;
    });
  }

  Iterable<web.HTMLElement> targets({
    web.Element? panel,
    bool strict = false,
    Set<PopupReturnPath>? seen,
  }) sync* {
    final visited = seen ?? <PopupReturnPath>{};
    if (!visited.add(this)) return;
    final parent = _parent;
    if (!_beforeFirst && anchor != null) yield anchor!;
    if (_before != null) yield _before!;
    if (parent != null) {
      yield* parent.targets(panel: panel, strict: strict, seen: visited);
    }
    if (_lastTarget != null) yield _lastTarget!;
    if (_beforeFirst && anchor != null) yield anchor!;
    yield* nearby(panel, strict: strict);
  }

  web.HTMLElement? get anchor => _steps.firstOrNull?.node as web.HTMLElement?;

  void remember(web.HTMLElement? trigger) {
    if (trigger == null || !trigger.isConnected || trigger == anchor) return;
    if (anchor != null) {
      _before = trigger;
      _parent = _ownerOf(trigger);
      _lastTarget = null;
      _beforeFirst = false;
    }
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
        !active.isA<web.HTMLElement>()) {
      return null;
    }
    if (shortcut &&
        composedClosest(active, 'dialog,[popover],[data-slot=menu-content]') !=
            null) {
      return null;
    }
    final el = active as web.HTMLElement;
    return PopupFocusOrigin._(el, _selection(el));
  }

  static _Caret? _selection(web.HTMLElement el) {
    if (!el.isContentEditable) return null;
    final selection = el.ownerDocument!.getSelection();
    if (selection == null ||
        selection.rangeCount == 0 ||
        !el.contains(selection.anchorNode) ||
        !el.contains(selection.focusNode)) {
      return null;
    }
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
    web.HTMLElement? Function()? resolveChosen,
    PopupFocusOrigin? origin,
    web.HTMLElement? trigger,
    PopupReturnPath? path,
    web.Element? panel,
    web.HTMLElement? fallback,
    bool strict = false,
  }) {
    final order = PopupFocusOrder.current;
    Iterable<web.HTMLElement> candidates() sync* {
      if (resolveChosen?.call() case final target?) yield target;
      if (chosen != null) yield chosen;
      if (path != null) yield* path.targets(panel: panel, strict: strict);
      yield* [origin?.element, trigger].nonNulls;
      if (fallback != null) yield fallback;
    }

    web.HTMLElement? focus() {
      final tried = <web.HTMLElement>{};
      for (final el in candidates()) {
        if (!tried.add(el) ||
            !el.isConnected ||
            el.matches(':disabled') ||
            panel?.contains(el) == true) {
          continue;
        }
        // Preserve a selection the app set while the popup was open.
        final saved = el == origin?.element
            ? _selection(el) ?? origin?._caret
            : null;
        el.focus(web.FocusOptions(preventScroll: true));
        final doc = el.ownerDocument!;
        if (deepFocusedElement(doc.activeElement) != el &&
            doc.activeElement != el) {
          continue;
        }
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
        return el;
      }
      return null;
    }

    final returned = focus();
    if (returned == null || strict || path == null) return;
    // The close action may remove the row after its button took focus.
    Timer.run(() {
      if (returned.isConnected || order != PopupFocusOrder.current) return;
      final doc = returned.ownerDocument!;
      final active = deepFocusedElement(doc.activeElement);
      if (active == null ||
          active == doc.body ||
          !active.isConnected ||
          composedClosest(active, '[inert],[hidden]') != null ||
          active.getClientRects().length == 0) {
        focus();
      }
    });
  }
}
