import 'dart:async';

/// A part that left the page while it held focus.
class LostFocus<P, E extends Object> {
  const LostFocus(this.key, this.props, this.element);

  /// The part's key.
  final String key;

  /// The props of the part's last render.
  final P props;

  /// Its element, now out of the page or about to be.
  final E element;
}

/// Keeps focus in a collection when the part that holds it leaves the page,
/// like an item inside a branch that collapses or a row that's deleted:
/// [fallback] names the element to focus instead, a microtask later, once
/// the renderer is done removing. Focus that moved elsewhere first stays
/// there.
///
/// The renderer reports focus with [focusIn] and [focusOut] for the innermost
/// bound part around the focused node, and reads the page through
/// [activeElement] (null when focus fell to the page itself), [contains] and
/// [isConnected].
class FocusRecovery<P, E extends Object> {
  FocusRecovery({
    required this.fallback,
    required this.activeElement,
    required this.contains,
    required this.focusElement,
    this.isConnected,
  });

  /// The element to focus instead of a part that left with focus, or null to
  /// let focus go.
  final E? Function(LostFocus<P, E> lost) fallback;

  /// The focused node, or null when focus is on the page itself.
  final Object? Function() activeElement;

  /// Whether [node] is [element] or inside it.
  final bool Function(E element, Object? node) contains;

  /// Moves platform focus to an element.
  final void Function(E element) focusElement;

  /// Whether a node is still on the page. Defaults to true.
  final bool Function(Object node)? isConnected;

  final _bound = <E>{};
  // The bound element that held focus last, until focus leaves it for good.
  E? _holder;

  bool _connected(Object node) => isConnected?.call(node) ?? true;

  /// Reports that focus entered [element], the innermost bound part around
  /// the focused node.
  void focusIn(E element) {
    if (_bound.contains(element)) _holder = element;
  }

  /// Reports that focus left [element]. Focus moving elsewhere lets go,
  /// unless the element left the page, which some platforms report as a
  /// blur too.
  void focusOut(E element) => scheduleMicrotask(() {
    if (_holder == element &&
        _connected(element) &&
        !contains(element, activeElement())) {
      _holder = null;
    }
  });

  /// Tracks a bound part. Returns its cleanup, which runs as the part leaves.
  void Function() bind(E element, String key, P props) {
    _bound.add(element);
    // Bound with focus already inside, like a part bound again in the same
    // update, it holds focus.
    final active = activeElement();
    if (contains(element, active) &&
        !_bound.any(
          (other) =>
              other != element &&
              contains(element, other) &&
              contains(other, active),
        )) {
      _holder = element;
    }
    return () {
      _bound.remove(element);
      final active = activeElement();
      final held =
          contains(element, active) || _holder == element && active == null;
      if (_holder == element) _holder = null;
      if (!held) return;
      final lost = LostFocus<P, E>(key, props, element);
      scheduleMicrotask(() {
        final now = activeElement();
        // Bound again meanwhile with focus still inside, like a row whose
        // value changed: it keeps focus.
        if (_bound.contains(element) && contains(element, now)) return;
        // Something else took focus meanwhile, like a dialog the removal opened.
        if (now != null && _connected(now) && !contains(element, now)) return;
        final target = fallback(lost);
        if (target != null && _connected(target)) focusElement(target);
      });
    };
  }
}
