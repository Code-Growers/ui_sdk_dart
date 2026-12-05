// The event sequences a browser sends for a person's keys and clicks, in the
// order it sends them. Events sent from script never get a browser's default
// actions, so Tab follows tab order here, Enter and Space click buttons, and
// arrows move native radios and range inputs, as a browser would. Events sent
// from script aren't trusted, so each runs with the source a person's input
// has, the keyboard or the mouse, which a change it makes reports.
import 'dart:async';
import 'dart:math' as math;

import 'package:ui_sdk_core/ui_sdk_core.dart'
    show ChangeSource, dragThreshold, withChangeSource;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'aria.dart';

Future<void> _frame() {
  final done = Completer<void>();
  web.window.requestAnimationFrame(((num _) => done.complete()).toJS);
  return done.future;
}

/// Waits for what a component schedules after rendering or an event:
/// microtasks, a timer and two frames.
Future<void> settle() async {
  for (var i = 0; i < 3; i++) {
    await Future<void>.value();
  }
  await Future<void>.delayed(Duration.zero);
  await _frame();
  await _frame();
}

typedef _Key = ({
  String key,
  bool shiftKey,
  bool altKey,
  bool ctrlKey,
  bool metaKey,
});

// "Shift+Tab" is Tab with Shift held, and "Space" is " ".
_Key _parseKey(String name) {
  final parts = name.split('+');
  final key = parts.removeLast();
  final held = {for (final part in parts) part.toLowerCase()};
  return (
    key: key == 'Space' ? ' ' : key,
    shiftKey: held.contains('shift'),
    altKey: held.contains('alt'),
    ctrlKey: held.contains('control') || held.contains('ctrl'),
    metaKey: held.contains('meta') || held.contains('cmd'),
  );
}

String _codeOf(String key) {
  if (key == ' ') return 'Space';
  if (RegExp(r'^[a-z]$', caseSensitive: false).hasMatch(key)) {
    return 'Key${key.toUpperCase()}';
  }
  if (RegExp(r'^\d$').hasMatch(key)) return 'Digit$key';
  return key;
}

final _nonText = RegExp(
  r'^(button|checkbox|radio|submit|reset|range|color|file|image)$',
);

bool _isEditable(web.Element? el) {
  if (el == null) return false;
  if (el.isA<web.HTMLTextAreaElement>()) {
    return !(el as web.HTMLTextAreaElement).readOnly &&
        !el.matches(':disabled');
  }
  if (el.isA<web.HTMLInputElement>()) {
    final input = el as web.HTMLInputElement;
    return !input.readOnly &&
        !el.matches(':disabled') &&
        !_nonText.hasMatch(input.type);
  }
  return (el as web.HTMLElement).isContentEditable;
}

// Tab skips what isn't rendered or can't be used, but not `aria-hidden`, as browsers do.
bool _isHiddenForTab(web.Element el) => el.closest('[hidden], [inert]') != null;

// The elements Tab stops at, in order: positive tabindex first, then the page's order.
List<web.HTMLElement> _tabOrder(web.Document doc) {
  final stops = [
    for (final el in queryAll(doc, focusableSelector))
      if ((el as web.HTMLElement).tabIndex >= 0 &&
          !el.matches(':disabled') &&
          !_isHiddenForTab(el))
        el,
  ];
  final positive = stops.where((el) => el.tabIndex > 0).toList()
    ..sort((a, b) => a.tabIndex - b.tabIndex);
  return [...positive, ...stops.where((el) => el.tabIndex == 0)];
}

void _moveTab(web.Document doc, bool backward, web.Element? scope) {
  final stops = _tabOrder(doc);
  final active = doc.activeElement as web.HTMLElement?;
  // With focus outside `scope`, like on a page's own button, Tab goes into it.
  if (scope != null && !(active != null && scope.contains(active))) {
    final inside = stops.where((stop) => scope.contains(stop)).toList();
    if (inside.isEmpty) return;
    (backward ? inside.last : inside.first).focus();
    return;
  }
  final index = active == null ? -1 : stops.indexOf(active);
  web.HTMLElement? next;
  if (index < 0 && active != null && active != doc.body) {
    // From an element Tab doesn't stop at, like a panel focused by script, a
    // browser moves to the next stop after it in the page, or the one before.
    final following = stops.where(
      (stop) =>
          active.compareDocumentPosition(stop) &
              web.Node.DOCUMENT_POSITION_FOLLOWING !=
          0,
    );
    final preceding = stops.where(
      (stop) =>
          active.compareDocumentPosition(stop) &
              web.Node.DOCUMENT_POSITION_PRECEDING !=
          0,
    );
    next = backward
        ? (preceding.isEmpty ? null : preceding.last)
        : (following.isEmpty ? null : following.first);
  } else if (backward) {
    next = index < 0
        ? (stops.isEmpty ? null : stops.last)
        : (index - 1 >= 0 ? stops[index - 1] : null);
  } else {
    next = index + 1 < stops.length ? stops[index + 1] : null;
  }
  if (next != null) {
    next.focus();
  } else {
    active?.blur();
  }
}

// Enter and Space click a button as a browser does: a click with no pointer
// behind it, which the key that sent it explains.
void _keyClick(web.Element el) => el.dispatchEvent(
  web.MouseEvent(
    'click',
    web.MouseEventInit(
      bubbles: true,
      cancelable: true,
      composed: true,
      detail: 0,
    ),
  ),
);

web.KeyboardEvent _keyEvent(String type, _Key init) => web.KeyboardEvent(
  type,
  web.KeyboardEventInit(
    key: init.key,
    code: _codeOf(init.key),
    shiftKey: init.shiftKey,
    altKey: init.altKey,
    ctrlKey: init.ctrlKey,
    metaKey: init.metaKey,
    bubbles: true,
    cancelable: true,
    composed: true,
  ),
);

// Writes one character where the caret is, as typing does: beforeinput, which
// can cancel it, then the value, then input.
void _insert(web.Element el, String data) {
  final before = web.InputEvent(
    'beforeinput',
    web.InputEventInit(
      data: data,
      inputType: 'insertText',
      bubbles: true,
      cancelable: true,
    ),
  );
  if (!el.dispatchEvent(before)) return;
  if (el.isA<web.HTMLInputElement>() || el.isA<web.HTMLTextAreaElement>()) {
    final field = el as web.HTMLInputElement;
    final start = field.selectionStart ?? field.value.length;
    field.setRangeText(data, start, field.selectionEnd ?? start, 'end');
  } else {
    el.textContent = (el.textContent ?? '') + data;
  }
  el.dispatchEvent(
    web.InputEvent(
      'input',
      web.InputEventInit(data: data, inputType: 'insertText', bubbles: true),
    ),
  );
}

bool _activates(web.Element? el, String key) {
  if (el == null) return false;
  final button = el.isA<web.HTMLButtonElement>();
  if (key == 'Enter') return button || el.isA<web.HTMLAnchorElement>();
  return key == ' ' &&
      (button ||
          (el.isA<web.HTMLInputElement>() &&
              RegExp(r'^(checkbox|radio)$')
                  .hasMatch((el as web.HTMLInputElement).type)));
}

bool _rendered(web.Element el) {
  for (web.Element? at = el; at != null; at = at.parentElement) {
    if (web.window.getComputedStyle(at).display == 'none') return false;
  }
  return web.window.getComputedStyle(el).visibility != 'hidden' &&
      !_isHiddenForTab(el);
}

void _changed(web.HTMLInputElement el) {
  el.dispatchEvent(
    web.Event('input', web.EventInit(bubbles: true, composed: true)),
  );
  el.dispatchEvent(web.Event('change', web.EventInit(bubbles: true)));
}

double _parse(String text) => double.tryParse(text.trim()) ?? double.nan;

// What a browser does for a key on a native range input or radio, which an
// event sent from script never does.
void _nativeKey(web.HTMLInputElement el, String key) {
  final inline = isRtl(el)
      ? ['ArrowLeft', 'ArrowRight']
      : ['ArrowRight', 'ArrowLeft'];
  if (el.type == 'radio' && el.name.isNotEmpty) {
    final by = [inline[0], 'ArrowDown'].contains(key)
        ? 1
        : [inline[1], 'ArrowUp'].contains(key)
        ? -1
        : 0;
    final group = [
      for (final radio in queryAll(el.getRootNode(), 'input[type=radio]'))
        if (radio == el ||
            ((radio as web.HTMLInputElement).name == el.name &&
                radio.form == el.form &&
                !radio.matches(':disabled') &&
                _rendered(radio)))
          radio as web.HTMLInputElement,
    ];
    if (group.isEmpty) return;
    final next = group[(group.indexOf(el) + by) % group.length];
    if (by != 0 && next != el) {
      next.focus();
      _keyClick(next);
    }
  } else if (el.type == 'range') {
    final parsedMin = _parse(el.min);
    final min = parsedMin.isNaN ? 0.0 : parsedMin;
    final max = el.max == '' ? 100.0 : _parse(el.max);
    final any = el.step.toLowerCase() == 'any';
    final parsedStep = _parse(el.step);
    final step = any
        ? (max - min) / 100
        : (parsedStep.isNaN || parsedStep == 0 ? 1.0 : parsedStep);
    final value = _parse(el.value);
    final page = math.max(step, (max - min) / 10);
    final top = any ? max : min + ((max - min) / step).floor() * step;
    final double? next;
    if ([inline[0], 'ArrowUp'].contains(key)) {
      next = value + step;
    } else if ([inline[1], 'ArrowDown'].contains(key)) {
      next = value - step;
    } else {
      next = {
        'PageUp': value + page,
        'PageDown': value - page,
        'Home': min,
        'End': max,
      }[key];
    }
    if (next == null) return;
    final snapped = any ? next : min + ((next - min) / step).round() * step;
    final clamped = math.min(top, math.max(min, snapped));
    el.value = formatNumber(double.parse(clamped.toStringAsPrecision(12)));
    if (_parse(el.value) != value) _changed(el);
  }
}

/// Presses keys one after another on the focused element, like
/// `pressKeys(document, ['Tab', 'ArrowDown', 'Enter'])`: keydown, what a
/// browser does by default, then keyup. Tab from outside `scope` goes into it.
Future<void> pressKeys(
  web.Document doc,
  List<String> names, {
  web.Element? scope,
}) async {
  for (final name in names) {
    withChangeSource(ChangeSource.keyboard, () => _press(doc, name, scope));
    await settle();
  }
}

void _press(web.Document doc, String name, web.Element? scope) {
  final init = _parseKey(name);
  final target = doc.activeElement ?? doc.body!;
  final proceeds = target.dispatchEvent(_keyEvent('keydown', init));
  if (proceeds && init.key == 'Tab') {
    _moveTab(doc, init.shiftKey, scope);
  }
  final printable = init.key.length == 1 && !init.ctrlKey && !init.metaKey;
  if (proceeds && printable && _isEditable(target)) {
    _insert(target, init.key);
  }
  if (proceeds && target.isA<web.HTMLInputElement>()) {
    _nativeKey(target as web.HTMLInputElement, init.key);
  }
  if (proceeds && init.key == 'Enter' && _activates(target, 'Enter')) {
    _keyClick(target);
  }
  final up = doc.activeElement ?? doc.body!;
  up.dispatchEvent(_keyEvent('keyup', init));
  if (proceeds && init.key == ' ' && _activates(target, ' ')) {
    _keyClick(target);
  }
}

({int x, int y}) _center(web.Element el) {
  final box = el.getBoundingClientRect();
  return (
    x: (box.left + box.width / 2).round(),
    y: (box.top + box.height / 2).round(),
  );
}

// A mouse's pointer event at a point.
web.Event _pointer(String type, ({int x, int y}) at, bool pressed) {
  final bubbles = !type.endsWith('enter') && !type.endsWith('leave');
  final button = type.endsWith('move') ? -1 : 0;
  final buttons = pressed ? 1 : 0;
  final detail = type == 'click' ? 1 : 0;
  if (!type.startsWith('pointer')) {
    return web.MouseEvent(
      type,
      web.MouseEventInit(
        bubbles: bubbles,
        cancelable: true,
        composed: true,
        clientX: at.x,
        clientY: at.y,
        button: button,
        buttons: buttons,
        detail: detail,
      ),
    );
  }
  return web.PointerEvent(
    type,
    web.PointerEventInit(
      bubbles: bubbles,
      cancelable: true,
      composed: true,
      clientX: at.x,
      clientY: at.y,
      button: button,
      buttons: buttons,
      detail: detail,
      pointerId: 1,
      pointerType: 'mouse',
      isPrimary: true,
      width: 1,
      height: 1,
      pressure: pressed ? 0.5 : 0,
    ),
  );
}

/// Clicks an element with a mouse: down, focus, up, then click. A disabled
/// form control gets the pointer events and nothing else, as in browsers.
Future<void> clickElement(web.Element el) async {
  withChangeSource(ChangeSource.mouse, () {
    final at = _center(el);
    final disabled =
        el.closest('button, input, select, textarea')?.matches(':disabled') ??
        false;
    final down = el.dispatchEvent(_pointer('pointerdown', at, true));
    if (!disabled &&
        el.dispatchEvent(_pointer('mousedown', at, true)) &&
        down) {
      final target = el.closest(focusableSelector) as web.HTMLElement?;
      if (target != null && !target.matches(':disabled')) target.focus();
    }
    el.dispatchEvent(_pointer('pointerup', at, false));
    if (!disabled) {
      el.dispatchEvent(_pointer('mouseup', at, false));
      el.dispatchEvent(_pointer('click', at, false));
    }
  });
  await settle();
}

/// Drags an element with a mouse onto another, [to], or by a distance, [by]:
/// down, moves in steps no longer than a drag's threshold, then up.
Future<void> dragElement(
  web.Element el, {
  web.Element? to,
  ({int x, int y})? by,
}) async {
  if ((to == null) == (by == null)) {
    throw ArgumentError('Drag to an element or by a distance, not both.');
  }
  final from = _center(el);
  final end = to != null ? _center(to) : (x: from.x + by!.x, y: from.y + by.y);
  void send(String type, ({int x, int y}) at, bool pressed) => withChangeSource(
    ChangeSource.mouse,
    () => el.dispatchEvent(_pointer(type, at, pressed)),
  );
  send('pointerdown', from, true);
  send('mousedown', from, true);
  await settle();
  final distance = math.sqrt(
    math.pow(end.x - from.x, 2) + math.pow(end.y - from.y, 2),
  );
  final steps = math.max(2, (distance / dragThreshold).ceil());
  for (var step = 1; step <= steps; step++) {
    final at = (
      x: (from.x + (end.x - from.x) * step / steps).round(),
      y: (from.y + (end.y - from.y) * step / steps).round(),
    );
    send('pointermove', at, true);
    send('mousemove', at, true);
  }
  await settle();
  send('pointerup', end, false);
  send('mouseup', end, false);
  await settle();
}
