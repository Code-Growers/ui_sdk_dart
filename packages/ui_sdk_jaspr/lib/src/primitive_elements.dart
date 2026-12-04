part of 'primitive.dart';

typedef BoundDomPart = ({
  web.HTMLElement el,
  String key,
  Map<String, Object?> props,
});
final _elementReaders = Expando<List<BoundDomPart> Function(String)>();

/// Returns the connected elements of one slot in document order. The returned
/// keys and props belong to this primitive, including parts rendered in portals.
List<BoundDomPart> elements<O, S>(
  PrimitiveContext<O, S> context,
  String slot,
) => _elementReaders[context]?.call(slot) ?? const [];

extension<O, S, A, P> on _PrimitiveState<O, S, A, P> {
  void _bindAccordion(AccordionApi api) {
    final owner = instance.context;
    void focus(String key) {
      for (final entry in elements(owner, 'trigger')) {
        if (entry.key == key) {
          entry.el.focus();
          return;
        }
      }
    }

    void focusFirst() => elements(owner, 'trigger').firstOrNull?.el.focus();
    var controller = api.controller;
    api.renderedChoices = () => observedAccordionTriggers(
      controller,
      elements(owner, 'trigger').map(
        (part) => (
          key: part.key,
          el: part.el,
          disabled: part.props['disabled'] == true || api.disabled,
        ),
      ),
    );
    var order = <String>[];
    late final web.MutationObserver observer;
    var notifyPending = false;
    void sync() {
      if (!owner.mounted) return;
      final entries = elements(owner, 'item');
      final next = entries.map((entry) => entry.key).toList();
      // Watch moves of items and their containers, including portal ancestors.
      final parents = <web.Node>{};
      void watchParents(web.Node? node) {
        while (node != null && parents.add(node)) {
          node =
              node.parentNode ??
              (node.isA<web.ShadowRoot>()
                  ? (node as web.ShadowRoot).host
                  : null);
        }
      }

      final root = (context as Element).slot.target?.renderObject.node;
      final boundRoot =
          elements(owner, 'root').firstOrNull?.el ??
          (root != null && root.isA<web.Element>()
              ? root as web.Element
              : null);
      final fieldsets = boundRoot == null
          ? <web.Element>{}
          : ancestorFieldsets(boundRoot).toSet();
      if (boundRoot != null) watchParents(boundRoot.parentNode);
      watchParents(root);
      for (final entry in entries) {
        watchParents(entry.el.parentNode);
      }
      observer.disconnect();
      for (final parent in parents) {
        final options = web.MutationObserverInit(
          childList: true,
          subtree: parent == root,
        );
        if (fieldsets.contains(parent)) {
          options.attributeFilter = ['disabled'.toJS].toJS;
        }
        observer.observe(parent, options);
      }
      api.setFormDisabled(
        boundRoot != null && disabledByFieldset(boundRoot, fieldsets),
      );
      if (next.length == order.length &&
          next.indexed.every((entry) => order[entry.$1] == entry.$2))
        return;
      order = next;
      if (notifyPending) return;
      notifyPending = true;
      scheduleMicrotask(() {
        notifyPending = false;
        if (owner.mounted) owner.notifyListeners();
      });
    }

    observer = web.MutationObserver(sync.toJS);
    syncRenderedOrder = sync;
    void attach() => controller.addFocusHandler(
      focus,
      focusFirst: focusFirst,
      itemOrder: () => order,
    );
    attach();
    owner.onOptions((_) {
      if (identical(controller, api.controller)) return;
      controller.removeFocusHandler(focus);
      controller = api.controller;
      attach();
    });
    owner.onDispose(() {
      observer.disconnect();
      controller.removeFocusHandler(focus);
    });
  }

  List<BoundDomPart> _elements(String slot) {
    final found = <web.HTMLElement, BoundDomPart>{};
    void add(Element element, Map<String, Object?> props) {
      final node = element.slot.target?.renderObject.node;
      if (node == null || !node.isConnected || !node.isA<web.HTMLElement>())
        return;
      final el = node as web.HTMLElement;
      found[el] = (
        el: el,
        key: (props['id'] ?? props['value'] ?? '').toString(),
        props: props,
      );
    }

    bool collect(
      Element element,
      Map<String, Object?> ancestors,
      String? authoredSlot,
      Map<String, Object?>? authoredProps,
    ) {
      final child = element.component;
      if (child is SdkPrimitive) return false;
      final schemaPart =
          child is SdkPrimitivePart && element is StatefulElement;
      if (schemaPart) {
        final state = element.state as _PrimitivePartState;
        if (state.renderedProps case final resolved?) {
          authoredSlot = child.slot;
          authoredProps = resolved.own;
          ancestors = {...ancestors, child.slot: resolved.inherited};
        }
      }
      var hasBinding = false;
      if (child is SdkDomPart) {
        final declared =
            instance.definition.schema?.slots.containsKey(child.slot) ?? false;
        final authored = child.slot == authoredSlot ? authoredProps : null;
        final resolved = declared
            ? instance.resolvePart(
                child.slot,
                child.attributes,
                authored ?? const {},
                ancestors,
              )
            : null;
        if (resolved != null)
          ancestors = {...ancestors, child.slot: resolved.inherited};
        if (child.slot == slot) {
          add(element, resolved?.own ?? authored ?? const {});
          hasBinding = true;
        }
        if (child.slot == authoredSlot) {
          authoredSlot = null;
          authoredProps = null;
        }
      }
      element.visitChildElements((descendant) {
        if (collect(descendant, ancestors, authoredSlot, authoredProps))
          hasBinding = true;
      });
      if (schemaPart && child.slot == slot) {
        // An explicit DOM binding may be rendered in a portal. Its local
        // placeholder is not a second element of the same authored part.
        if (!hasBinding && authoredProps != null) add(element, authoredProps);
        return true;
      }
      return hasBinding;
    }

    context.visitChildElements(
      (element) => collect(element, const {}, null, null),
    );
    return _inDocumentOrder(found);
  }
}

List<BoundDomPart> _inDocumentOrder(Map<web.HTMLElement, BoundDomPart> found) {
  final entries = found.values.toList();
  if (entries.length < 2) return entries;
  bool contiguous = true;
  for (var index = 1; index < entries.length; index++) {
    if (entries[index - 1].el.nextElementSibling != entries[index].el) {
      contiguous = false;
      break;
    }
  }
  if (contiguous) return entries;
  var parent = entries.first.el.parentNode;
  if (parent != null &&
      entries.every((entry) => entry.el.parentNode == parent)) {
    final ordered = <BoundDomPart>[];
    var budget = entries.length * 32;
    for (
      var node = parent.firstChild;
      node != null && budget-- > 0;
      node = node.nextSibling
    ) {
      final match = found[node];
      if (match != null) ordered.add(match);
      if (ordered.length == entries.length) return ordered;
    }
  } else if (entries.length >= 16) {
    // Limit the walk for sparse collections in a much larger document.
    while (parent != null &&
        !entries.every((entry) => parent!.contains(entry.el))) {
      parent = parent.parentNode;
    }
    if (parent != null) {
      final ordered = <BoundDomPart>[];
      const showElements = 1;
      final walker = entries.first.el.ownerDocument!.createTreeWalker(
        parent,
        showElements,
      );
      var budget = entries.length * 32;
      for (
        web.Node? node = parent;
        node != null && budget-- > 0;
        node = walker.nextNode()
      ) {
        final match = found[node];
        if (match != null) ordered.add(match);
        if (ordered.length == entries.length) return ordered;
      }
    }
  }
  final positions = {
    for (final entry in entries) entry.el: DomObservationPosition.of(entry.el)!,
  };
  entries.sort((a, b) => positions[a.el]!.compareTo(positions[b.el]!));
  return entries;
}
