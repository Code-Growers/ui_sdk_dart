import 'package:universal_web/web.dart' as web;

import 'layer_styles.dart';

void ensureHiddenPartsStyle(web.Element? element) {
  if (element == null) return;
  _installStyle(element, 'data-ui-sdk-hidden', hiddenPartsRule);
}

void ensureToastProgressStyle(web.Element element) {
  _installStyle(element, 'data-ui-sdk-toast-progress', '''
@layer ui-sdk {
  :where([data-slot="toast-progress"]) {
    pointer-events: none;
    transform-origin: left center;
    transform: scaleX(var(--toast-fraction));
  }
  :where([data-slot="toast-progress"]:dir(rtl)) { transform-origin: right center }
  :where([data-slot="toast-progress"]:not([data-paused])) {
    animation: ui-sdk-toast-countdown var(--toast-remaining) linear forwards;
  }
  @keyframes ui-sdk-toast-countdown { to { transform: scaleX(0) } }
}
''');
}

void ensureMirrorStyle(web.Element element) {
  _installStyle(element, 'data-ui-sdk-mirror', mirrorRule);
}

void ensureSliderEdgeStyle(web.Element element) {
  _installStyle(element, 'data-ui-sdk-slider-edge', '''
@layer ui-sdk {
  :where([data-slot="slider-thumb"]:dir(rtl)) { --slider-thumb-sign: 1 }
}
''');
}

void ensureDrawerDragStyle(web.Element element) {
  _installStyle(element, 'data-ui-sdk-drawer-drag', """
[data-sheet-pointer-drag] { user-select: none !important }
""");
}

void ensureScrollGuardStyle(web.Element element) {
  _installStyle(element, 'data-ui-sdk-scroll-guard', '''
@layer ui-sdk {
  [data-scroll-guard], [data-scroll-guard] * { overscroll-behavior: contain }
}
''');
}

void ensureBackdropStyle(web.Element element) {
  _installStyle(element, 'data-ui-sdk-backdrop-reset', r'''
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
''');
}

/// Undoes the browser's own `[popover]` styles on popover, hover card and
/// tooltip content, so an arrow outside the box isn't clipped by its
/// `overflow: auto`, as upstream's popover reset.
void ensurePopoverResetStyle(web.Element element) {
  _installStyle(element, 'data-ui-sdk-popover-reset', r'''
@layer ui-sdk {
  :where([data-slot="popover-content"][popover], [data-slot="hover-card-content"][popover], [data-slot="tooltip-content"][popover]) {
    inset: auto;
    width: auto;
    height: auto;
    max-width: none;
    max-height: none;
    margin: 0;
    padding: 0;
    border: 0;
    overflow: visible;
    color: inherit;
    background: none;
  }
}
''');
}

void _installStyle(web.Element element, String marker, String css) {
  final tree = element.getRootNode();
  final doc = element.ownerDocument;
  if (doc == null) return;
  final web.Node container;
  final web.Element? existing;
  if (tree.nodeType == 11) {
    final fragment = tree as web.DocumentFragment;
    existing = fragment.querySelector('style[$marker]');
    container = fragment;
  } else {
    final head = doc.head;
    if (head == null) return;
    existing = head.querySelector('style[$marker]');
    container = head;
  }
  final nonceProvider =
      (doc.head?.querySelector('meta[property="csp-nonce"]') ??
              doc.querySelector('script[nonce], style[nonce]'))
          as web.HTMLElement?;
  final nonce = nonceProvider?.nonce ?? '';
  final previous = existing as web.HTMLStyleElement?;
  if (previous != null && (nonce.isEmpty || previous.nonce == nonce)) return;
  final style = doc.createElement('style') as web.HTMLStyleElement;
  if (nonce.isNotEmpty) style.nonce = nonce;
  style.setAttribute(marker, '');
  style.textContent = css;
  if (previous != null) {
    previous.replaceWith(style);
  } else {
    container.appendChild(style);
  }
}
