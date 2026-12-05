import 'package:universal_web/web.dart' as web;

void ensureHiddenPartsStyle(web.Element? element) {
  if (element == null) return;
  _installStyle(element, 'data-ui-sdk-hidden', '''
@layer ui-sdk {
  :where([data-slot][hidden]:not([hidden="until-found"])) { display: none !important }
}
''');
}

void ensureMirrorStyle(web.Element element) {
  _installStyle(element, 'data-ui-sdk-mirror', '''
@layer ui-sdk {
  :where([data-mirror][aria-hidden]) { display: inline-block }
  :where([data-mirror][aria-hidden]:dir(rtl)) { scale: -1 1 }
}
''');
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
  if (tree.nodeType == 11) {
    final fragment = tree as web.DocumentFragment;
    if (fragment.querySelector('style[$marker]') != null) return;
    container = fragment;
  } else {
    final head = doc.head;
    if (head == null || head.querySelector('style[$marker]') != null) return;
    container = head;
  }
  final style = doc.createElement('style') as web.HTMLStyleElement;
  final nonceProvider =
      doc.querySelector('script[nonce], style[nonce]') as web.HTMLElement?;
  if (nonceProvider != null) style.nonce = nonceProvider.nonce;
  style.setAttribute(marker, '');
  style.textContent = css;
  container.appendChild(style);
}
