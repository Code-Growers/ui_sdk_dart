import 'dart:async';

import 'package:ui_sdk_core/ui_sdk_core.dart' show PanelOpening;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'findable.dart';
import 'presence.dart';

/// Connects a DOM panel to its owner's visibility, measurements and lifecycle.
class PanelBinding {
  const PanelBinding({
    required this.size,
    required this.isOpen,
    required this.isExiting,
    required this.isFindable,
    required this.opening,
    required this.reveal,
    required this.trigger,
    required this.subscribe,
    required this.settled,
    required this.exited,
  });
  final void Function(web.HTMLElement element, String height, String width)
  size;
  final bool Function() isOpen, isExiting, isFindable;
  final PanelOpening Function() opening;
  final void Function(web.Event event) reveal;
  final web.HTMLElement? Function() trigger;
  final void Function() Function(void Function() listener) subscribe;
  final void Function(bool open) settled;
  final void Function() exited;
}

/// Measures entrance and exit motion, returns focus from a closing panel and
/// lets page search reveal its content. Call the returned function on unmount.
void Function() bindPanel(web.HTMLElement element, PanelBinding panel) {
  final view = element.ownerDocument?.defaultView ?? web.window;
  bool openedHidden = false;
  void restoreHidden() {
    if (openedHidden &&
        !panel.isOpen() &&
        !panel.isExiting() &&
        !element.hasAttribute('hidden')) {
      element.setAttribute('hidden', panel.isFindable() ? 'until-found' : '');
    }
  }

  final findable = bindFindable(
    element,
    shown: () => panel.isOpen() || panel.isExiting(),
    findable: panel.isFindable,
    reveal: panel.reveal,
  );
  void Function()? stop;
  var revision = 0;
  bool active = true;
  void halt() {
    revision++;
    final previous = stop;
    stop = null;
    previous?.call();
  }

  void size(String height, [String? width]) =>
      panel.size(element, height, width ?? height);

  void open() {
    openedHidden = false;
    final how = panel.opening();
    switch (how) {
      case PanelOpening.mount:
        final frame = view.requestAnimationFrame(
          ((num _) => finishOpeningMotion(element)).toJS,
        );
        stop = () => view.cancelAnimationFrame(frame);
        size('auto');
      case PanelOpening.instant:
        finishOpeningMotion(element);
        size('auto');
        panel.settled(true);
      case PanelOpening.animate:
        openedHidden = element.hasAttribute('hidden');
        element.removeAttribute('hidden');
        element.removeAttribute('data-closed');
        element.setAttribute('data-open', '');
        stop = animateIn(element, () {
          stop = null;
          size('auto');
          panel.settled(true);
        }, openedHidden);
        size('${element.scrollHeight}px', '${element.scrollWidth}px');
    }
  }

  void close() {
    final current = revision;
    if (element.matches(':focus-within') ||
        element.contains(element.ownerDocument?.activeElement)) {
      panel.trigger()?.focus(web.FocusOptions(preventScroll: true));
    }
    if (revision != current) return;
    if (!panel.isExiting()) {
      size('0px');
      restoreHidden();
      panel.settled(false);
      return;
    }
    element.removeAttribute('data-open');
    element.setAttribute('data-closed', '');
    bool completed = false;
    void leave() {
      final css = view.getComputedStyle(element);
      size(css.height, css.width);
      // Commit the starting dimensions before applying the exit style.
      element.offsetHeight;
      final cancel = animateOut(element, () {
        completed = true;
        size('0px');
        panel.exited();
        restoreHidden();
        panel.settled(false);
      });
      // A synchronous completion can reopen or unbind the panel.
      if (revision == current) {
        stop = cancel;
      } else {
        cancel();
      }
    }

    leave();
    if (completed || revision != current) return;
    final content = (element.scrollHeight, element.scrollWidth);
    scheduleMicrotask(() {
      if (revision != current ||
          completed ||
          content == (element.scrollHeight, element.scrollWidth)) {
        return;
      }
      stop?.call();
      size('auto');
      leave();
    });
  }

  var lastOpen = panel.isOpen();
  final unsubscribe = panel.subscribe(() {
    if (!active) return;
    findable.check();
    final next = panel.isOpen();
    if (lastOpen == next) return;
    lastOpen = next;
    halt();
    if (next) {
      open();
    } else {
      close();
    }
  });
  if (lastOpen) {
    open();
  } else {
    size('0px');
  }
  return () {
    if (!active) return;
    active = false;
    unsubscribe();
    findable();
    halt();
  };
}
