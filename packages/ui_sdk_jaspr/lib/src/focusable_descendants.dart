import 'dialog_layer.dart';

import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Tracks whether a viewport contains a descendant in the keyboard tab order.
class FocusableDescendants {
  FocusableDescendants(this.onChange);
  final void Function() onChange;
  bool get hasTabStop => _child != null;

  /// A modal blocks the descendants and the viewport's own implicit tab stop.
  bool get blockedByModal => _blockedByModal;
  bool _blockedByModal = false;

  web.MutationObserver? _observer;
  web.HTMLElement? _child;
  static const focusables =
      'a[href],button,input:not([type=hidden]),select,textarea,iframe,summary,'
      '[contenteditable]:not([contenteditable=false]),[tabindex]';

  bool takesFocus(web.HTMLElement node, web.HTMLElement root) {
    final inert = node.closest('[inert]');
    return node.tabIndex >= 0 &&
        !node.matches(':disabled') &&
        (inert == root ||
            !root.contains(inert) ||
            inert != null && DialogLayer.ownsInert(inert));
  }

  web.HTMLElement? findFocusable(web.Element subtree, web.HTMLElement root) {
    if (subtree != root &&
        subtree.isA<web.HTMLElement>() &&
        subtree.matches(focusables) &&
        takesFocus(subtree as web.HTMLElement, root)) {
      return subtree;
    }
    final nodes = subtree.querySelectorAll(focusables);
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes.item(i);
      if (node != null &&
          node.isA<web.HTMLElement>() &&
          takesFocus(node as web.HTMLElement, root)) {
        return node;
      }
    }
    return null;
  }

  void updateFocusable(web.HTMLElement? next) {
    final inert = next?.closest('[inert]');
    final blocked = inert != null && DialogLayer.ownsInert(inert);
    final changed =
        (next == null) != (_child == null) || blocked != _blockedByModal;
    _child = next;
    _blockedByModal = blocked;
    if (changed) onChange();
  }

  void watch(web.HTMLElement root) {
    _observer?.disconnect();
    updateFocusable(findFocusable(root, root));
    _observer =
        web.MutationObserver(
          ((JSArray<web.MutationRecord> records) {
            final child = _child;
            if (child != null) {
              if (!root.contains(child) ||
                  !child.matches(focusables) ||
                  !takesFocus(child, root)) {
                updateFocusable(findFocusable(root, root));
              } else {
                updateFocusable(child);
              }
              return;
            }
            // Check just the new subtrees while streaming content into an empty log.
            for (final record in records.toDart) {
              if (record.type == 'attributes' &&
                  record.target != root &&
                  root.contains(record.target)) {
                final next = findFocusable(record.target as web.Element, root);
                if (next != null) {
                  updateFocusable(next);
                  return;
                }
              }
              for (var i = 0; i < record.addedNodes.length; i++) {
                final node = record.addedNodes.item(i);
                if (node == null ||
                    !node.isA<web.Element>() ||
                    !root.contains(node)) {
                  continue;
                }
                final next = findFocusable(node as web.Element, root);
                if (next != null) {
                  updateFocusable(next);
                  return;
                }
              }
            }
          }).toJS,
        )..observe(
          root,
          web.MutationObserverInit(
            subtree: true,
            childList: true,
            attributes: true,
            attributeFilter: [
              'tabindex',
              'disabled',
              'href',
              'contenteditable',
              'inert',
              'type',
            ].map((attr) => attr.toJS).toList().toJS,
          ),
        );
  }

  void stop() {
    _observer?.disconnect();
    _observer = null;
    _child = null;
    _blockedByModal = false;
  }
}
