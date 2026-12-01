import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

web.Element? elementInTree(web.Node node, String id) {
  final tree = node.getRootNode();
  return switch (tree.nodeType) {
    9 => (tree as web.Document).getElementById(id),
    11 => (tree as web.DocumentFragment).getElementById(id),
    _ => null,
  };
}

bool hasTreeFocus(web.Element element) {
  final root = element.getRootNode();
  return switch (root.nodeType) {
    9 => (root as web.Document).activeElement == element,
    _ =>
      root.isA<web.ShadowRoot>() &&
          (root as web.ShadowRoot).activeElement == element,
  };
}

web.Element? composedClosest(web.Element element, String selector) {
  for (
    web.Element? current = element;
    current != null;
    current =
        current.assignedSlot ?? current.parentElement ?? _shadowHost(current)
  ) {
    if (current.matches(selector)) return current;
  }
  return null;
}

web.Element? _shadowHost(web.Node node) {
  final root = node.getRootNode();
  return root.isA<web.ShadowRoot>() ? (root as web.ShadowRoot).host : null;
}
