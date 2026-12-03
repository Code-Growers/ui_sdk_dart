import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_tree.dart';

typedef _Caret = ({web.Range range, bool backward});

/// Focus and selection in the editor or control that invoked a popup.
class PopupFocusOrigin {
  PopupFocusOrigin._(this.element, this._caret);
  final web.HTMLElement element;
  final _Caret? _caret;

  static PopupFocusOrigin? capture({bool shortcut = false}) {
    final active = deepFocusedElement(web.document.activeElement);
    if (active == null ||
        active == web.document.body ||
        !active.isA<web.HTMLElement>())
      return null;
    if (shortcut &&
        composedClosest(active, 'dialog,[popover],[data-slot=menu-content]') !=
            null)
      return null;
    final el = active as web.HTMLElement;
    return PopupFocusOrigin._(el, _selection(el));
  }

  static _Caret? _selection(web.HTMLElement el) {
    if (!el.isContentEditable) return null;
    final selection = el.ownerDocument!.getSelection();
    if (selection == null ||
        selection.rangeCount == 0 ||
        !el.contains(selection.anchorNode) ||
        !el.contains(selection.focusNode))
      return null;
    final range = selection.getRangeAt(0).cloneRange();
    return (
      range: range,
      backward:
          !range.collapsed &&
          selection.anchorNode == range.endContainer &&
          selection.anchorOffset == range.endOffset,
    );
  }

  static void restore({
    web.HTMLElement? chosen,
    PopupFocusOrigin? origin,
    web.HTMLElement? trigger,
  }) {
    for (final el in {chosen, origin?.element, trigger}.nonNulls) {
      if (!el.isConnected) continue;
      // Preserve a selection the app set while the popup was open.
      final saved = el == origin?.element
          ? _selection(el) ?? origin?._caret
          : null;
      el.focus(web.FocusOptions(preventScroll: true));
      final doc = el.ownerDocument!;
      if (deepFocusedElement(doc.activeElement) != el &&
          doc.activeElement != el)
        continue;
      if (saved != null &&
          el.contains(saved.range.startContainer) &&
          el.contains(saved.range.endContainer)) {
        final r = saved.range;
        if (saved.backward) {
          doc.getSelection()?.setBaseAndExtent(
            r.endContainer,
            r.endOffset,
            r.startContainer,
            r.startOffset,
          );
        } else {
          doc.getSelection()?.setBaseAndExtent(
            r.startContainer,
            r.startOffset,
            r.endContainer,
            r.endOffset,
          );
        }
      }
      return;
    }
  }
}
