
import 'input_event.dart' show isKeyEvent;
import 'package:ui_sdk_core/ui_sdk_core.dart'
    show LayerDismissReason, LayerStack;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Each document's own stack, so Escape pressed in one, like an iframe's,
// goes to the topmost layer of that document.
final _stacks = Expando<LayerStack>();
final _listening = <_DocumentListeners>[];

/// The page events of one document with a layer open, forwarded to a stack.
class _DocumentListeners {
  _DocumentListeners(this.document, this.view, this.stack);
  final web.Document document;
  final web.Window view;
  final LayerStack stack;
  int layers = 0;

  /// The event a dismissal runs for.
  web.Event? event;

  T _during<T>(web.Event e, T Function() run) {
    final outer = event;
    event = e;
    try {
      return run();
    } finally {
      event = outer;
    }
  }

  late final _key = ((web.KeyboardEvent e) {
    if (!isKeyEvent(e)) return;
    // Escape ends an input method's composition first.
    if (e.key != 'Escape' || e.defaultPrevented || e.isComposing) return;
    if (_during(e, stack.escape)) e.preventDefault();
  }).toJS;
  late final _down = ((web.PointerEvent e) {
    final target = e.composedPath().toDart.firstOrNull;
    if (target == null) return;
    if (_during(e, () => stack.pointerDown(target))) e.preventDefault();
  }).toJS;
  late final _click = ((web.MouseEvent e) {
    if (!stack.click()) return;
    e.preventDefault();
    e.stopPropagation();
  }).toJS;
  late final _blur = ((web.Event e) {
    if (e.target == view) _during(e, stack.blur);
  }).toJS;

  void start() {
    view.addEventListener('keydown', _key);
    view.addEventListener('pointerdown', _down, true.toJS);
    view.addEventListener('click', _click, true.toJS);
    view.addEventListener('blur', _blur);
  }

  void stop() {
    view.removeEventListener('keydown', _key);
    view.removeEventListener('pointerdown', _down, true.toJS);
    view.removeEventListener('click', _click, true.toJS);
    view.removeEventListener('blur', _blur);
  }
}

/// Makes [element] a dismissable layer until the returned cleanup runs, for
/// a popup of a shape the built-in ones don't take, like a ring of actions
/// centered on the pointer. Escape goes to the topmost layer of the
/// element's document, a press outside closes layers from the top until one
/// contains it, and a [modal] one keeps that press and its click from the
/// page. The element's own document and window are heard, so a layer in an
/// iframe hears Escape and presses there.
///
/// [contains] names other nodes that count as inside, like the trigger that
/// opened it. [stack] defaults to one per document.
void Function() bindLayerElement(
  web.Element element, {
  required void Function(LayerDismissReason reason, web.Event event) onDismiss,
  bool Function(web.Node target)? contains,
  bool modal = false,
  bool closeOnBlur = false,
  LayerStack? stack,
}) {
  final doc = element.ownerDocument ?? web.document;
  final view = doc.defaultView;
  final layers = stack ?? (_stacks[doc] ??= LayerStack());
  var listeners = _listening
      .where((l) => l.document == doc && identical(l.stack, layers))
      .firstOrNull;
  if (view != null && listeners == null) {
    listeners = _DocumentListeners(doc, view, layers)..start();
    _listening.add(listeners);
  }
  final heard = listeners;
  heard?.layers++;
  final unbind = layers.bind(
    contains: (target) {
      final node = target as web.Node;
      return element.contains(node) || (contains?.call(node) ?? false);
    },
    onDismiss: (reason) =>
        onDismiss(reason, heard?.event ?? web.Event('dismiss')),
    modal: modal,
    closeOnBlur: closeOnBlur,
  );
  var bound = true;
  return () {
    if (!bound) return;
    bound = false;
    unbind();
    if (heard != null && --heard.layers == 0) {
      heard.stop();
      _listening.remove(heard);
    }
  };
}
