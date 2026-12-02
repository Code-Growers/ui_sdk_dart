import 'package:ui_sdk_core/ui_sdk_core.dart'
    show ChangeSource, withChangeSource;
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

web.Element? composedParent(web.Element node) =>
    node.assignedSlot ?? node.parentElement ?? _shadowHost(node);

web.Element? composedClosest(web.Element element, String selector) {
  for (
    web.Element? current = element;
    current != null;
    current = composedParent(current)
  ) {
    if (current.matches(selector)) return current;
  }
  return null;
}

web.Element? _shadowHost(web.Node node) {
  final root = node.getRootNode();
  return root.isA<web.ShadowRoot>() ? (root as web.ShadowRoot).host : null;
}

@JS('Intl.getCanonicalLocales')
external JSArray<JSString> _canonicalLocales(String tag);

String? pageLocale(web.Element root) {
  String? normalize(String? tag) {
    if (tag == null || tag.isEmpty) return null;
    try {
      final clean = tag.split(RegExp('[.@]')).first.replaceAll('_', '-');
      return _canonicalLocales(clean).toDart.firstOrNull?.toDart;
    } catch (_) {
      return null;
    }
  }

  final navigator = web.window.navigator;
  return normalize(composedClosest(root, '[lang]')?.getAttribute('lang')) ??
      normalize(
        navigator.languages.toDart.firstOrNull?.toDart ?? navigator.language,
      );
}

bool canUsePopupTrigger(web.Element? node) =>
    node != null &&
    node.isConnected &&
    !node.matches(':disabled') &&
    composedClosest(node, '[aria-disabled=true], [inert], [hidden]') == null &&
    node.getClientRects().length != 0 &&
    web.window.getComputedStyle(node).visibility == 'visible';

const agentOpenPopupEvent = 'ui-sdk-agent-open-popup';

web.Event? _agentPopupEvent;

void dispatchAgentPopupOpen(web.Element? trigger) {
  if (trigger == null) return;
  final previous = _agentPopupEvent;
  final event = web.Event(agentOpenPopupEvent);
  _agentPopupEvent = event;
  try {
    trigger.dispatchEvent(event);
  } finally {
    _agentPopupEvent = previous;
  }
}

void handleAgentPopupOpen(web.Event event, void Function() open) {
  if (event != _agentPopupEvent ||
      !canUsePopupTrigger(event.currentTarget as web.Element?))
    return;
  // DOM listeners run in the renderer's zone, so restore the agent source.
  withChangeSource(ChangeSource.agent, open);
}

web.NodeList popupTriggers(String attribute, String owner) =>
    web.document.querySelectorAll('[$attribute="${web.CSS.escape(owner)}"]');

web.Element? availablePopupTrigger(web.NodeList triggers) {
  for (var index = 0; index < triggers.length; index++) {
    final trigger = triggers.item(index) as web.Element;
    if (canUsePopupTrigger(trigger)) return trigger;
  }
  return null;
}
