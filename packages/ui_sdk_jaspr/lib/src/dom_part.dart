import 'package:jaspr/jaspr.dart';
import 'package:universal_web/web.dart' as web;

const _backdropReset = 'data-ui-sdk-backdrop-reset';

void _installBackdropReset(web.Element element) {
  final tree = element.getRootNode();
  final doc = element.ownerDocument;
  if (doc == null) return;
  final web.Node container;
  if (tree.nodeType == 11) {
    final fragment = tree as web.DocumentFragment;
    if (fragment.querySelector('style[$_backdropReset]') != null) return;
    container = fragment;
  } else {
    final head = doc.head;
    if (head == null || head.querySelector('style[$_backdropReset]') != null)
      return;
    container = head;
  }
  final style = doc.createElement('style')..setAttribute(_backdropReset, '');
  style.textContent = r'''
@layer ui-sdk {
  :where([data-slot="backdrop"][popover], [data-slot$="-backdrop"][popover]) {
    position: fixed;
    inset: 0;
    width: auto;
    height: auto;
    max-width: none;
    max-height: none;
    margin: 0;
    padding: 0;
    border: 0;
    overflow: visible;
    background: none;
    color: inherit;
  }
}
''';
  container.appendChild(style);
}

/// Renders a primitive part during SSR and binds its element after mounting.
/// [bind] may return a cleanup for observers, event listeners or measurements.
class SdkDomPart extends StatefulComponent {
  const SdkDomPart({
    super.key,
    required this.slot,
    required this.tag,
    this.id,
    this.classes,
    this.attributes = const {},
    this.events = const {},
    this.children = const [],
    this.bind,
  });
  final String slot, tag;
  final String? id, classes;
  final Map<String, String> attributes;
  final Map<String, EventCallback> events;
  final List<Component> children;
  final void Function()? Function(web.Element element)? bind;

  @override
  State<SdkDomPart> createState() => _DomPartState();
}

class _DomPartState extends State<SdkDomPart> {
  final key = GlobalNodeKey<web.Element>();
  web.Element? bound;
  void Function()? cleanup;
  void detach() {
    bound = null;
    final old = cleanup;
    cleanup = null;
    old?.call();
  }

  void sync() {
    if (!mounted) return;
    final node = key.currentNode;
    if (node == bound) return;
    detach();
    bound = node;
    if (node != null) {
      final slot = component.slot;
      if (slot == 'backdrop' || slot.endsWith('-backdrop'))
        _installBackdropReset(node);
      cleanup = component.bind?.call(node);
    }
  }

  @override
  void didUpdateComponent(SdkDomPart old) {
    super.didUpdateComponent(old);
    if (old.bind != component.bind || old.slot != component.slot) detach();
  }

  @override
  void dispose() {
    detach();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    if (kIsWeb) context.binding.addPostFrameCallback(sync);
    return Component.element(
      key: key,
      tag: component.tag,
      id: component.id,
      classes: component.classes,
      attributes: {...component.attributes, 'data-slot': component.slot},
      events: component.events,
      children: component.children,
    );
  }
}
