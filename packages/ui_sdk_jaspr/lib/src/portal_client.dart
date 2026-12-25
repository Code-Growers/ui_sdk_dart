import 'dom_tree.dart' show deepFocusedElement, composedParent, portalSources;

import 'package:jaspr/client.dart';
import 'package:jaspr/dom.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Mounts the child into a CSS-selected container, retaining the inherited
/// components, controller subscriptions and lifecycle of its logical parent.
class SdkPortal extends StatefulComponent {
  const SdkPortal({
    super.key,
    this.container,
    required this.child,
    this.onMount,
  });
  final String? container;
  final Component child;
  final void Function()? onMount;
  @override
  State<SdkPortal> createState() => _PortalState();
}

class _PortalState extends State<SdkPortal> {
  final contentKey = GlobalKey();
  web.Element? target, renderedTarget;
  web.MutationObserver? observer;

  void watch() {
    if (!mounted) return;
    if (component.container == null) {
      observer?.disconnect();
      observer = null;
    } else {
      observer ??=
          web.MutationObserver(
            (() {
              if (target?.isConnected != true) resolve();
            }).toJS,
          )..observe(
            web.document,
            web.MutationObserverInit(subtree: true, childList: true),
          );
    }
    resolve();
  }

  void resolve() {
    if (!mounted) return;
    final selector = component.container;
    final next = selector == null ? null : web.document.querySelector(selector);
    if (next == target) return;
    setState(() => target = next);
  }

  @override
  void initState() {
    super.initState();
    if (component.container != null) {
      context.binding.addPostFrameCallback(watch);
    }
  }

  @override
  void didUpdateComponent(SdkPortal old) {
    super.didUpdateComponent(old);
    if (component.container != old.container || target?.isConnected == false) {
      context.binding.addPostFrameCallback(watch);
    }
  }

  @override
  void dispose() {
    observer?.disconnect();
    super.dispose();
  }

  web.HTMLElement? focusedChild() {
    final active = web.document.activeElement;
    final element = contentKey.currentContext;
    if (active == null ||
        !active.isA<web.HTMLElement>() ||
        element is! Element) {
      return null;
    }
    final root = element.slot.target?.renderObject;
    if (root is! DomRenderObject) return null;
    final first = root is DomRenderFragment ? root.firstChildNode : root.node;
    final last = root is DomRenderFragment ? root.lastChildNode : root.node;
    for (var node = first; node != null; node = node.nextSibling) {
      if (node.contains(active)) {
        final focused = deepFocusedElement(active);
        return focused != null && focused.isA<web.HTMLElement>()
            ? focused as web.HTMLElement
            : null;
      }
      if (node == last) break;
    }
    return null;
  }

  @override
  Component build(BuildContext context) {
    if (renderedTarget != target) {
      renderedTarget = target;
      final focus = focusedChild(), destination = target;
      context.binding.addPostFrameCallback(() {
        if (!mounted || renderedTarget != destination) return;
        component.onMount?.call();
        if (focus?.isConnected != true) return;
        final active = deepFocusedElement(web.document.activeElement);
        if (active == focus) return;
        // A popup can focus its container while moving. Respect focus that
        // has already moved to a different control, including a shadow sibling.
        for (
          web.Element? node = focus;
          node != null;
          node = composedParent(node)
        ) {
          if (active == null || node == active) {
            focus!.focus(web.FocusOptions(preventScroll: true));
            return;
          }
        }
      });
    }
    // Keep the subtree identity across moves. An extra DOM fragment would
    // wrap children that themselves switch between a fragment and an element.
    final content = Builder(key: contentKey, builder: (_) => component.child);
    if (target case final destination?) {
      // Keep the remote render root in its own slot. Local siblings retain a
      // conventional DOM insertion point even though the panel is elsewhere.
      return span(
        attributes: const {'hidden': '', 'data-portal-source': ''},
        [_RemoteRoot(destination, content)],
      );
    }
    // The local parent stays in its own slot when the keyed content moves
    // out and back across the remote root.
    return Builder(builder: (_) => content);
  }
}

class _RemoteRoot extends Component {
  const _RemoteRoot(this.target, this.child);
  final web.Element target;
  final Component child;
  @override
  Element createElement() => _RemoteElement(this);
}

class _RemoteElement extends MultiChildRenderObjectElement {
  _RemoteElement(_RemoteRoot super.component);
  _RemoteRoot get portal => component as _RemoteRoot;
  late final web.HTMLElement host;
  @override
  List<Component> buildChildren() => [portal.child];
  @override
  RenderObject createRenderObject() {
    DomRenderObject? source;
    visitAncestorElements((element) {
      if (element is RenderObjectElement &&
          element.renderObject is DomRenderObject) {
        source = element.renderObject as DomRenderObject;
        return false;
      }
      return true;
    });
    // The source span is created on the client, so this always makes a new div.
    final root = DomRenderElement('div', source!);
    host = root.node as web.HTMLElement;
    host.style.display = 'contents';
    host.setAttribute('data-portal-host', '');
    portalSources[host] = source!.node as web.Element;
    return root;
  }

  @override
  void attachRenderObject() {
    if (host.parentNode != portal.target) portal.target.appendChild(host);
  }

  @override
  void updateRenderObject(RenderObject renderObject) => attachRenderObject();
  @override
  void detachRenderObject() => host.remove();
  @override
  void unmount() {
    host.remove();
    super.unmount();
  }
}
