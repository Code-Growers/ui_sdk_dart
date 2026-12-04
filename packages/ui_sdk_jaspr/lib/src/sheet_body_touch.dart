import 'dart:math' as math;

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_tree.dart' show composedClosest, composedParent;

enum _Phase { pending, nativeScroll, dragging }

/// Transfers a touch between a pointer-driven sheet and its nested scroll area.
class SheetBodyTouch {
  SheetBodyTouch(this.sheet, this.controller) {
    final active = web.AddEventListenerOptions(passive: false, capture: true);
    sheet.addEventListener('touchstart', start, active);
    sheet.addEventListener('touchmove', move, active);
    sheet.addEventListener('touchend', end, active);
    sheet.addEventListener('touchcancel', end, active);
  }
  final web.HTMLElement sheet;
  final DrawerController controller;
  late final start = _start.toJS, move = _move.toJS, end = _end.toJS;
  late final velocity = PointerVelocity(
    horizon: controller.physics.velocityHorizon,
  );
  late DrawerSide side;
  late bool rtl;
  late double origin, crossOrigin, last;
  int? finger;
  _Phase phase = _Phase.pending;
  web.HTMLElement? area;
  bool forwarding = false;
  int? frame;
  (String, String)? savedBounce;
  bool get vertical => controller.vertical;
  int get direction =>
      side == DrawerSide.bottom || side == DrawerSide.right ? 1 : -1;
  double along(web.Touch t) => vertical ? t.clientY : t.clientX;
  double across(web.Touch t) => vertical ? t.clientX : t.clientY;
  double get largest => controller.resolve(controller.ordered.last);

  web.HTMLElement? scrollArea(web.Element target) {
    for (web.Element? el = target; el != null; el = composedParent(el)) {
      if (el.isA<web.HTMLElement>() &&
          (vertical
                  ? el.scrollHeight - el.clientHeight
                  : el.scrollWidth - el.clientWidth) >
              1) {
        final css = web.window.getComputedStyle(el);
        final overflow = vertical ? css.overflowY : css.overflowX;
        if (overflow == 'scroll' || overflow == 'auto')
          return el as web.HTMLElement;
      }
      if (el == sheet) break;
    }
    return null;
  }

  String get overscrollAxis =>
      vertical ? 'overscroll-behavior-y' : 'overscroll-behavior-x';

  double get maxScroll => vertical
      ? (area!.scrollHeight - area!.clientHeight).toDouble()
      : (area!.scrollWidth - area!.clientWidth).toDouble();
  double get position {
    final el = area!;
    if (vertical)
      return side == DrawerSide.bottom
          ? el.scrollTop
          : maxScroll - el.scrollTop;
    final left = el.scrollLeft.abs();
    final fromLeft = web.window.getComputedStyle(el).direction == 'rtl'
        ? maxScroll - left
        : left;
    return side == DrawerSide.right ? fromLeft : maxScroll - fromLeft;
  }

  void scrollBy(double delta) {
    if (vertical) {
      area!.scrollTop += direction * delta;
    } else {
      final physical = direction * delta;
      area!.scrollLeft += web.window.getComputedStyle(area!).direction == 'rtl'
          ? -physical
          : physical;
    }
  }

  void _start(web.TouchEvent e) {
    stopCoast();
    if (finger != null ||
        e.touches.length != 1 ||
        !controller.isOpen ||
        controller.dragging)
      return;
    final target = e.composedPath().toDart.firstOrNull;
    if (target == null || !target.isA<web.Element>()) return;
    final el = target as web.Element;
    if (composedClosest(el, 'dialog,[popover]') != sheet ||
        composedClosest(
              el,
              'input,textarea,select,[contenteditable]:not([contenteditable=false]),[data-drawer-no-drag],[data-slot=drawer-handle]',
            ) !=
            null)
      return;
    final t = e.changedTouches.item(0);
    if (t == null) return;
    rtl = web.window.getComputedStyle(sheet).direction == 'rtl';
    side = controller.physical(rtl);
    area = scrollArea(el);
    origin = last = along(t);
    crossOrigin = across(t);
    velocity.reset();
    velocity.add(e.timeStamp, origin);
    phase = _Phase.pending;
    finger = t.identifier;
    forwarding = false;
    if (controller.motion != null) {
      final bounds = sheet.getBoundingClientRect();
      final shown = vertical ? bounds.height : bounds.width;
      if ((shown - controller.extent).abs() > .5) {
        controller.startDrag(visibleExtent: shown);
        phase = _Phase.dragging;
      }
    }
  }

  web.Touch? changed(web.TouchEvent e) {
    if (finger == null) return null;
    for (var i = 0; i < e.changedTouches.length; i++) {
      final t = e.changedTouches.item(i);
      if (t?.identifier == finger) return t;
    }
    return null;
  }

  void _move(web.TouchEvent e) {
    final t = changed(e);
    if (t == null) return;
    final at = along(t), travel = at - origin;
    final cross = (across(t) - crossOrigin).abs();
    velocity.add(e.timeStamp, at);
    if (phase == _Phase.pending) {
      final slop = controller.physics.touchSlop;
      if (cross > travel.abs()) {
        if (cross >= slop) finger = null;
        return;
      }
      final expanding = travel * direction < 0;
      final owns =
          area == null ||
          (expanding
              ? controller.expandOnScroll && controller.extent < largest - .5
              : position <= .5);
      if (owns && e.cancelable) e.preventDefault();
      if (travel.abs() < slop) return;
      if (!owns) {
        phase = _Phase.nativeScroll;
        last = at;
        return;
      }
      phase = _Phase.dragging;
      controller.startDrag();
      last = origin + travel.sign * slop;
    }
    final delta = (last - at) * direction;
    last = at;
    if (phase == _Phase.nativeScroll) {
      if (delta >= 0 || position > .5) return;
      phase = _Phase.dragging;
      controller.startDrag();
      if (e.cancelable) {
        e.preventDefault();
      } else {
        final style = area!.style;
        savedBounce = (
          style.getPropertyValue(overscrollAxis),
          style.getPropertyPriority(overscrollAxis),
        );
        style.setProperty(overscrollAxis, 'none', 'important');
      }
      return;
    }
    if (e.cancelable) e.preventDefault();
    if (area != null) {
      if (forwarding &&
          (delta > 0 ? position < maxScroll - 1 : position > .5)) {
        scrollBy(delta);
        return;
      }
      final available = largest - controller.extent;
      if (available >= 0 && delta > available && position < maxScroll - 1) {
        controller.dragBy(-direction * available, rtl: rtl);
        scrollBy(delta - available);
        forwarding = true;
        return;
      }
    }
    forwarding = false;
    controller.dragBy(-direction * delta, rtl: rtl);
  }

  void _end(web.TouchEvent e) {
    if (changed(e) == null) return;
    final cancelled = e.type == 'touchcancel';
    final speed = cancelled ? 0.0 : velocity.velocity(e.timeStamp);
    finish(cancelled, speed);
    if (forwarding && !cancelled && controller.isOpen && area != null)
      coast(-direction * speed);
  }

  void finish(bool cancelled, double speed) {
    finger = null;
    if (savedBounce case final saved?) {
      final style = area!.style;
      if (style.getPropertyValue(overscrollAxis) == 'none' &&
          style.getPropertyPriority(overscrollAxis) == 'important') {
        style.setProperty(overscrollAxis, saved.$1, saved.$2);
      }
      savedBounce = null;
    }
    if (phase == _Phase.dragging) {
      phase = _Phase.pending;
      controller.endDrag(
        cancel: cancelled,
        velocity: forwarding ? 0 : speed,
        rtl: rtl,
      );
    }
  }

  void coast(double speed) {
    const rate = .998;
    if (speed.abs() < .01) return;
    final start = web.window.performance.now();
    double previous = 0;
    late JSFunction tick;
    tick = ((double now) {
      frame = null;
      final decay = math.pow(rate, math.max(0, now - start));
      final distance = speed * (decay - 1) / math.log(rate);
      scrollBy(distance - previous);
      previous = distance;
      if ((speed * decay).abs() >= .01 &&
          (speed > 0 ? position < maxScroll - 1 : position > .5)) {
        frame = web.window.requestAnimationFrame(tick);
      }
    }).toJS;
    frame = web.window.requestAnimationFrame(tick);
  }

  void stopCoast() {
    if (frame case final id?) web.window.cancelAnimationFrame(id);
    frame = null;
  }

  void dispose() {
    stopCoast();
    if (finger != null) finish(true, 0);
    sheet.removeEventListener('touchstart', start, true.toJS);
    sheet.removeEventListener('touchmove', move, true.toJS);
    sheet.removeEventListener('touchend', end, true.toJS);
    sheet.removeEventListener('touchcancel', end, true.toJS);
  }
}
