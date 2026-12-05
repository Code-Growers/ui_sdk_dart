import 'package:universal_web/web.dart' as web;

/// Focuses [el] and, when the test page lacks focus, as Firefox's headless
/// runner does, sends the focus events the browser then leaves out.
void focusOn(web.HTMLElement el) {
  final before = web.document.activeElement;
  el.focus();
  if (web.document.hasFocus() || identical(before, el)) return;
  if (before != null && !identical(before, web.document.body)) {
    before.dispatchEvent(
      web.FocusEvent('blur', web.FocusEventInit(relatedTarget: el)),
    );
    before.dispatchEvent(
      web.FocusEvent(
        'focusout',
        web.FocusEventInit(bubbles: true, relatedTarget: el),
      ),
    );
  }
  el.dispatchEvent(
    web.FocusEvent('focus', web.FocusEventInit(relatedTarget: before)),
  );
  el.dispatchEvent(
    web.FocusEvent(
      'focusin',
      web.FocusEventInit(bubbles: true, relatedTarget: before),
    ),
  );
}

/// Blurs [el] and, when the test page lacks focus, sends the blur events.
void blurFrom(web.HTMLElement el, [web.HTMLElement? next]) {
  final had = identical(web.document.activeElement, el);
  if (next != null) {
    next.focus();
  } else {
    el.blur();
  }
  if (web.document.hasFocus() || !had) return;
  el.dispatchEvent(
    web.FocusEvent('blur', web.FocusEventInit(relatedTarget: next)),
  );
  el.dispatchEvent(
    web.FocusEvent(
      'focusout',
      web.FocusEventInit(bubbles: true, relatedTarget: next),
    ),
  );
  if (next != null) {
    next.dispatchEvent(
      web.FocusEvent('focus', web.FocusEventInit(relatedTarget: el)),
    );
    next.dispatchEvent(
      web.FocusEvent(
        'focusin',
        web.FocusEventInit(bubbles: true, relatedTarget: el),
      ),
    );
  }
}
