import 'dart:async';

import 'popup_return_focus.dart';

import 'package:jaspr/jaspr.dart' show BuildContext;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_tree.dart' show composedParent, deepFocusedElement, elementInTree;

typedef _Carried = ({String property, String from, double remaining});

/// A newer popup takes priority over a focus return queued by the previous one.
class PopupFocusOrder {
  static int _opening = 0;
  static void opened() => _opening++;
  static int get current => _opening;

  static final _orders = Expando<int>();

  /// Records which opening showed [panel].
  static void mark(web.Element panel, int order) => _orders[panel] = order;

  /// Whether focus is in an open layer that opened after [order] and isn't
  /// inside [panel], like a confirm whose opening closed the dialog under it.
  static bool heldAbove(int order, web.Element panel) {
    final focused = deepFocusedElement(panel.ownerDocument?.activeElement);
    var above = false;
    for (
      web.Element? node = focused;
      node != null;
      node = composedParent(node)
    ) {
      if (node == panel) return false;
      above |=
          (_orders[node] ?? 0) > order &&
          node.matches(
            'dialog[open],:popover-open,[data-slot=menu-content][data-open]',
          );
    }
    return above;
  }

  static void restoreOnUnmount(
    web.Element? panel,
    web.HTMLElement? opener,
    String? selector, {
    web.HTMLElement? Function()? resolveChosen,
    PopupFocusOrigin? origin,
    PopupReturnPath? path,
  }) {
    final doc = panel?.ownerDocument ?? web.document;
    final active = doc.activeElement;
    if (active != null &&
        active != doc.body &&
        panel?.contains(active) != true) {
      return;
    }
    final order = current;
    scheduleMicrotask(() {
      if (current != order ||
          (doc.activeElement != null && doc.activeElement != doc.body)) {
        return;
      }
      final chosen = selector == null
          ? null
          : doc.querySelector(selector) as web.HTMLElement?;
      PopupFocusOrigin.restore(
        chosen: chosen,
        resolveChosen: resolveChosen,
        origin: origin,
        trigger: opener,
        path: path,
        panel: panel,
        strict: true,
      );
    });
  }

  static void restore(
    BuildContext context,
    int? afterOwnerUpdate,
    void Function() callback,
  ) {
    if (afterOwnerUpdate == null) {
      callback();
    } else {
      // Initially open siblings may attach their layer in a post-frame callback.
      context.binding.addPostFrameCallback(
        () => scheduleMicrotask(() {
          if (_opening == afterOwnerUpdate) callback();
        }),
      );
    }
  }
}

/// Keeps [element] live over every layer, like a toast region over a modal
/// dialog: modal layers don't make it inert, whether they opened before or
/// after, and it stays in front of them. With [onTop] it also stays above the
/// other persistent layers. Returns a function that undoes it. Upstream's
/// `bindPersistentLayer`.
void Function() bindPersistentLayer(
  web.HTMLElement element, {
  bool onTop = false,
}) => DialogLayer.keepPersistent(element, onTop: onTop);

/// Native modal dialogs make everything outside their subtree inert. When a
/// consumer exempts external controls, use the popover top layer and isolate
/// the remaining branches without moving any renderer-owned elements.
class DialogLayer {
  static final _stack = <DialogLayer>[];
  static final _inert = <web.Element, _InertOwnership>{};
  static final _globalPersistent = <web.HTMLElement>{};

  static final _onTop = <web.HTMLElement>{};
  static JSFunction? _onToggle;

  /// Keeps [element] usable and in front while modal layers open. With
  /// [onTop], like the toast region, it also stays above the other persistent
  /// layers, including one shown after it.
  static void Function() keepPersistent(
    web.HTMLElement element, {
    bool onTop = false,
  }) {
    _globalPersistent.add(element);
    if (onTop) _onTop.add(element);
    _listenToggles();
    _sync(raisePersistent: true);
    return () {
      _onTop.remove(element);
      _listenToggles();
      if (_globalPersistent.remove(element)) _sync();
    };
  }

  // A persistent layer shown after one kept on top goes under it again.
  static void _listenToggles() {
    final listen = _onTop.isNotEmpty;
    if (listen == (_onToggle != null)) return;
    if (listen) {
      _onToggle = ((web.ToggleEvent e) {
        final target = e.target;
        if (e.newState != 'open' ||
            target == null ||
            !target.isA<web.HTMLElement>() ||
            _onTop.contains(target) ||
            !_globalPersistent.contains(target)) {
          return;
        }
        _showAgain(_onTop);
      }).toJS;
      web.document.addEventListener('toggle', _onToggle, true.toJS);
    } else {
      web.document.removeEventListener('toggle', _onToggle, true.toJS);
      _onToggle = null;
    }
  }

  static void _showAgain(Iterable<web.HTMLElement> elements) {
    for (final el in elements.toList()) {
      if (!el.isConnected || !el.matches(':popover-open')) continue;
      final focused = web.document.activeElement as web.HTMLElement?;
      el.hidePopover();
      el.showPopover();
      if (el.contains(focused)) focused?.focus();
    }
  }

  static web.MutationObserver? _observer;
  web.HTMLDialogElement? _element;
  ({web.HTMLDialogElement element, bool topLayer})? _exit;
  bool get showingExit => _exit != null;
  bool get usesPopover =>
      managed || _exit?.topLayer == true || _releaseChild != null;
  void Function()? _releaseChild;
  web.HTMLDialogElement? _child;

  /// Shows a nonmodal dialog rendered outside the dialog it opened from as a
  /// top-layer popover kept out of modal isolation, so it stays usable when
  /// that parent turns modal.
  void showChild(web.HTMLDialogElement element) {
    if (!element.open) element.show();
    element.setAttribute('popover', 'manual');
    if (!element.matches(':popover-open')) element.showPopover();
    _child = element;
    _releaseChild ??= keepPersistent(element);
  }

  void releaseChild() {
    final release = _releaseChild, element = _child;
    if (release == null || element == null) return;
    _releaseChild = null;
    _child = null;
    if (element.matches(':popover-open')) element.hidePopover();
    element.removeAttribute('popover');
    release();
  }

  List<web.Element> _persistent = const [];
  bool managed = false;
  bool get top => _stack.lastOrNull == this;

  /// Nonmodal descendants of the frontmost dialog can still handle document events.
  /// Whether this layer manager is holding an element inert for an open modal.
  static bool ownsInert(web.Element element) => _inert.containsKey(element);

  static bool allowsInteraction(web.Element? anchor) {
    final top = _stack.lastOrNull?._element;
    return top == null || top.contains(anchor) || isPersistent(anchor);
  }

  /// Whether an open modal dialog covers [node], also one the browser alone
  /// holds the page behind.
  static bool covers(web.Element node) {
    if (!allowsInteraction(node)) return true;
    final modals = web.document.querySelectorAll('dialog:modal');
    for (var i = 0; i < modals.length; i++) {
      if (modals.item(i)!.contains(node)) return false;
    }
    return modals.length > 0 && !isPersistent(node);
  }

  static bool isPersistent(web.EventTarget? target) {
    if (target == null || !target.isA<web.Element>()) return false;
    final element = target as web.Element;
    return _globalPersistent.any(
          (node) => node.isConnected && node.contains(element),
        ) ||
        _stack.any(
          (layer) => layer._persistent.any(
            (node) => node.isConnected && node.contains(element),
          ),
        );
  }

  /// Shows this layer above the others, or below the first of [under], the
  /// layers of popups opened from inside it, which stay above it.
  void show(
    web.HTMLDialogElement element,
    Iterable<web.Element> persistent, {
    Iterable<DialogLayer> under = const [],
  }) {
    _element = element;
    _persistent = persistent.where((el) => el.isConnected).toList();
    if (!_stack.contains(this)) {
      final index = _stack.indexWhere(under.contains);
      if (index < 0) {
        _stack.add(this);
      } else {
        _stack.insert(index, this);
      }
    }
    _sync();
  }

  void release() {
    finishExit();
    releaseChild();
    if (!_stack.remove(this)) return;
    if (managed) _hidePopover();
    managed = false;
    _element = null;
    _persistent = const [];
    _sync();
  }

  /// Keep the inert exit in the same stacking context as the open dialog.
  void close(web.HTMLDialogElement dialog, {required bool animate}) {
    final topLayer = managed || dialog.matches(':modal');
    final backdrop = animate
        ? _backdropTransitions(dialog)
        : const <_Carried>[];
    if (dialog.matches(':modal') && !dialog.open) dialog.open = true;
    release();
    if (dialog.open) dialog.close();
    if (!animate || !dialog.isConnected) return;
    _exit = (element: dialog, topLayer: topLayer);
    dialog.setAttribute('inert', '');
    dialog.open = true;
    if (topLayer) {
      dialog.setAttribute('popover', 'manual');
      dialog.showPopover();
      _carryBackdrop(dialog, backdrop);
    }
  }

  // Leaving the modal top layer replaces the ::backdrop, which drops the
  // transitions of its exit. The exit's new backdrop plays them on from
  // where they were, so the content keeps its ending style until they end.
  static List<_Carried> _backdropTransitions(web.HTMLDialogElement dialog) {
    final carried = <_Carried>[];
    final style = web.window.getComputedStyle(dialog, '::backdrop');
    for (final animation
        in dialog
            .getAnimations(web.GetAnimationsOptions(subtree: true))
            .toDart) {
      if (!animation.isA<web.CSSTransition>()) continue;
      final effect = animation.effect;
      if (effect == null ||
          !effect.isA<web.KeyframeEffect>() ||
          (effect as web.KeyframeEffect).pseudoElement != '::backdrop') {
        continue;
      }
      final timing = effect.getComputedTiming();
      final end = timing.endTime, local = timing.localTime;
      if (!end.isA<JSNumber>()) continue;
      final elapsed = local != null && local.isA<JSNumber>()
          ? (local as JSNumber).toDartDouble
          : 0.0;
      final remaining = (end as JSNumber).toDartDouble - elapsed;
      if (!remaining.isFinite || remaining <= 0) continue;
      final property = (animation as web.CSSTransition).transitionProperty;
      carried.add((
        property: property,
        from: style.getPropertyValue(property),
        remaining: remaining,
      ));
    }
    return carried;
  }

  static void _carryBackdrop(
    web.HTMLDialogElement dialog,
    List<_Carried> carried,
  ) {
    if (carried.isEmpty) return;
    final style = web.window.getComputedStyle(dialog, '::backdrop');
    for (final item in carried) {
      final to = style.getPropertyValue(item.property);
      if (to == item.from) continue;
      final key = item.property.replaceAllMapped(
        RegExp(r'-([a-z])'),
        (m) => m[1]!.toUpperCase(),
      );
      dialog.animate(
        [
              {key: item.from},
              {key: to},
            ].jsify()!
            as JSArray<JSObject>,
        {'duration': item.remaining, 'pseudoElement': '::backdrop'}.jsify()!,
      );
    }
  }

  void finishExit() {
    final exit = _exit;
    if (exit == null) return;
    _exit = null;
    final dialog = exit.element;
    if (exit.topLayer) {
      if (dialog.matches(':popover-open')) dialog.hidePopover();
      dialog.removeAttribute('popover');
    }
    dialog.open = false;
  }

  void _hidePopover() {
    final el = _element!;
    if (el.matches(':popover-open')) el.hidePopover();
    el.removeAttribute('popover');
  }

  static void _sync({bool raisePersistent = false}) {
    final layers = _stack
        .where((l) => l._element?.isConnected == true)
        .toList();
    final custom =
        _globalPersistent.any((element) => element.isConnected) ||
        layers.any((l) => l._persistent.isNotEmpty) ||
        (layers.isNotEmpty && _liveRegions(layers).isNotEmpty);
    // Restore background branches before a child or its opener requests focus.
    _isolate(custom && layers.isNotEmpty ? _allowed : const []);
    // A layer shown again rises above those opened after it, so they rise too.
    var raised = false;
    for (final layer in layers) {
      final el = layer._element!;
      if (!raised &&
          layer.managed == custom &&
          el.open &&
          (custom ? el.matches(':popover-open') : el.matches(':modal'))) {
        continue;
      }
      final active = web.document.activeElement as web.HTMLElement?;
      raisePersistent = true;
      raised = true;
      if (layer.managed) layer._hidePopover();
      if (el.open) el.close();
      layer.managed = custom;
      if (custom) {
        el.setAttribute('popover', 'manual');
        el.show();
        if (el.isConnected) el.showPopover();
      } else {
        el.showModal();
      }
      if (active != null && el.contains(active)) active.focus();
    }
    if (custom && layers.isNotEmpty) {
      final body = web.document.body;
      if (body != null && _observer == null) {
        _observer = web.MutationObserver((() => _isolate(_allowed)).toJS)
          ..observe(
            body,
            web.MutationObserverInit(childList: true, subtree: true),
          );
      }
    } else {
      _observer?.disconnect();
      _observer = null;
    }
    if (raisePersistent) {
      // Those kept on top go last, so they stay above the others.
      _showAgain([
        ..._globalPersistent.where((el) => !_onTop.contains(el)),
        ..._onTop.where(_globalPersistent.contains),
      ]);
    }
  }

  // A carousel's slides and a calendar's heading are live, but they are page
  // content, so they go inert with the page. So does a region set to off,
  // whatever its role. The SDK's own announcer stays live on its own.
  static const _liveSelector =
      '[aria-live]:not([data-slot="carousel-content"])'
      ':not([data-slot="calendar-heading"]):not([aria-live="off"]),'
      '[role="status"]:not([aria-live="off"]),'
      '[role="alert"]:not([aria-live="off"]),'
      '[role="log"]:not([aria-live="off"]),'
      'output:not([aria-live="off"])';

  /// Page live regions outside the layers and popups, which a modal leaves
  /// live.
  static List<web.Element> _liveRegions(List<DialogLayer> layers) {
    final found = web.document.querySelectorAll(_liveSelector);
    return [
      for (var i = 0; i < found.length; i++)
        if (found.item(i) case final web.Element el
            // Popups' own regions, even one closing, live and go with them.
            when el.closest('[data-ui-sdk-announcer],dialog') == null &&
                !layers.any((l) => l._element?.contains(el) == true))
          el,
    ];
  }

  // What a person can operate in a title that stays live for its text.
  static const _controls =
      'a[href],area[href],button,input:not([type=hidden]),select,textarea,'
      'iframe,summary,audio[controls],video[controls],'
      '[contenteditable]:not([contenteditable=false]),'
      '[tabindex]:not([tabindex^="-"])';

  static Set<web.Element> _titles = const {};

  /// Whether [node] is in a title that stays live behind an open modal only to
  /// name its dialog, so nothing in it can be used.
  static bool onlyNames(web.Element node) {
    if (_titles.isEmpty) return false;
    for (web.Element? el = node; el != null; el = composedParent(el)) {
      if (_titles.contains(el)) return true;
    }
    return false;
  }

  // The title of a dialog the frontmost modal opened inside stays live, or
  // Chromium names that dialog "" while the modal is open. One that holds the
  // modal or is a control itself is no title to keep.
  static Iterable<web.Element> _ancestorTitles() sync* {
    final panel = _stack
        .where((l) => l._element?.isConnected == true)
        .lastOrNull
        ?._element;
    if (panel == null) return;
    for (
      var node = composedParent(panel);
      node != null;
      node = composedParent(node)
    ) {
      if (!node.matches('dialog,[role="dialog"],[role="alertdialog"]')) {
        continue;
      }
      final ids = node.getAttribute('aria-labelledby') ?? '';
      for (final id in ids.split(RegExp(r'\s+'))) {
        final title = id.isEmpty ? null : elementInTree(node, id);
        if (title != null &&
            node.contains(title) &&
            !title.contains(panel) &&
            !title.matches(_controls)) {
          yield title;
        }
      }
    }
  }

  static List<web.Element> get _allowed => [
    ..._liveRegions(_stack),
    ..._globalPersistent.where((el) => el.isConnected),
    if (_stack
            .where((l) => l._element?.isConnected == true)
            .lastOrNull
            ?._element
        case final panel?)
      panel,
    for (final layer in _stack)
      ...layer._persistent.where((e) => e.isConnected),
  ];

  static void _isolate(List<web.Element> allowed) {
    final blocked = <web.Element>{};
    final titles = allowed.isEmpty
        ? const <web.Element>{}
        : _ancestorTitles().toSet();
    final kept = <web.Element>{};
    void visit(web.Element parent) {
      if (allowed.contains(parent)) return;
      if (titles.contains(parent)) {
        // Its text stays, and its controls go inert with the page.
        kept.add(parent);
        final controls = parent.querySelectorAll(_controls);
        for (var i = 0; i < controls.length; i++) {
          final control = controls.item(i) as web.Element;
          if (!allowed.any((el) => el.contains(control))) blocked.add(control);
        }
        return;
      }
      final children = parent.children;
      for (var i = 0; i < children.length; i++) {
        final child = children.item(i)!;
        if (parent == web.document.body &&
            child.hasAttribute('data-ui-sdk-announcer')) {
          continue;
        }
        if (allowed.any((el) => child.contains(el)) ||
            titles.any((el) => child.contains(el))) {
          visit(child);
        } else {
          blocked.add(child);
        }
      }
    }

    if (allowed.isNotEmpty && web.document.body != null) {
      visit(web.document.body!);
    }
    _titles = kept;
    for (final el
        in _inert.keys.where((el) => !blocked.contains(el)).toList()) {
      _inert.remove(el)!.release();
    }
    for (final el in blocked) {
      if (!el.hasAttribute('inert')) {
        _inert.remove(el)?.release();
        el.setAttribute('inert', '');
        _inert[el] = _InertOwnership(el);
      }
    }
  }
}

class _InertOwnership {
  _InertOwnership(this.element) {
    observer = web.MutationObserver(note.toJS)
      ..observe(
        element,
        web.MutationObserverInit(
          attributes: true,
          attributeFilter: ['inert'.toJS].toJS,
          attributeOldValue: true,
        ),
      );
  }

  final web.Element element;
  late final web.MutationObserver observer;
  bool wrote = false, readded = false;

  void note(JSArray<web.MutationRecord> records) {
    final list = records.toDart;
    wrote |= list.isNotEmpty;
    readded |= list.any((record) => record.oldValue == null);
  }

  void release() {
    // Include page writes made in the same task as the modal close.
    note(observer.takeRecords());
    observer.disconnect();
    if (!wrote || readded) {
      element.removeAttribute('inert');
    } else if (element.hasAttribute('inert')) {
      // Reassert app-owned inertness so a surrounding tab stop can recalculate.
      element.setAttribute('inert', '');
    }
  }
}
