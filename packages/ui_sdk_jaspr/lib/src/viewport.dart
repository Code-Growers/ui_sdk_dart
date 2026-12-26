import 'dart:async' show Timer;
import 'dart:math' as math;

import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'dom_tree.dart'
    show composedClosest, composedParent, deepFocusedElement, hasTreeFocus;

/// Visible viewport and on-screen keyboard measurements in CSS pixels.
typedef ViewportState = ({
  int keyboard,
  int keyboardInset,
  int width,
  int height,
  int offsetTop,
  int offsetLeft,
  double scale,
  ({int top, int right, int bottom, int left}) safeArea,
});

typedef _Size = ({
  double width,
  double height,
  double offsetTop,
  double offsetLeft,
  double scale,
  int layoutHeight,
  int layoutWidth,
});
typedef _Listener = void Function(_Size size, int keyboard, String event);

_Size _measure(web.Window view) {
  final visual = view.visualViewport;
  return (
    width: visual?.width ?? view.innerWidth.toDouble(),
    height: visual?.height ?? view.innerHeight.toDouble(),
    offsetTop: visual?.offsetTop ?? 0,
    offsetLeft: visual?.offsetLeft ?? 0,
    scale: visual?.scale ?? 1,
    layoutHeight: view.innerHeight,
    layoutWidth: view.document.documentElement?.clientWidth ?? view.innerWidth,
  );
}

// DOM constructors belong to their window. A field in an iframe still counts.
extension type _FocusTarget(JSObject _) implements JSObject {
  external String? get tagName;
}

bool _keyboardField(web.EventTarget? target) {
  if (target == null || _FocusTarget(target).tagName == null) return false;
  var element = target as web.HTMLElement;
  while (element.shadowRoot?.activeElement != null) {
    element = element.shadowRoot!.activeElement! as web.HTMLElement;
  }
  if (element.isContentEditable || element.matches('textarea,iframe')) {
    return true;
  }
  if (element.tagName != 'INPUT') return false;
  return !const {
    'button',
    'checkbox',
    'color',
    'file',
    'hidden',
    'image',
    'radio',
    'range',
    'reset',
    'submit',
  }.contains((element as web.HTMLInputElement).type);
}

final _pageZoom = Expando<double>();

int _inset(web.Window view, _Size size, int keyboard) {
  final covered = math.max(
    0.0,
    size.layoutHeight - size.offsetTop - size.height,
  );
  if ((size.height - size.layoutHeight).abs() <= 1) {
    _pageZoom[view] = size.scale;
  }
  if (keyboard > 0) return math.min(covered, keyboard).round();
  return size.scale > (_pageZoom[view] ?? 1) + .01 ? 0 : covered.round();
}

class _KeyboardViewport {
  _KeyboardViewport(this.view, _Size initial) {
    keyboard = _height(initial);
    view.visualViewport?.addEventListener('resize', event);
    view.visualViewport?.addEventListener('scroll', event);
    view.addEventListener('resize', event);
    view.document.addEventListener('focusin', event);
    view.document.addEventListener('focusout', event);
  }

  static final _windows = <web.Window, _KeyboardViewport>{};
  final web.Window view;
  final listeners = <_Listener>{};
  late int keyboard;
  double beforeWidth = 0, beforeHeight = 0;

  // Without a touch screen there's no on-screen keyboard, and a window made
  // shorter only looks like one.
  late final _touch = view.matchMedia('(any-pointer: coarse)');
  late final _fine = view.matchMedia('(pointer: fine)');
  late int _outer = view.outerHeight;

  int _height(_Size now, [web.Event? event]) {
    final width = now.width * now.scale, height = now.height * now.scale;
    // A touch laptop's window resized is the page without a keyboard, but a
    // phone's can shrink with its keyboard. A turn is measured below.
    if (view.outerHeight != _outer) {
      _outer = view.outerHeight;
      if (_fine.matches && (width - beforeWidth).abs() <= 1) {
        beforeWidth = width;
        beforeHeight = height;
      }
    }
    if (!_touch.matches) return 0;
    final moving =
        event?.type == 'focusout' &&
        _keyboardField((event as web.FocusEvent).relatedTarget);
    if (!moving && !_keyboardField(view.document.activeElement)) {
      if (event?.type.startsWith('focus') != true) {
        beforeWidth = width;
        beforeHeight = height;
      }
      return 0;
    }
    if ((width - beforeWidth).abs() > 1) {
      beforeWidth = width;
      beforeHeight = now.layoutHeight * now.scale;
    }
    return math.max(0, ((beforeHeight - height) / now.scale).round());
  }

  late final event = ((web.Event e) {
    final size = _measure(view);
    keyboard = _height(size, e);
    for (final notify in listeners.toList()) {
      if (listeners.contains(notify)) notify(size, keyboard, e.type);
    }
  }).toJS;

  static void Function() follow(
    web.Window view,
    _Listener listener, {
    _Size? initial,
  }) {
    final size = initial ?? _measure(view);
    final source = _windows.putIfAbsent(
      view,
      () => _KeyboardViewport(view, size),
    );
    source.listeners.add(listener);
    void stop() {
      if (!source.listeners.remove(listener) || source.listeners.isNotEmpty) {
        return;
      }
      _windows.remove(view);
      view.visualViewport?.removeEventListener('resize', source.event);
      view.visualViewport?.removeEventListener('scroll', source.event);
      view.removeEventListener('resize', source.event);
      view.document.removeEventListener('focusin', source.event);
      view.document.removeEventListener('focusout', source.event);
    }

    try {
      listener(size, source.keyboard, '');
    } catch (_) {
      stop();
      rethrow;
    }
    return stop;
  }
}

final _openingViewport = Expando<_Size>();

// Read before a controlled dialog renders or locks scrolling. Content in the
// page flow can temporarily change the layout viewport during that render.
void measureOpeningViewport(web.Window view) {
  if (view.visualViewport == null || _openingViewport[view] != null) return;
  _openingViewport[view] = _measure(view);
  Timer.run(() => _openingViewport[view] = null);
}

// iPadOS desktop mode reports a Mac but still has a touch keyboard.
bool get isIOS {
  final nav = web.window.navigator;
  return RegExp('iP(hone|ad|od)').hasMatch(nav.platform) ||
      nav.platform == 'MacIntel' && nav.maxTouchPoints > 1;
}

// Let the keyboard move the sheet and the sheet scroll its field. Safari's
// default tap can also scroll the page behind a fixed panel.
void focusSheetFieldOnTouch(web.Event event) {
  if (!event.cancelable || event.defaultPrevented) return;
  final target = event.composedPath().toDart.firstOrNull;
  if (target == null || !target.isA<web.HTMLElement>()) return;
  final field = target as web.HTMLElement;
  if (!field.matches('input:not(:disabled), textarea:not(:disabled)') ||
      !_keyboardField(field) ||
      hasTreeFocus(field) ||
      composedClosest(
            field,
            'dialog,[popover],[data-slot=choice-popup],[data-slot=menu-content]',
          ) !=
          event.currentTarget) {
    return;
  }
  event.preventDefault();
  field.focus(web.FocusOptions(preventScroll: true));
}

/// Measurements rendered on open popup panels. Updating the attributes in
/// Jaspr's build keeps the variables alongside the caller's inline styles.
class PopupKeyboardViewport {
  PopupKeyboardViewport(
    this.changed, {
    this.sheet,
    this.moving,
    this.animationHost,
  });
  final web.Element? Function()? animationHost;
  final web.Element? Function()? sheet;
  final bool Function()? moving;
  web.Animation? _slide;
  ({web.Element panel, double top})? _beforeResize;
  int? _frame;
  bool _deferred = false;
  final void Function() changed;
  void Function()? _stop;

  // What the last press landed on. Focus the press moves there is already in
  // view, and scrolling the sheet would move it off the pointer. A touch
  // focuses after the release, so the press counts until a key is
  // pressed or focus goes elsewhere.
  web.Node? _pressed;
  late final _press = ((web.Event event) {
    final target = event.type == 'pointerdown'
        ? event.composedPath().toDart.firstOrNull
        : null;
    _pressed = target != null && target.isA<web.Node>()
        ? target as web.Node
        : null;
  }).toJS;
  bool get _focusedByPress {
    final pressed = _pressed;
    return pressed != null &&
        deepFocusedElement(web.document.activeElement)?.contains(pressed) ==
            true;
  }

  ({
    int inset,
    int width,
    int height,
    int top,
    int availableHeight,
    int availableWidth,
    bool keyboardOpen,
  })?
  _size;

  int get inset => _size?.inset ?? 0;
  bool get covered => _size?.keyboardOpen ?? false;
  String get css => switch (_size) {
    final s? =>
      '--keyboard-inset:${s.inset}px;--visual-viewport-width:${s.width}px;'
          '--visual-viewport-height:${s.height}px;'
          '--visual-viewport-top:${s.top}px;',
    null => '',
  };

  String get sheetCss => switch (_size) {
    final s? =>
      '${css}--available-height:${s.availableHeight}px;--available-width:${s.availableWidth}px;',
    null => '--available-height:100dvh;--available-width:100vw;',
  };

  void _afterLayout() {
    if (_frame != null) return;
    _frame = web.window.requestAnimationFrame(
      ((double _) {
        _frame = null;
        final panel = sheet?.call(), before = _beforeResize;
        _beforeResize = null;
        if (panel == null) return;
        // A pan keeps the current slide running as the panel tracks the viewport.
        if (before != null) {
          _slide?.cancel();
          _slide = null;
        }
        _deferred = moving?.call() == true;
        if (!_deferred) _revealSheetFocus(panel);
        if (before == null || before.panel != panel) return;
        final shift = before.top - panel.getBoundingClientRect().top;
        if (shift.abs() < 1 ||
            web.window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
          return;
        }
        _slide = (animationHost?.call() ?? panel).animate(
          {
                'translate': ['0 ${shift}px', '0 0'],
              }.jsify()!
              as JSObject,
          {
            'duration': 250,
            'easing': 'cubic-bezier(0.38, 0.7, 0.125, 1)',
            'composite': 'add',
          }.jsify()!,
        );
      }).toJS,
    );
  }

  void update(bool active) {
    if (!active) {
      dispose();
      return;
    }
    if (_slide != null && sheet?.call() == null) {
      _slide!.cancel();
      _slide = null;
    }
    if (_deferred && moving?.call() != true) _afterLayout();
    final view = web.window;
    if (_stop != null) return;
    final early = _openingViewport[view];
    // An already-covered viewport needs a fresh read: the keyboard may have
    // moved between the open request and the first rendered panel.
    final initial =
        early != null &&
            early.layoutHeight - early.offsetTop - early.height <= 1
        ? early
        : null;
    _stop = _KeyboardViewport.follow(view, (size, keyboard, event) {
      if (event == 'focusin' || event == 'focusout') {
        if (event == 'focusin' && sheet?.call() != null) {
          if (_focusedByPress) {
            _deferred = false;
          } else {
            _pressed = null;
            _afterLayout();
          }
        }
      }
      final previous = _size;
      final focusChange = event == 'focusin' || event == 'focusout';
      if (focusChange && previous == null) return;
      final inset = focusChange ? previous!.inset : _inset(view, size, 0);
      final next = (
        inset: inset,
        width: size.width.round(),
        height: size.height.round(),
        top: size.offsetTop.round(),
        availableHeight: math.max(0, size.layoutHeight - inset),
        availableWidth: size.layoutWidth,
        keyboardOpen: keyboard > 0 || inset > 0,
      );
      final panel = sheet?.call();
      final insetChanged = previous != null && previous.inset != next.inset;
      if (panel != null && insetChanged) {
        if (previous.height != next.height) {
          _beforeResize ??= (
            panel: panel,
            top: panel.getBoundingClientRect().top,
          );
        }
        _afterLayout();
      }
      if (next == _size) return;
      _size = next;
      // The first measurement is synchronous within the current build.
      if (event.isNotEmpty) changed();
    }, initial: initial);
    if (sheet != null) {
      view.document.addEventListener('pointerdown', _press, true.toJS);
      view.document.addEventListener('keydown', _press, true.toJS);
    }
  }

  void dispose() {
    if (_stop != null && sheet != null) {
      web.document.removeEventListener('pointerdown', _press, true.toJS);
      web.document.removeEventListener('keydown', _press, true.toJS);
    }
    _stop?.call();
    _stop = null;
    _pressed = null;
    _size = null;
    if (_frame case final frame?) web.window.cancelAnimationFrame(frame);
    _frame = null;
    _deferred = false;
    _slide?.cancel();
    _slide = null;
    _beforeResize = null;
  }
}

// Scroll inside the sheet that owns focus. Ancestors outside it, including
// the page and a parent popup, keep their current scroll position.
void _revealSheetFocus(web.Element sheet) {
  final view = sheet.ownerDocument?.defaultView;
  final field = deepFocusedElement(sheet.ownerDocument?.activeElement);
  if (field == null || field == sheet || view == null) return;
  web.Element? area;
  for (web.Element? node = field; node != null; node = composedParent(node)) {
    if (node != sheet &&
        node.matches(
          'dialog,[popover],[data-slot=choice-popup],[data-slot=menu-content]',
        )) {
      return;
    }
    const scrollable = {'auto', 'scroll'};
    // A focused scroll area reveals itself in the one around it. In its own it
    // would always sit on an edge.
    if (area == null &&
        node != field &&
        node.scrollHeight > node.clientHeight + 1 &&
        scrollable.contains(view.getComputedStyle(node).overflowY)) {
      area = node;
    }
    if (node != sheet) continue;
    if (area == null) return;
    final visual = view.visualViewport;
    final bounds = area.getBoundingClientRect();
    final top = math.max(bounds.top, visual?.offsetTop ?? 0);
    final bottom = math.min(
      bounds.bottom,
      visual == null ? view.innerHeight : visual.offsetTop + visual.height,
    );
    final box = field.getBoundingClientRect();
    const margin = 16;
    final delta = box.bottom + margin > bottom
        ? box.bottom + margin - bottom
        : math.min(0.0, box.top - margin - top);
    if (delta != 0) {
      area.scrollBy(
        web.ScrollToOptions(
          top: delta.toDouble(),
          behavior: view.matchMedia('(prefers-reduced-motion: reduce)').matches
              ? 'instant'
              : 'smooth',
        ),
      );
    }
    return;
  }
}

/// Follow the visual viewport on [element]. Writes CSS viewport variables and
/// calls [onChange] initially and whenever the measured state changes.
/// Call the returned function to release the binding.
void Function() bindViewport(
  web.HTMLElement element, {
  void Function(ViewportState state)? onChange,
}) {
  final doc = element.ownerDocument, view = doc?.defaultView;
  if (doc == null || view == null || doc.body == null) return () {};
  final probe = doc.createElement('div') as web.HTMLElement;
  probe.setAttribute('aria-hidden', 'true');
  probe.style.cssText =
      'position:fixed;top:0;left:0;width:0;height:0;visibility:hidden;pointer-events:none;'
      'padding:env(safe-area-inset-top,0px) env(safe-area-inset-right,0px) env(safe-area-inset-bottom,0px) env(safe-area-inset-left,0px)';
  doc.body!.appendChild(probe);
  ({int top, int right, int bottom, int left}) readSafeArea() {
    final style = view.getComputedStyle(probe);
    int pixels(String css) =>
        (double.tryParse(css.replaceFirst('px', '')) ?? 0).round();
    return (
      top: pixels(style.paddingTop),
      right: pixels(style.paddingRight),
      bottom: pixels(style.paddingBottom),
      left: pixels(style.paddingLeft),
    );
  }

  var safe = readSafeArea();
  ViewportState? previous;
  void write(String key, int px) {
    final value = '${px}px';
    if (element.style.getPropertyValue(key) != value) {
      element.style.setProperty(key, value);
    }
  }

  void clear() {
    probe.remove();
    for (final key in [
      '--keyboard-inset',
      '--visual-viewport-width',
      '--visual-viewport-height',
      '--visual-viewport-top',
    ]) {
      element.style.removeProperty(key);
    }
    element.removeAttribute('data-keyboard');
  }

  late final void Function() stop;
  try {
    stop = _KeyboardViewport.follow(view, (size, keyboard, event) {
      if (event == 'resize') safe = readSafeArea();
      final state = (
        keyboard: keyboard,
        keyboardInset: _inset(view, size, keyboard),
        width: size.width.round(),
        height: size.height.round(),
        offsetTop: size.offsetTop.round(),
        offsetLeft: size.offsetLeft.round(),
        scale: size.scale,
        safeArea: safe,
      );
      write('--keyboard-inset', state.keyboardInset);
      write('--visual-viewport-width', state.width);
      write('--visual-viewport-height', state.height);
      write('--visual-viewport-top', state.offsetTop);
      element.toggleAttribute(
        'data-keyboard',
        keyboard > 0 || _inset(view, size, 0) > 0,
      );
      if (state == previous) return;
      previous = state;
      onChange?.call(state);
    });
  } catch (_) {
    clear();
    rethrow;
  }
  var active = true;
  return () {
    if (!active) return;
    active = false;
    stop();
    clear();
  };
}

typedef _Translation = ({String x, double percentY, double pixelsY, String? z});

final _translationParts = RegExp(r'\s+(?![^(]*\))');
final _lengthTerms = RegExp(
  r'([+-]?[\d.]+(?:e[+-]?\d+)?)(%|px)?',
  caseSensitive: false,
);

_Translation _translation(web.Window view, web.HTMLElement el) {
  final css = view.getComputedStyle(el).getPropertyValue('translate');
  final parts = css == 'none' || css.isEmpty
      ? <String>[]
      : css.split(_translationParts);
  double percent = 0, pixels = 0;
  if (parts.length >= 2) {
    for (final term in _lengthTerms.allMatches(parts[1].replaceAll(' ', ''))) {
      final number = double.parse(term[1]!);
      if (term[2] == '%') {
        percent += number;
      } else {
        pixels += number;
      }
    }
  }
  return (
    x: parts.firstOrNull ?? '0px',
    percentY: percent,
    pixelsY: pixels,
    z: parts.length >= 3 ? parts[2] : null,
  );
}

/// Lift [element] by the portion the open keyboard covers. Retains the
/// element's own translate and follows scrolling ancestors until cleanup.
void Function() bindAvoidKeyboard(web.HTMLElement element) {
  final doc = element.ownerDocument, view = doc?.defaultView;
  final visual = view?.visualViewport;
  if (doc == null || doc.body == null || view == null || visual == null) {
    return () {};
  }
  final own = element.style.getPropertyValue('translate'),
      priority = element.style.getPropertyPriority('translate');
  final rest = _translation(view, element);
  final origin = doc.createElement('div') as web.HTMLElement;
  origin.setAttribute('aria-hidden', 'true');
  origin.setAttribute('data-viewport-origin', '');
  origin.style.cssText = 'position:fixed;top:0;left:0;width:0;height:0;visibility:hidden;pointer-events:none';
  doc.body!.appendChild(origin);
  int keyboard = 0, lifted = 0, frame = 0;
  int covered() {
    final box = element.getBoundingClientRect();
    final now = _translation(view, element);
    // Convert visual-viewport coordinates to layout coordinates. The current
    // translate can be mid-transition, so undo its measured shift.
    final shift =
        now.pixelsY -
        rest.pixelsY +
        (now.percentY - rest.percentY) * box.height / 100 +
        origin.getBoundingClientRect().top;
    if (box.top - shift >= view.innerHeight) return 0;
    final bottom = math.min(box.bottom - shift, view.innerHeight);
    return math.max(0, bottom - visual.offsetTop - visual.height).round();
  }

  void update() {
    final next = keyboard > 0 ? covered() : 0;
    if (next == lifted) return;
    lifted = next;
    final px = rest.pixelsY - lifted;
    final y = rest.percentY == 0
        ? '${px}px'
        : 'calc(${rest.percentY}% ${px < 0 ? '-' : '+'} ${px.abs()}px)';
    element.style.setProperty(
      'translate',
      lifted == 0 ? own : [rest.x, y, ?rest.z].join(' '),
      priority,
    );
  }

  final tick = ((double _) {
    frame = 0;
    update();
  }).toJS;
  void scroll() {
    if (frame == 0 && (keyboard > 0 || lifted > 0)) {
      frame = view.requestAnimationFrame(tick);
    }
  }

  final scrolled = ((web.Event _) => scroll()).toJS;
  final stop = _KeyboardViewport.follow(view, (size, height, event) {
    keyboard = height;
    element.toggleAttribute(
      'data-keyboard',
      height > 0 || _inset(view, size, 0) > 0,
    );
    if (event == 'scroll') {
      scroll();
    } else {
      update();
    }
  });
  view.addEventListener(
    'scroll',
    scrolled,
    web.AddEventListenerOptions(capture: true, passive: true),
  );
  var active = true;
  return () {
    if (!active) return;
    active = false;
    stop();
    view.removeEventListener('scroll', scrolled, true.toJS);
    view.cancelAnimationFrame(frame);
    origin.remove();
    element.style.setProperty('translate', own, priority);
    element.removeAttribute('data-keyboard');
  };
}
