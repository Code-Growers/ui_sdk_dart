import 'input_event.dart' show isKeyEvent, wheelOnAxis;

import 'dart:async';
import 'dart:math' as math;

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'drag_session.dart';
import 'pointer_position.dart';

// No scroll for this long, with no finger down, counts as rest where
// `scrollend` isn't supported.
const _restTimeout = Duration(milliseconds: 120);

// UIScrollView's normal deceleration, for where a flick coasts to.
const _decelerationRate = .998;

// Lists whose PageUp and PageDown a scroll picker handles, by what fits in view.
final _pagedElsewhere = <web.Element>[];

/// Whether something else, like a scroll picker, pages [list] on PageUp and
/// PageDown, so the list's own keys leave them alone.
bool pagedElsewhere(web.Element list) => _pagedElsewhere.contains(list);

@JS('Reflect.has')
external bool _hasProperty(JSObject target, String property);

/// Rounds half up, as JavaScript's `Math.round` does.
int _round(double value) => (value + .5).floor();

double _clamp(double value, double low, double high) =>
    math.min(math.max(value, low), high);

bool _isDisabledOption(web.Element el) =>
    el.getAttribute('aria-disabled') == 'true';

/// What `onSelect` hears with the option it brought to the center.
typedef ScrollPickerSelectDetails = ({
  /// The option at the center.
  web.HTMLElement element,

  /// What moved it there: a scroll, a drag's pointer, or a Page Up or Page
  /// Down key.
  web.Event? event,
});

/// Makes a scrolling list of options pick by scrolling, like a wheel of hours
/// or a thumbwheel of pages: the option at the center is the value.
/// Scrolling, a drag with the mouse or a flick selects the option at the
/// center as it passes, and settles on the nearest enabled one when it stops.
/// When the list selects an option itself, from a click, an arrow key or code,
/// it scrolls there smoothly without selecting the ones it passes. Each option
/// gets `--picker-offset`, its distance from the center in options, so a
/// wheel can be drawn in CSS. Give the list `scroll-snap-type` and its options
/// `scroll-snap-align: center`.
///
/// [orientation] is `'horizontal'` or `'vertical'`, defaulting to the list's
/// `aria-orientation`, or vertical. A horizontal list runs from the right in
/// right-to-left text. [onSelect] runs when someone's scroll, drag, or Page Up
/// or Page Down brings another enabled option to the center, with its index
/// among all the options; select it there. Clicks and arrow keys select
/// through the list itself. Returns a cleanup.
void Function() bindScrollPicker(
  web.HTMLElement list, {
  String? orientation,
  void Function(int index, ScrollPickerSelectDetails details)? onSelect,
}) => _ScrollPicker(list, orientation, onSelect).bind();

class _Drag {
  _Drag(this.id, this.from, this.scroll);
  final int id;
  final double from, scroll;
  bool moved = false;
}

class _ScrollPicker {
  _ScrollPicker(this.list, this.orientation, this.onSelect)
    : doc = list.ownerDocument ?? web.document,
      supportsScrollEnd = _hasProperty(list, 'onscrollend');

  final web.HTMLElement list;
  final String? orientation;
  final void Function(int, ScrollPickerSelectDetails)? onSelect;
  final web.Document doc;
  final bool supportsScrollEnd;
  final tracker = PointerVelocity();
  late final clicks = DragClickGuard(doc);
  bool vertical = true, rtl = false;
  List<web.HTMLElement> items = [];
  List<double> centers = [];
  bool sized = false;
  List<String?> painted = [];
  double position = 0;
  // The option selected last, by the picker or the list.
  int selected = -1;
  // The scroll position the picker is moving to itself, so its own scroll
  // doesn't select what it passes.
  double? target;
  bool scrolling = false, touching = false, restMissed = false;
  web.Event? lastEvent;
  int frame = 0;
  Timer? restTimer;
  _Drag? drag;
  List<void Function()> offDrag = [];
  final observed = <web.HTMLElement>[];
  // The list's own inline values, put back after a drag, since a framework
  // won't rewrite a style prop that didn't change.
  final overridden = <String, (String, String)>{};
  web.ResizeObserver? resizes;
  web.MutationObserver? mutations;

  web.Window get view => web.window;

  void override(String name, String value) {
    overridden.putIfAbsent(
      name,
      () => (
        list.style.getPropertyValue(name),
        list.style.getPropertyPriority(name),
      ),
    );
    list.style.setProperty(name, value);
  }

  void restore(String name) {
    final previous = overridden.remove(name);
    if (previous != null) {
      list.style.setProperty(name, previous.$1, previous.$2);
    }
  }

  double scroll() {
    if (vertical) return list.scrollTop;
    return rtl ? -list.scrollLeft : list.scrollLeft;
  }

  double viewSize() =>
      (vertical ? list.clientHeight : list.clientWidth).toDouble();
  double maxScroll() =>
      (vertical
              ? list.scrollHeight - list.clientHeight
              : list.scrollWidth - list.clientWidth)
          .toDouble();
  double along(web.PointerEvent event) => vertical
      ? event.viewportY
      : rtl
      ? -event.viewportX
      : event.viewportX;
  bool isBusy() => scrolling || touching || (drag?.moved ?? false);

  void writeScroll(double to, [String behavior = 'instant']) {
    if (vertical) {
      list.scrollTo(web.ScrollToOptions(top: to, behavior: behavior));
    } else {
      list.scrollTo(
        web.ScrollToOptions(left: rtl ? -to : to, behavior: behavior),
      );
    }
  }

  void measure() {
    // Read each time, since a custom element writes its ARIA once it connects.
    final orientation =
        this.orientation ?? list.getAttribute('aria-orientation');
    vertical = orientation != 'horizontal';
    rtl = !vertical && view.getComputedStyle(list).direction == 'rtl';
    final found = list.querySelectorAll('[role="option"]');
    items = [
      for (var i = 0; i < found.length; i++) found.item(i)! as web.HTMLElement,
    ];
    painted = List.filled(items.length, null, growable: true);
    final box = list.getBoundingClientRect();
    final size = vertical ? box.height : box.width;
    sized = size > 0;
    // A transform around the list, like a popup's scale as it opens, scales
    // these boxes and not the scroll position, so the centers are scaled
    // back. The layout size is rounded, so a size within its rounding isn't
    // scaled.
    final layout = vertical ? list.offsetHeight : list.offsetWidth;
    final scale = sized && (layout - size).abs() > .5 ? layout / size : 1.0;
    final at = scroll();
    centers = [
      for (final item in items)
        () {
          final rect = item.getBoundingClientRect();
          final offset = vertical
              ? (rect.top + rect.height / 2 - box.top) * scale - list.clientTop
              : (rect.left + rect.width / 2 - box.left) * scale -
                    list.clientLeft;
          return (rtl ? list.clientWidth - offset : offset) + at;
        }(),
    ];
    for (final item in items) {
      if (!observed.contains(item)) {
        observed.add(item);
        resizes?.observe(item);
      }
    }
    observed.removeWhere((item) {
      if (item.isConnected) return false;
      resizes?.unobserve(item);
      return true;
    });
  }

  void paint() {
    frame = 0;
    final at = scroll() + viewSize() / 2;
    position = pickerPosition(centers, at);
    // Scroll positions round to whole pixels, so an option within one counts
    // as centered.
    final nearest = _round(position);
    if (nearest >= 0 &&
        nearest < centers.length &&
        (centers[nearest] - at).abs() < 1) {
      position = nearest.toDouble();
    }
    for (var index = 0; index < items.length; index++) {
      final rounded = _round((index - position) * 1000) / 1000;
      // Formatted as JavaScript's String(number) would, without a trailing .0.
      final offset = rounded == rounded.truncateToDouble()
          ? rounded.toInt().toString()
          : rounded.toString();
      if (painted[index] != offset) {
        painted[index] = offset;
        items[index].style.setProperty('--picker-offset', offset);
      }
    }
  }

  web.Element? activeElement() {
    var active = doc.activeElement;
    while (active?.shadowRoot?.activeElement != null) {
      active = active!.shadowRoot!.activeElement;
    }
    return active;
  }

  // A roving list moves its focus along, so the next key starts here, and
  // nothing that reveals the focused option scrolls back to the old one.
  void focusAlong(web.HTMLElement element) {
    final active = activeElement();
    if (active != null &&
        active != element &&
        items.contains(active) &&
        element.hasAttribute('tabindex')) {
      element.focus(web.FocusOptions(preventScroll: true));
    }
  }

  void select(int index, [web.Event? event]) {
    selected = index;
    final element = items[index];
    onSelect?.call(index, (element: element, event: event));
    focusAlong(element);
  }

  void centerOn(int index, [bool animate = true]) {
    final to = _clamp(centers[index] - viewSize() / 2, 0, maxScroll());
    if ((to - scroll()).abs() < 1) return arrive();
    target = to;
    final reduced = view.matchMedia('(prefers-reduced-motion: reduce)').matches;
    writeScroll(to, animate && !reduced ? 'smooth' : 'instant');
    waitForRest();
  }

  void arrive() {
    target = null;
    restore('scroll-snap-type');
  }

  void waitForRest() {
    restTimer?.cancel();
    restTimer = null;
    if (!supportsScrollEnd || target != null) {
      restTimer = Timer(_restTimeout, onRest);
    }
  }

  int selectedIndex() =>
      items.indexWhere((item) => item.getAttribute('aria-selected') == 'true');

  void follow() {
    paint();
    if (target != null || !scrolling || items.isEmpty) return;
    final index = math.min(math.max(_round(position), 0), items.length - 1);
    if (index != selected && !_isDisabledOption(items[index])) {
      select(index, lastEvent);
    }
  }

  void settleAt(double at, [web.Event? event]) {
    final index = nearestEnabled(
      at,
      items.length,
      (each) => _isDisabledOption(items[each]),
    );
    if (index == -1) return arrive();
    if (index != selected) select(index, event);
    centerOn(index);
  }

  void onScroll(web.Event event) {
    // Bound while hidden, it has measured nothing, and the list can scroll as
    // it shows, before its new size is observed.
    if (!sized) return onResize();
    if (target case final target?) {
      if ((scroll() - target).abs() < 1) {
        arrive();
      } else {
        waitForRest();
      }
    } else if (!(drag?.moved ?? false)) {
      scrolling = true;
      lastEvent = event;
      waitForRest();
    }
    if (frame == 0) {
      frame = view.requestAnimationFrame(((num _) => follow()).toJS);
    }
  }

  void onRest() {
    restTimer?.cancel();
    restTimer = null;
    if (target case final destination?) {
      if ((scroll() - destination).abs() >= 1) writeScroll(destination);
      return arrive();
    }
    if (!scrolling || (drag?.moved ?? false)) return;
    // The browser's scroll can end before the page hears the finger lift.
    if (touching) {
      restMissed = true;
      return;
    }
    scrolling = false;
    paint();
    settleAt(position, lastEvent);
  }

  // A smooth scroll the picker replaced ends on its way, so only one that
  // arrived counts. The timer catches one that never does.
  void onScrollEnd() {
    final target = this.target;
    if (target == null || (scroll() - target).abs() < 1) onRest();
  }

  // Someone took over from the picker's own scroll.
  void interrupt() => target = null;

  void onTouchStart() {
    touching = true;
    restMissed = false;
    interrupt();
  }

  void onTouchEnd() {
    touching = false;
    if (restMissed) {
      restMissed = false;
      onRest();
    }
  }

  void onPointerDown(web.PointerEvent event) {
    interrupt();
    if (event.pointerType == 'touch' || event.button != 0 || drag != null) {
      return;
    }
    // A press on the list's own scrollbar drags the scrollbar.
    if (event.target == list &&
        (event.offsetX > list.clientWidth ||
            event.offsetY > list.clientHeight)) {
      return;
    }
    final started = drag = _Drag(event.pointerId, along(event), scroll());
    tracker
      ..reset()
      ..add(event.timeStamp, started.from);
    offDrag = [
      _on(doc, 'pointermove', _pointerMove, capture: true),
      _on(doc, 'pointerup', _pointerUp, capture: true),
      _on(doc, 'pointercancel', _pointerUp, capture: true),
    ];
  }

  late final _pointerMove = ((web.PointerEvent e) => onPointerMove(e)).toJS;
  late final _pointerUp = ((web.PointerEvent e) => onPointerUp(e)).toJS;

  void onPointerMove(web.PointerEvent event) {
    final drag = this.drag;
    if (drag == null || event.pointerId != drag.id) return;
    final at = along(event);
    if (!drag.moved) {
      if ((at - drag.from).abs() < dragThreshold) return;
      drag.moved = true;
      scrolling = true;
      // Snapping would pull each write back to an option.
      override('scroll-snap-type', 'none');
      override('user-select', 'none');
      doc.getSelection()?.removeAllRanges();
      try {
        capturePointer(list, event.pointerId);
      } catch (_) {
        // Synthetic events have no active pointer to capture.
      }
    }
    tracker.add(event.timeStamp, at);
    lastEvent = event;
    writeScroll(drag.scroll - (at - drag.from));
  }

  void onPointerUp(web.PointerEvent event) {
    final drag = this.drag;
    if (drag == null || event.pointerId != drag.id) return;
    final moved = drag.moved;
    this.drag = null;
    for (final off in offDrag) {
      off();
    }
    offDrag = [];
    if (!moved) return;
    restore('user-select');
    // WebKit sends the click to the option the drag started on.
    clicks.arm();
    scrolling = false;
    final velocity = event.type == 'pointercancel'
        ? 0.0
        : tracker.velocity(event.timeStamp);
    final coast = _clamp(
      scroll() - projectDistance(velocity, _decelerationRate),
      0,
      maxScroll(),
    );
    settleAt(pickerPosition(centers, coast + viewSize() / 2), event);
  }

  // Pressing an option would focus it, and the browser would scroll it into
  // view at once.
  void onMouseDown(web.MouseEvent event) {
    final target = event.target;
    if (target != null &&
        target.isA<web.Element>() &&
        (target as web.Element).closest('[role="option"]') != null) {
      event.preventDefault();
    }
  }

  void onKeyDown(web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    final direction = switch (event.key) {
      'PageDown' => 1,
      'PageUp' => -1,
      _ => 0,
    };
    final target = event.target;
    if (direction == 0 ||
        event.defaultPrevented ||
        items.length < 2 ||
        target == null ||
        !target.isA<web.Node>() ||
        !list.contains(target as web.Node)) {
      return;
    }
    event.preventDefault();
    final spacing = (centers.last - centers.first) / (items.length - 1);
    final page = spacing > 0
        ? math.max(1, _round(viewSize() / spacing) - 1)
        : 1;
    final from = selected == -1 ? _round(position) : selected;
    settleAt(
      math
          .min(math.max(from + direction * page, 0), items.length - 1)
          .toDouble(),
      event,
    );
  }

  void onMutations(JSArray<web.MutationRecord> records) {
    final changes = records.toDart;
    if (changes.any(
      (mutation) =>
          mutation.type == 'childList' ||
          mutation.attributeName != 'aria-selected',
    )) {
      measure();
      paint();
    }
    final index = selectedIndex();
    if (index != -1 && index != selected && !isBusy()) {
      // A list whose options bind after it, like custom elements, starts
      // there at once.
      final animate = selected != -1;
      selected = index;
      focusAlong(items[index]);
      centerOn(index, animate);
    }
  }

  void onResize() {
    measure();
    if (selected != -1 && !isBusy() && target == null) {
      centerOn(selected, false);
    }
    paint();
  }

  void Function() _on(
    web.EventTarget target,
    String type,
    JSFunction listener, {
    bool capture = false,
    bool passive = false,
  }) {
    final options = web.AddEventListenerOptions(
      capture: capture,
      passive: passive,
    );
    target.addEventListener(type, listener, options);
    return () => target.removeEventListener(
      type,
      listener,
      web.EventListenerOptions(capture: capture),
    );
  }

  void Function() bind() {
    resizes = web.ResizeObserver(
      ((
        JSArray<web.ResizeObserverEntry> _,
        web.ResizeObserver _,
      ) => onResize()).toJS,
    );
    mutations = web.MutationObserver(
      ((
        JSArray<web.MutationRecord> records,
        web.MutationObserver _,
      ) => onMutations(records)).toJS,
    );
    measure();
    resizes!.observe(list);
    mutations!.observe(
      list,
      web.MutationObserverInit(
        subtree: true,
        childList: true,
        attributeFilter: [
          'aria-selected'.toJS,
          'aria-orientation'.toJS,
          'role'.toJS,
        ].toJS,
      ),
    );
    selected = selectedIndex();
    if (selected != -1) centerOn(selected, false);
    paint();

    _pagedElsewhere.add(list);
    final offs = [
      _on(list, 'scroll', ((web.Event e) => onScroll(e)).toJS, passive: true),
      if (supportsScrollEnd)
        _on(list, 'scrollend', ((web.Event _) => onScrollEnd()).toJS),
      _on(
        list,
        'wheel',
        ((web.WheelEvent event) {
          if (wheelOnAxis(event, vertical: vertical)) interrupt();
        }).toJS,
        passive: true,
      ),
      _on(
        list,
        'touchstart',
        ((web.Event _) => onTouchStart()).toJS,
        passive: true,
      ),
      _on(
        list,
        'touchend',
        ((web.Event _) => onTouchEnd()).toJS,
        passive: true,
      ),
      _on(
        list,
        'touchcancel',
        ((web.Event _) => onTouchEnd()).toJS,
        passive: true,
      ),
      _on(list, 'pointerdown', ((web.PointerEvent e) => onPointerDown(e)).toJS),
      _on(list, 'mousedown', ((web.MouseEvent e) => onMouseDown(e)).toJS),
      // On the document, so handlers delegated to the root run first and can
      // cancel it.
      _on(
        doc,
        'keydown',
        ((web.KeyboardEvent e) {
          if (isKeyEvent(e)) onKeyDown(e);
        }).toJS,
      ),
    ];

    return () {
      _pagedElsewhere.remove(list);
      for (final off in [...offs, ...offDrag]) {
        off();
      }
      offDrag = [];
      resizes?.disconnect();
      mutations?.disconnect();
      view.cancelAnimationFrame(frame);
      frame = 0;
      restTimer?.cancel();
      restTimer = null;
      restore('user-select');
      arrive();
      for (final item in items) {
        item.style.removeProperty('--picker-offset');
      }
    };
  }
}
