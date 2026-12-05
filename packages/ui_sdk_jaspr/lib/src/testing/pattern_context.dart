// What every pattern check shares: the problems found so far, keys pressed
// the way a person presses them and checked after each one, and the static
// rules several patterns hold, like names, orientation and owned roles.
import 'dart:collection';

import 'package:universal_web/web.dart' as web;

import 'aria.dart';
import 'input.dart';

/// Thrown to stop pressing keys once the rest would mean nothing, like after
/// focus falls to the body, where every later key would go.
class Stopped implements Exception {
  const Stopped();
  @override
  String toString() => 'checkPattern stopped pressing keys.';
}

const stopped = Stopped();

// The orientation a role has when `aria-orientation` doesn't say.
const _defaultOrientation = {
  'listbox': 'vertical',
  'menu': 'vertical',
  'menubar': 'horizontal',
  'scrollbar': 'vertical',
  'slider': 'horizontal',
  'tablist': 'horizontal',
  'toolbar': 'horizontal',
  'tree': 'vertical',
};

// Widget roles a composite may not hold besides its own items, like a button in a listbox.
const _widgetRoles = {
  'button',
  'checkbox',
  'combobox',
  'gridcell',
  'link',
  'menuitem',
  'menuitemcheckbox',
  'menuitemradio',
  'option',
  'radio',
  'slider',
  'switch',
  'tab',
  'textbox',
  'treeitem',
};

/// What every pattern check receives.
class PatternContext {
  PatternContext(this.root) : doc = root.ownerDocument! {
    _watched.add(root);
  }

  final web.Element root;
  final web.Document doc;
  final problems = LinkedHashSet<String>();
  // Where id references are checked after every key: the root, and popups that render elsewhere.
  final _watched = <web.Element>[];

  /// Records a problem with an element, once.
  void problem(web.Element? el, String rule) =>
      problems.add('${describe(el)}: $rule');

  void checkReferences() {
    for (final scope in _watched) {
      for (final (:el, :attribute, :id) in danglingReferences(scope)) {
        problem(
          el,
          '$attribute points at "$id", which isn\'t in the page; every id reference names a real element (ARIA).',
        );
      }
    }
  }

  /// Presses a key on the focused element, then checks focus wasn't lost or hidden.
  Future<void> press(String key) async {
    final before = doc.activeElement;
    await pressKeys(doc, [key]);
    final after = doc.activeElement;
    if (after == null || after == doc.body || after == doc.documentElement) {
      problem(
        before,
        'after $key, focus fell to the body; a key never loses focus (APG: keyboard interface).',
      );
      throw stopped;
    }
    if (isUnreachable(after)) {
      problem(
        after,
        'after $key, focus is inside aria-hidden or inert content, where a screen reader can\'t follow it.',
      );
    }
    checkReferences();
  }

  /// Focuses an element, as Tab or a script would, and waits for what that schedules.
  Future<void> focus(web.Element el) async {
    (el as web.HTMLElement).focus();
    await settle();
    final active = doc.activeElement;
    if (active != null && active != doc.body) return;
    problem(el, 'can\'t take focus.');
    throw stopped;
  }

  /// Checks id references in a popup that renders outside the root too.
  void watch(web.Element el) {
    if (!_watched.contains(el)) _watched.add(el);
  }
}

/// The pattern's element: the root, one inside it, or a popup its root or a part of it controls.
web.Element? findWidget(PatternContext context, List<String> roles) {
  final root = context.root;
  if (roles.contains(roleOf(root))) return root;
  final inside = withRole(root, roles);
  if (inside.isNotEmpty) return inside.first;
  for (final el in [root, ...queryAll(root, '[aria-controls]')]) {
    for (final id in ids(el, 'aria-controls')) {
      final popup = byId(el, id);
      if (popup != null && roles.contains(roleOf(popup))) return popup;
    }
  }
  return null;
}

void requireName(PatternContext context, web.Element el, String source) {
  if (accessibleName(el).isEmpty) {
    context.problem(
      el,
      'has no accessible name; give it aria-label or aria-labelledby (APG $source).',
    );
  }
}

/// The orientation assistive technology reads, from `aria-orientation` or
/// the role's default. A `data-orientation` that says otherwise is a problem.
String orientationOf(PatternContext context, web.Element el) {
  final fallback = _defaultOrientation[roleOf(el)];
  final aria = el.getAttribute('aria-orientation');
  final laidOut = el.getAttribute('data-orientation');
  final read = aria == 'horizontal' || aria == 'vertical'
      ? aria!
      : (fallback ?? 'vertical');
  if (laidOut != null &&
      laidOut.isNotEmpty &&
      fallback != null &&
      laidOut != read) {
    context.problem(
      el,
      'is $laidOut (data-orientation) but tells assistive technology it\'s $read; set aria-orientation="$laidOut" (ARIA: aria-orientation).',
    );
  }
  return read;
}

/// The arrows that move forward and back along an orientation.
typedef Arrows = ({String next, String previous});

/// The arrows along an orientation. Horizontal ones swap right to left.
Arrows arrowsFor(String orientation, bool rtl) {
  if (orientation == 'vertical') {
    return (next: 'ArrowDown', previous: 'ArrowUp');
  }
  return rtl
      ? (next: 'ArrowLeft', previous: 'ArrowRight')
      : (next: 'ArrowRight', previous: 'ArrowLeft');
}

/// Flags widgets inside a composite that it can't own, like a button in a listbox.
void checkOwned(
  PatternContext context,
  web.Element container,
  List<String> allowed,
  String source,
) {
  for (final el in queryAll(container, '*')) {
    final role = roleOf(el);
    if (!_widgetRoles.contains(role) ||
        allowed.contains(role) ||
        isGone(el) ||
        isUnreachable(el)) {
      continue;
    }
    context.problem(
      el,
      'is a $role inside a ${roleOf(container)}, which owns only ${allowed.join(' and ')} elements (APG $source).',
    );
  }
}

/// The element whose `aria-controls` names a popup, outside the popup itself.
web.Element? triggerOf(web.Element popup) {
  final id = popup.id;
  if (id.isEmpty) return null;
  for (final el in queryAll(popup.getRootNode(), '[aria-controls]')) {
    if (!popup.contains(el) && ids(el, 'aria-controls').contains(id)) {
      return el;
    }
  }
  return null;
}

/// The popup with one of `roles` that an element's `aria-controls` names.
web.Element? popupOf(web.Element el, List<String> roles) {
  for (final id in ids(el, 'aria-controls')) {
    final popup = byId(el, id);
    if (popup != null && roles.contains(roleOf(popup))) return popup;
  }
  return null;
}

/// Whether a popup is open: rendered, and not hidden by `hidden` or `display: none`.
bool isShown(web.Element? el) =>
    el != null && !isGone(el) && !isUndisplayed(el);
