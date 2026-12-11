part of 'carousel.dart';

class _CarouselDrag {
  _CarouselDrag(this.view);
  final _Carousel view;
  late final session = DomDragSession(move: _move, end: _end);
  final velocity = PointerVelocity();
  web.HTMLElement? viewport;
  bool dragging = false;
  bool get pressed => viewport != null;
  double start = 0, cross = 0, origin = 0, overshoot = 0;
  String userSelect = '';
  CarouselController get c => view.c;
  double _axis(web.PointerEvent e) => c.vertical
      ? e.viewportY
      : view.rtl
      ? -e.viewportX
      : e.viewportX;
  double _cross(web.PointerEvent e) => c.vertical ? e.viewportX : e.viewportY;
  double _max(web.HTMLElement v) =>
      (c.vertical ? v.scrollHeight : v.scrollWidth) - view.extent;

  void down(web.PointerEvent e) {
    final target = e.target as web.Element;
    if (pressed ||
        e.pointerType == 'touch' ||
        !c.drag ||
        c.disabled ||
        c.pageCount == 0 ||
        target.closest('[data-slot=carousel-viewport]') != view.viewport ||
        target.closest(
              'input,textarea,select,[contenteditable]:not([contenteditable="false"]),[data-carousel-no-drag]',
            ) !=
            null) {
      return;
    }
    session.start(e, () {
      final v = viewport = view.viewport!;
      start = _axis(e);
      cross = _cross(e);
      final scroll =
          (c.vertical ? v.scrollTop : v.scrollLeft.abs()) + overshoot;
      if (c.rotatesTrack || c.rotatesMeasuredTrack) {
        final existing = view.loopMotion;
        final loop = existing != null && existing.matchesLayout
            ? existing
            : (view.loopMotion = CarouselLoopMotion(c, c.page));
        origin = loop.fromViewport(scroll, view.extent);
      } else {
        origin = scroll;
      }
      velocity
        ..reset()
        ..add(e.timeStamp, -start);
      userSelect = v.style.userSelect;
      v.style.userSelect = 'none';
      if (view.spring.moving) _begin();
      return true;
    });
  }

  void _begin() {
    dragging = true;
    view.cancelSettlement();
    view.stopSpring();
    viewport!.style.scrollSnapType = 'none';
    viewport!.setAttribute('data-dragging', '');
    c.pause(CarouselPause.drag, true);
  }

  bool _move(web.PointerEvent e) {
    final v = viewport!;
    final at = _axis(e), delta = start - at;
    for (final sample in e.coalescedSamples) {
      velocity.add(sample.timeStamp, -_axis(sample));
    }
    velocity.add(e.timeStamp, -at);
    if (!dragging) {
      final across = (_cross(e) - cross).abs();
      if (math.max(delta.abs(), across) < (e.pointerType == 'pen' ? 8 : 4)) {
        return false;
      }
      if (across > delta.abs()) {
        session.cancel();
        return false;
      }
      _begin();
      web.document.getSelection()?.removeAllRanges();
      try {
        capturePointer(v, e.pointerId);
      } catch (_) {
        // Synthetic events do not own an active pointer.
      }
    }
    final wanted = origin + delta;
    if (view.loopMotion != null) {
      view.positionMotion(wanted);
      return true;
    }
    final bounded = wanted.clamp(0.0, _max(v));
    final excess = wanted - bounded;
    stretch(bounded + excess.sign * rubberBand(excess.abs(), view.extent));
    view.position(bounded);
    return true;
  }

  void stretch(double at) {
    final v = view.viewport;
    if (v == null) return;
    final excess = at - at.clamp(0.0, _max(v));
    if (excess == 0 && overshoot == 0) return;
    overshoot = excess;
    final content = v.firstElementChild as web.HTMLElement?;
    if (excess == 0) {
      content?.style.removeProperty('translate');
    } else {
      final pixels = (c.vertical || !view.rtl ? -excess : excess)
          .toStringAsFixed(2);
      content?.style.setProperty(
        'translate',
        c.vertical ? '0 ${pixels}px' : '${pixels}px 0',
      );
    }
  }

  void _end(bool cancelled) {
    final v = viewport;
    if (v == null) return;
    v.style.userSelect = userSelect;
    viewport = null;
    if (!dragging) return;
    dragging = false;
    v.removeAttribute('data-dragging');
    c.pause(CarouselPause.drag, false);
    final at = c.vertical ? v.scrollTop : v.scrollLeft.abs();
    final speed = cancelled
        ? 0.0
        : velocity.velocity(
            session.endEvent?.timeStamp ?? web.window.performance.now(),
          );
    final freeOffset = c.dragFree
        ? (at + projectDistance(speed, .998)).clamp(0.0, _max(v))
        : null;
    final target = c.pageAfterPointerDrag(
      freeOffset ?? at,
      view.extent,
      c.dragFree ? 0 : speed,
      origin: view.loopMotion?.originPage,
    );
    view.freeScroll = true;
    try {
      c.go(target, reason: CarouselReason.drag);
    } finally {
      view.freeScroll = false;
    }
    view.movePage(
      view.pageRevision,
      freeOffset: c.page == target ? freeOffset : null,
      releaseVelocity: speed,
    );
  }

  void dispose() {
    final v = viewport;
    if (v != null) v.style.userSelect = userSelect;
    viewport = null;
    dragging = false;
    if (overshoot != 0) {
      (view.viewport?.firstElementChild as web.HTMLElement?)?.style
          .removeProperty('translate');
      overshoot = 0;
    }
    session.dispose();
  }
}
