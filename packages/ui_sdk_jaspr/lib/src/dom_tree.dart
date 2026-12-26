import 'package:ui_sdk_core/ui_sdk_core.dart'
    show ChangeSource, ObservationPosition, withChangeSource;
import 'package:jaspr/jaspr.dart' show kIsWeb;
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

/// The rendered label for keyboard search. Hidden shortcuts do not contribute.
String typeaheadLabel(web.Element? element, String fallback) {
  if (element == null) return fallback;
  String text(web.Node node) {
    if (node.nodeType == 3) return node.textContent ?? '';
    if (!node.isA<web.Element>()) return '';
    final el = node as web.Element;
    if (el.matches('[hidden], [aria-hidden=true]')) return '';
    if (el.firstElementChild == null) return node.textContent ?? '';
    final result = StringBuffer();
    for (
      var child = node.firstChild;
      child != null;
      child = child.nextSibling
    ) {
      result.write(text(child));
    }
    return result.toString();
  }

  final visible = text(element).replaceAll(RegExp(r'\s+'), ' ').trim();
  return visible.isEmpty ? element.getAttribute('aria-label') ?? '' : visible;
}

/// Resolves focus inside open shadow roots, including nested custom editors.
web.Element? deepFocusedElement(web.Element? active) {
  while (active?.shadowRoot?.activeElement != null) {
    active = active!.shadowRoot!.activeElement;
  }
  return active;
}

web.Element? activeElementInTree(web.Node node) {
  final root = node.getRootNode();
  return switch (root.nodeType) {
    9 => (root as web.Document).activeElement,
    _ =>
      root.isA<web.ShadowRoot>()
          ? (root as web.ShadowRoot).activeElement
          : null,
  };
}

bool hasTreeFocus(web.Element element) =>
    activeElementInTree(element) == element;

web.Element? composedParent(web.Element node) =>
    node.assignedSlot ?? node.parentElement ?? _shadowHost(node);

/// Where a portal's host was declared, so what is marked there still covers
/// the content that moved.
final portalSources = Expando<web.Element>();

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

/// Like [composedClosest], on to what is around the place a portal was
/// declared, whose [mark] still covers the content that moved. Only for marks:
/// that place itself is hidden.
web.Element? markedClosest(web.Element element, String mark) {
  for (web.Element? node = element; node != null;) {
    final marked = composedClosest(node, mark);
    if (marked != null) return marked;
    final host = composedClosest(node, '[data-portal-host]');
    node = host == null ? null : portalSources[host];
  }
  return null;
}

bool _dialogMethod(web.HTMLFormElement form, web.Element? submitter) =>
    (submitter?.getAttribute('formmethod') ?? form.getAttribute('method'))
        ?.toLowerCase() ==
    'dialog';

/// Leaves activation of an embedded submit button to its dialog form.
bool isPopupFormSubmitter(web.Event event) {
  final target = event.target;
  if (target == null || !target.isA<web.Element>()) return false;
  final control = composedClosest(target as web.Element, 'button,input');
  if (control == null) return false;
  web.HTMLFormElement? form;
  if (control.isA<web.HTMLButtonElement>()) {
    final button = control as web.HTMLButtonElement;
    if (button.type == 'submit') form = button.form;
  } else {
    final input = control as web.HTMLInputElement;
    if (input.type == 'submit' || input.type == 'image') form = input.form;
  }
  return form != null && _dialogMethod(form, control);
}

/// A form with method="dialog" asks the nearest popup to close. Intercept
/// native submission so a controlled or vetoed close keeps the same surface.
/// Nonempty submitter values are returned when [R] accepts a string.
///
/// A submit a handler on the form prevents leaves the popup open, like a
/// native `<dialog>`. One a handler only stops never reaches the popup, so it
/// is handed to it once the submit has finished, as natively.
void submitPopupForm<R>(web.Event event, void Function(R? value) close) {
  _watchStoppedSubmits();
  final late = _late;
  final target = late?.form ?? event.target;
  if (target == null || !target.isA<web.HTMLFormElement>()) return;
  final form = target as web.HTMLFormElement;
  final submitter = late != null
      ? late.submitter
      : event.isA<web.SubmitEvent>()
      ? (event as web.SubmitEvent).submitter
      : null;
  if (late == null) _seenSubmit = event;
  if (event.defaultPrevented ||
      !_dialogMethod(form, submitter) ||
      composedClosest(form, _popupSelector) != event.currentTarget) {
    return;
  }
  event.preventDefault();
  String? value;
  if (submitter != null && submitter.isA<web.HTMLButtonElement>()) {
    value = (submitter as web.HTMLButtonElement).value;
  } else if (submitter != null && submitter.isA<web.HTMLInputElement>()) {
    value = (submitter as web.HTMLInputElement).value;
  }
  close(value != null && value.isNotEmpty && value is R ? value as R : null);
}

const _popupSelector = 'dialog,[popover],[data-slot=menu-content]';

web.Event? _seenSubmit;
({web.HTMLFormElement form, web.HTMLElement? submitter})? _late;
var _watching = false;

// A submit a handler stops before it reaches its popup. A `<dialog>` closes
// natively with the submitter's value; any other popup hears it here, once
// the submit has finished.
void _watchStoppedSubmits() {
  if (_watching || !kIsWeb) return;
  _watching = true;
  web.document.addEventListener(
    'submit',
    ((web.Event event) {
      final target = event.target;
      if (target == null || !target.isA<web.HTMLFormElement>()) return;
      final form = target as web.HTMLFormElement;
      final submitter = event.isA<web.SubmitEvent>()
          ? (event as web.SubmitEvent).submitter
          : null;
      web.window.setTimeout(
        (() {
          if (identical(_seenSubmit, event) || event.defaultPrevented) return;
          if (!_dialogMethod(form, submitter)) return;
          final popup = composedClosest(form, _popupSelector);
          if (popup == null || popup.isA<web.HTMLDialogElement>()) return;
          final again = web.Event('submit', web.EventInit(cancelable: true));
          _late = (form: form, submitter: submitter);
          try {
            popup.dispatchEvent(again);
          } finally {
            _late = null;
          }
        }).toJS,
        0.toJS,
      );
    }).toJS,
    true.toJS,
  );
}

web.Element? _shadowHost(web.Node node) {
  final root = node.getRootNode();
  return root.isA<web.ShadowRoot>() ? (root as web.ShadowRoot).host : null;
}

@JS('Reflect.has')
external bool hasDomProperty(JSObject target, String property);

@JS('Intl.getCanonicalLocales')
external JSArray<JSString> _canonicalLocales(String tag);

/// A language tag as `Intl` canonicalizes it, with a POSIX tag's encoding and
/// modifier dropped and its underscores read as hyphens. Null for a tag `Intl`
/// rejects, or none.
String? toLocale(String? tag) {
  if (tag == null || tag.isEmpty || !kIsWeb) return null;
  try {
    final clean = tag.split(RegExp('[.@]')).first.replaceAll('_', '-');
    return _canonicalLocales(clean).toDart.firstOrNull?.toDart;
  } catch (_) {
    return null;
  }
}

/// The user's preferred language, or null on the server.
String? userLocale() {
  if (!kIsWeb) return null;
  final navigator = web.window.navigator;
  return toLocale(
    navigator.languages.toDart.firstOrNull?.toDart ?? navigator.language,
  );
}

/// The language of the page around [root], falling back to the user's when
/// the page's is unusable. Null on the server.
String? pageLocale(web.Element root) {
  if (!kIsWeb) return null;
  return toLocale(composedClosest(root, '[lang]')?.getAttribute('lang')) ??
      userLocale();
}

/// Watches the nearest HTML language, including ancestors across shadow roots.
class PageLocaleObserver {
  web.MutationObserver? _observer;
  void bind(web.Element? root, void Function(String?) changed) {
    dispose();
    if (root == null) return;
    void read() => changed(pageLocale(root));
    read();
    final observer = _observer = web.MutationObserver(read.toJS);
    final options = web.MutationObserverInit(
      attributes: true,
      attributeFilter: ['lang'.toJS].toJS,
    );
    for (web.Element? el = root; el != null; el = composedParent(el)) {
      observer.observe(el, options);
    }
  }

  void dispose() {
    _observer?.disconnect();
    _observer = null;
  }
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
      !canUsePopupTrigger(event.currentTarget as web.Element?)) {
    return;
  }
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

/// Orders connected nodes through their shadow hosts as well as within a root.
class DomObservationPosition implements ObservationPosition {
  DomObservationPosition._(web.Node node)
    : tree = node.ownerDocument!,
      path = [node] {
    for (var host = _shadowHost(node); host != null; host = _shadowHost(host)) {
      path.insert(0, host);
    }
  }

  static DomObservationPosition? of(web.Node? node) =>
      node == null || !node.isConnected || node.ownerDocument == null
      ? null
      : DomObservationPosition._(node);

  @override
  final web.Document tree;
  final List<web.Node> path;

  @override
  int compareTo(covariant DomObservationPosition other) {
    for (var i = 0; i < path.length && i < other.path.length; i++) {
      if (path[i] == other.path[i]) continue;
      final order = path[i].compareDocumentPosition(other.path[i]);
      return order & web.Node.DOCUMENT_POSITION_FOLLOWING != 0 ? -1 : 1;
    }
    return path.length.compareTo(other.path.length);
  }
}
