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
  web.Element? target;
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
    context.binding.addPostFrameCallback(() {
      if (mounted) component.onMount?.call();
    });
  }

  @override
  void initState() {
    super.initState();
    if (component.container != null)
      context.binding.addPostFrameCallback(watch);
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

  @override
  Component build(BuildContext context) {
    if (target case final destination?) {
      // Keep the remote render root in its own slot. Local siblings retain a
      // conventional DOM insertion point even though the panel is elsewhere.
      return span(
        attributes: const {'hidden': '', 'data-portal-source': ''},
        [_RemoteRoot(destination, component.child)],
      );
    }
    return component.child;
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
  final host = web.document.createElement('div') as web.HTMLElement;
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
    host.style.display = 'contents';
    host.setAttribute('data-portal-host', '');
    return ChildSlotRenderObject(host, source!);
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
