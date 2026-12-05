// Moving through a composite widget's items with keys, as the APG patterns
// describe it: one tab stop, arrows to the next and previous item, Home and
// End, and typeahead, each checked after its key.
import 'package:universal_web/web.dart' as web;

import 'aria.dart';
import 'pattern_context.dart';

/// A composite widget: its container, its items as they are now, and how problems name them.
class Composite {
  const Composite({
    required this.container,
    required this.items,
    required this.noun,
    required this.source,
  });
  final web.Element container;
  final List<web.Element> Function() items;

  /// What an item is called in a problem, like "option".
  final String noun;

  /// The APG pattern a problem cites, like "listbox".
  final String source;
}

/// The item that has focus: the focused one, or the one `aria-activedescendant` names.
web.Element? currentItem(PatternContext context, Composite composite) {
  final active = context.doc.activeElement;
  final items = composite.items();
  final descendant = active?.getAttribute('aria-activedescendant');
  if (descendant != null && descendant.isNotEmpty) {
    for (final item in items) {
      if (item.id == descendant) return item;
    }
    return null;
  }
  if (active == null) return null;
  for (final item in items) {
    if (item == active) return item;
  }
  // The innermost item holding focus, since a tree's items hold their children.
  web.Element? holding;
  for (final item in items) {
    if (item.contains(active)) holding = item;
  }
  return holding;
}

int _indexOf(List<web.Element> items, web.Element? item) =>
    item == null ? -1 : items.indexOf(item);

typedef _Scan = ({List<web.Element> passed, bool reached});

// The items from `start` one way up to the first enabled one. Disabled items
// on the way count too, since some patterns keep them focusable.
_Scan scan(List<web.Element> items, int start, int step) {
  final passed = <web.Element>[];
  for (var index = start; index >= 0 && index < items.length; index += step) {
    passed.add(items[index]);
    if (!isDisabledElement(items[index])) {
      return (passed: passed, reached: true);
    }
  }
  return (passed: passed, reached: false);
}

// Where a key may move focus from `index`: the next item one way, and past
// the end, the first item from the other end when it wraps, the same item
// when it doesn't, or either when the pattern leaves it open.
List<web.Element> _stepTargets(
  List<web.Element> items,
  int index,
  bool forward,
  bool? wraps,
) {
  final step = forward ? 1 : -1;
  final ahead = scan(items, index + step, step);
  if (ahead.reached) return ahead.passed;
  final around = scan(items, forward ? 0 : items.length - 1, step).passed;
  final stays = [items[index], ...ahead.passed];
  if (wraps == true) return [...ahead.passed, ...around];
  if (wraps == false) return stays;
  return [...stays, ...around];
}

void checkTabStop(
  PatternContext context,
  Composite composite, {
  bool required = true,
}) {
  final container = composite.container;
  final stops = tabStops(container);
  if (stops.length > 1) {
    context.problem(
      container,
      'has ${stops.length} tab stops (${stops.map(describe).join(', ')}); a composite has one, and arrows move within it (APG ${composite.source}).',
    );
  } else if (stops.isEmpty && required) {
    context.problem(
      container,
      'has no tab stop; one ${composite.noun} takes Tab, or the ${roleOf(container)} itself with aria-activedescendant (APG ${composite.source}).',
    );
  } else if (stops.length == 1 &&
      container.hasAttribute('aria-activedescendant') &&
      stops.first != container) {
    context.problem(
      stops.first,
      'takes Tab, but with aria-activedescendant the ${roleOf(container)} itself is the tab stop (APG ${composite.source}).',
    );
  }
}

/// Focuses the composite's tab stop, as Tab would, and returns the item that has focus.
Future<web.Element?> enter(PatternContext context, Composite composite) async {
  final stops = tabStops(composite.container);
  web.Element? stop = stops.isEmpty ? null : stops.first;
  if (stop == null) {
    for (final item in composite.items()) {
      if (!isDisabledElement(item)) {
        stop = item;
        break;
      }
    }
  }
  if (stop == null) throw stopped;
  await context.focus(stop);
  return currentItem(context, composite);
}

/// Presses a key and checks focus moved to one of `allowed`, which `expected` describes.
Future<web.Element> expectMove(
  PatternContext context,
  Composite composite,
  String key,
  List<web.Element> allowed,
  String expected,
) async {
  final from = currentItem(context, composite);
  await context.press(key);
  final to = currentItem(context, composite);
  if (to != null && allowed.contains(to)) return to;
  final outcome = to == null
      ? 'focus went to ${describe(context.doc.activeElement)}, outside the ${composite.noun}s'
      : to == from
      ? 'focus stayed'
      : 'focus went to ${describe(to)}';
  context.problem(
    from ?? composite.container,
    '$key should move focus to $expected, ${describe(allowed.isEmpty ? null : allowed.first)}, but $outcome (APG ${composite.source}).',
  );
  // Every later key would start from outside the composite.
  if (to == null) throw stopped;
  return to;
}

/// Presses a key that moves one item forward or back, and checks it did.
Future<web.Element> expectStep(
  PatternContext context,
  Composite composite,
  String key,
  bool forward,
  bool? wraps,
) {
  final items = composite.items();
  final from = currentItem(context, composite);
  final index = _indexOf(items, from);
  final allowed = index < 0
      ? scan(items, 0, 1).passed
      : _stepTargets(items, index, forward, wraps);
  final atEnd =
      index >= 0 &&
      !scan(items, index + (forward ? 1 : -1), forward ? 1 : -1).reached;
  final expected = index < 0
      ? 'the first ${composite.noun}'
      : 'the ${forward ? 'next' : 'previous'} ${composite.noun}';
  return expectMove(
    context,
    composite,
    key,
    allowed,
    atEnd && wraps == true ? '$expected, wrapping around' : expected,
  );
}

/// Checks the arrows, and Home and End where the pattern has them: from the
/// item that has focus, forward and back, then past both ends. Returns the
/// item focus started on, for `returnTo`.
Future<web.Element?> checkNavigation(
  PatternContext context,
  Composite composite, {
  required List<String> next,
  required List<String> previous,
  bool? wraps,
  required bool homeEnd,
  void Function(String key, web.Element item)? onMove,
}) async {
  final start = currentItem(context, composite);
  final items = composite.items();
  if (items.length < 2) return start;
  Future<void> step(String key, bool forward) async {
    final to = await expectStep(context, composite, key, forward, wraps);
    onMove?.call(key, to);
  }

  Future<void> jump(String key) async {
    final all = composite.items();
    final allowed = key == 'Home'
        ? scan(all, 0, 1).passed
        : scan(all, all.length - 1, -1).passed;
    final to = await expectMove(
      context,
      composite,
      key,
      allowed,
      'the ${key == 'Home' ? 'first' : 'last'} ${composite.noun}',
    );
    onMove?.call(key, to);
  }

  if (homeEnd) await jump('Home');
  for (final key in next) {
    await step(key, true);
  }
  for (final key in previous) {
    await step(key, false);
  }
  if (homeEnd) {
    await jump('End');
  } else {
    // Walks to the last item, a step at a time.
    for (var guard = items.length; guard > 0; guard--) {
      final all = composite.items();
      final index = _indexOf(all, currentItem(context, composite));
      if (!scan(all, index + 1, 1).reached) break;
      await step(next.first, true);
    }
  }
  // Past the end, then back.
  await step(next.first, true);
  await step(previous.first, false);
  return start;
}

/// Moves focus back to `target` with the arrows, which also restores a selection that follows focus.
Future<void> returnTo(
  PatternContext context,
  Composite composite,
  web.Element? target,
  Arrows arrows,
) async {
  if (target == null) return;
  for (var guard = composite.items().length * 2; guard > 0; guard--) {
    final items = composite.items();
    final current = currentItem(context, composite);
    if (current == null || current == target || !items.contains(target)) {
      return;
    }
    await context.press(
      items.indexOf(target) > items.indexOf(current)
          ? arrows.next
          : arrows.previous,
    );
  }
}

String _initialOf(web.Element el) {
  final name = accessibleName(el);
  return name.isEmpty ? '' : name[0].toLowerCase();
}

final _initial = RegExp(r'^[a-z0-9]$');

/// Types the first letter of an item's name, which only that item starts
/// with, and checks focus moved to it. When the focused item is the only one,
/// an arrow moves off it first.
Future<void> checkTypeahead(
  PatternContext context,
  Composite composite,
  Arrows arrows,
) async {
  final items = composite.items();
  final unique = [
    for (final item in items)
      if (!isDisabledElement(item) &&
          _initial.hasMatch(_initialOf(item)) &&
          items
                  .where((other) => _initialOf(other) == _initialOf(item))
                  .length ==
              1)
        item,
  ];
  final index = _indexOf(items, currentItem(context, composite));
  if (unique.length == 1 && index >= 0 && unique.first == items[index]) {
    await context.press(
      index < items.length - 1 ? arrows.next : arrows.previous,
    );
  }
  final from = currentItem(context, composite);
  web.Element? target;
  for (final item in unique) {
    if (item != from) {
      target = item;
      break;
    }
  }
  if (target == null) return;
  final letter = _initialOf(target);
  await context.press(letter);
  if (currentItem(context, composite) == target) return;
  context.problem(
    from ?? composite.container,
    'typing "$letter" should move focus to ${describe(target)}, the ${composite.noun} whose name starts with it (APG ${composite.source}: type-ahead).',
  );
}
