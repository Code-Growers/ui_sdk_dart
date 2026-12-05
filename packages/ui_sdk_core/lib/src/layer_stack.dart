/// Why a layer of your own is asked to close.
enum LayerDismissReason { escapeKey, outsidePress, windowBlur }

class _Layer {
  _Layer(this.contains, this.modal, this.closeOnBlur, this.onDismiss);
  final bool Function(Object target) contains;
  final bool modal, closeOnBlur;
  final void Function(LayerDismissReason reason) onDismiss;
  bool active = true;
}

/// A stack of dismissable layers, for a popup of a shape the built-in popups
/// don't take, like a ring of actions centered on the pointer. Escape goes to
/// the topmost layer, so a menu opened from inside yours closes first; a
/// press outside closes layers from the top until one contains it; and a
/// modal layer keeps the press that closed it, and its click, from reaching
/// the page beneath.
///
/// The renderer forwards the page's events to [escape], [pointerDown],
/// [click] and [blur], and acts on what they return.
class LayerStack {
  final _stack = <_Layer>[];
  bool _swallowClick = false;

  /// Whether any layer is open.
  bool get isEmpty => _stack.isEmpty;

  /// Makes a layer of the stack until the returned cleanup runs. [contains]
  /// says whether a press target counts as inside, like the layer's element
  /// or the trigger that opened it.
  void Function() bind({
    required bool Function(Object target) contains,
    required void Function(LayerDismissReason reason) onDismiss,
    bool modal = false,
    bool closeOnBlur = false,
  }) {
    final layer = _Layer(contains, modal, closeOnBlur, onDismiss);
    _stack.add(layer);
    return () {
      layer.active = false;
      _stack.remove(layer);
    };
  }

  /// Escape: asks the topmost layer to close. Returns whether a layer took
  /// it, in which case the renderer prevents the key's default.
  bool escape() {
    final top = _stack.lastOrNull;
    if (top == null) return false;
    top.onDismiss(LayerDismissReason.escapeKey);
    return true;
  }

  /// A press on [target]: closes every layer above the one that contains
  /// it. Returns whether the press is consumed, because a modal layer
  /// closed, in which case the renderer keeps it from the page; the click
  /// that follows is consumed too.
  bool pointerDown(Object target) {
    _swallowClick = false;
    final dismissed = <_Layer>[];
    var consume = false;
    for (final layer in _stack.reversed) {
      if (layer.contains(target)) break;
      if (layer.modal) consume = true;
      dismissed.add(layer);
    }
    for (final layer in dismissed) {
      if (layer.active) layer.onDismiss(LayerDismissReason.outsidePress);
    }
    _swallowClick = consume;
    return consume;
  }

  /// A click: returns whether it belongs to a press a modal layer consumed,
  /// so the renderer swallows it. The next press is the page's again.
  bool click() {
    final swallow = _swallowClick;
    _swallowClick = false;
    return swallow;
  }

  /// The window lost focus: closes the layers that ask for it.
  void blur() {
    for (final layer in _stack.reversed.toList()) {
      if (layer.active && layer.closeOnBlur) {
        layer.onDismiss(LayerDismissReason.windowBlur);
      }
    }
  }
}

/// The layer stack shared by layers on one page.
final sharedLayerStack = LayerStack();

/// Makes a layer of [stack], [sharedLayerStack] by default, until the
/// returned cleanup runs. See [LayerStack.bind].
void Function() bindLayer({
  required bool Function(Object target) contains,
  required void Function(LayerDismissReason reason) onDismiss,
  bool modal = false,
  bool closeOnBlur = false,
  LayerStack? stack,
}) => (stack ?? sharedLayerStack).bind(
  contains: contains,
  onDismiss: onDismiss,
  modal: modal,
  closeOnBlur: closeOnBlur,
);
