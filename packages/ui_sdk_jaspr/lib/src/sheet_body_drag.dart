import 'dart:math' as math;

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'drag_press.dart' show isDragPress;
import 'drag_session.dart';
import 'pointer_position.dart';
import 'part_styles.dart' show ensureDrawerDragStyle;
import 'dom_tree.dart' show composedClosest, composedParent;

enum _Phase { pending, nativeScroll, dragging, offAxis }

/// Handles body drags and scrolling inside a pointer-driven sheet.
class SheetBodyDrag {
  SheetBodyDrag(this.sheet, this.controller) {
    final active = web.AddEventListenerOptions(passive: false, capture: true);
    sheet.addEventListener('pointerdown', pointerDown);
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
  int? finger, pointer;
  bool selectionLocked = false;
  web.PointerEvent? touchPress;
  late final pointerDown = _pointerDown.toJS;
  late final pointerSession = DomDragSession(
    capture: true,
    thresholded: true,
    move: _pointerMove,
    end: _pointerEnd,
  );
  _Phase phase = _Phase.pending;
  web.HTMLElement? area;
  bool forwarding = false;

  /// Whether the press caught the sheet while it settled and the finger is
  /// still within the slop, so a release lets the sheet go on, like a tap on
  /// a button in it.
  bool resume = false;
  int? frame;
  (String, String)? savedBounce;
  bool get vertical => controller.vertical;
  int get direction =>
      side == DrawerSide.bottom || side == DrawerSide.right ? 1 : -1;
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
        if (overflow == 'scroll' || overflow == 'auto') {
          return el as web.HTMLElement;
        }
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
    if (vertical) {
      return side == DrawerSide.bottom
          ? el.scrollTop
          : maxScroll - el.scrollTop;
    }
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

  // A roving item has tabindex="-1", so its role is what marks it a control.
  static const _controls =
      'a[href],button,label,summary,[tabindex]:not([tabindex="-1"]),'
      '[role=button],[role=checkbox],[role=link],[role=menuitem],'
      '[role=menuitemcheckbox],[role=menuitemradio],[role=option],'
      '[role=radio],[role=slider],[role=switch],[role=tab],[role=treeitem]';
  static const _ignored =
      'input,textarea,select,[contenteditable]:not([contenteditable=false]),[data-drawer-no-drag],[data-slot=drawer-handle]';

  web.Element? dragTarget(web.Event e, {bool controls = false}) {
    final target = e.composedPath().toDart.firstOrNull;
    if (target == null || !target.isA<web.Element>()) return null;
    final el = target as web.Element;
    if (composedClosest(el, 'dialog,[popover]') != sheet ||
        composedClosest(el, controls ? '$_ignored,$_controls' : _ignored) !=
            null) {
      return null;
    }
    return el;
  }

  void _pointerDown(web.PointerEvent e) {
    if (e.pointerType == 'touch') {
      touchPress = e;
      return;
    }
    if (finger != null ||
        pointer != null ||
        isDragPress(e) ||
        !controller.isOpen ||
        controller.dragging) {
      return;
    }
    final el = dragTarget(e, controls: true);
    if (el == null) return;
    pointerSession.start(e, () {
      pointer = e.pointerId;
      begin(el, e.viewportX, e.viewportY, e.timeStamp);
      return true;
    });
  }

  bool _pointerMove(web.PointerEvent e) {
    for (final sample in e.coalescedSamples) {
      velocity.add(
        sample.timeStamp,
        vertical ? sample.viewportY : sample.viewportX,
      );
    }
    moveBody(
      e,
      e.viewportX,
      e.viewportY,
      e.pointerType == 'pen'
          ? controller.physics.touchSlop
          : controller.physics.mouseSlop,
    );
    if (phase != _Phase.dragging) return false;
    if (!selectionLocked) {
      selectionLocked = true;
      sheet.ownerDocument?.getSelection()?.removeAllRanges();
      ensureDrawerDragStyle(sheet);
      sheet.setAttribute('data-sheet-pointer-drag', '');
      if (e.isTrusted) {
        try {
          capturePointer(sheet, e.pointerId);
        } catch (_) {
          // A document listener continues following the pointer without capture.
        }
      }
    }
    return true;
  }

  void _pointerEnd(bool cancelled) {
    final id = pointer;
    pointer = null;
    if (id != null && sheet.hasPointerCapture(id)) {
      sheet.releasePointerCapture(id);
    }
    if (selectionLocked) {
      selectionLocked = false;
      sheet.removeAttribute('data-sheet-pointer-drag');
    }
    release(cancelled, pointerSession.endEvent?.timeStamp ?? 0);
  }

  void _start(web.TouchEvent e) {
    final press = touchPress;
    touchPress = null;
    if (finger != null ||
        pointer != null ||
        press != null && isDragPress(press) ||
        e.touches.length != 1 ||
        !controller.isOpen ||
        controller.dragging) {
      return;
    }
    final el = dragTarget(e);
    final t = e.changedTouches.item(0);
    if (el == null || t == null) return;
    finger = t.identifier;
    begin(el, t.clientX, t.clientY, e.timeStamp);
  }

  void begin(web.Element el, double x, double y, double time) {
    stopCoast();
    rtl = web.window.getComputedStyle(sheet).direction == 'rtl';
    side = controller.physical(rtl);
    area = scrollArea(el);
    origin = last = vertical ? y : x;
    crossOrigin = vertical ? x : y;
    velocity.reset();
    velocity.add(time, origin);
    phase = _Phase.pending;
    forwarding = false;
    resume = false;
    if (controller.motion != null) {
      final bounds = sheet.getBoundingClientRect();
      final shown = vertical ? bounds.height : bounds.width;
      if ((shown - controller.extent).abs() > .5) {
        controller.startDrag(visibleExtent: shown);
        phase = _Phase.dragging;
        resume = true;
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
    moveBody(e, t.clientX, t.clientY, controller.physics.touchSlop);
  }

  void moveBody(web.Event e, double x, double y, double slop) {
    if (phase == _Phase.offAxis) return;
    final at = vertical ? y : x, travel = at - origin;
    final cross = ((vertical ? x : y) - crossOrigin).abs();
    velocity.add(e.timeStamp, at);
    if (resume && math.max(travel.abs(), cross) >= slop) resume = false;
    if (phase == _Phase.pending) {
      if (cross > travel.abs()) {
        if (cross >= slop) phase = _Phase.offAxis;
        return;
      }
      final expanding = travel * direction < 0;
      final owns =
          area == null ||
          (expanding
              ? controller.expandOnScroll && controller.extent < largest - .5
              : position <= .5);
      if (finger != null && owns && e.cancelable) e.preventDefault();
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
      } else if (finger != null) {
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
        resume = false;
        scrollBy(delta);
        return;
      }
      final available = largest - controller.extent;
      if (available >= 0 && delta > available && position < maxScroll - 1) {
        controller.dragBy(-direction * available, rtl: rtl);
        scrollBy(delta - available);
        forwarding = true;
        resume = false;
        return;
      }
    }
    forwarding = false;
    controller.dragBy(-direction * delta, rtl: rtl);
  }

  void _end(web.TouchEvent e) {
    if (changed(e) == null) return;
    release(e.type == 'touchcancel', e.timeStamp);
  }

  void release(bool cancelled, double time) {
    final speed = cancelled ? 0.0 : velocity.velocity(time);
    finish(cancelled, speed);
    if (forwarding && !cancelled && controller.isOpen && area != null) {
      coast(-direction * speed);
    }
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
      if (resume && !cancelled) {
        controller.resumeDrag();
      } else {
        controller.endDrag(
          cancel: cancelled,
          velocity: forwarding ? 0 : speed,
          rtl: rtl,
        );
      }
    }
    resume = false;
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
    pointerSession.dispose();
    sheet.removeEventListener('pointerdown', pointerDown);
    sheet.removeEventListener('touchstart', start, true.toJS);
    sheet.removeEventListener('touchmove', move, true.toJS);
    sheet.removeEventListener('touchend', end, true.toJS);
    sheet.removeEventListener('touchcancel', end, true.toJS);
  }
}
