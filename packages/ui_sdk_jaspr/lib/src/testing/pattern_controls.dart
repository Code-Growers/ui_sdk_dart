// The patterns built from single controls: disclosure, accordion, switch,
// checkbox and slider. Each checks every control in the root, then presses
// its keys and presses them again to put the state back.
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'aria.dart';
import 'pattern_context.dart';

// Every element in the root, itself included, with one of `roles`.
List<web.Element> _controls(PatternContext context, List<String> roles) => [
  for (final el in [context.root, ...withRole(context.root, roles)])
    if (roles.contains(roleOf(el)) && !isGone(el)) el,
];

// Presses `key` on `el` and checks its state changed, then presses it until
// the state is back, up to `cycle` presses for a state with more than two
// values. A read-only control keeps its state instead.
Future<void> _checkToggles(
  PatternContext context,
  web.Element el,
  String key,
  String Function() state, {
  required String name,
  required String source,
  int cycle = 2,
}) async {
  await context.focus(el);
  final before = state();
  await context.press(key);
  if (isReadOnly(el)) {
    if (state() != before) {
      context.problem(
        el,
        '$key changed $name from "$before", but aria-readonly="true" says it can\'t change (ARIA: aria-readonly).',
      );
    }
    return;
  }
  if (state() == before) {
    context.problem(
      el,
      '$key should change $name from "$before" (APG $source).',
    );
    return;
  }
  for (var press = 1; press < cycle && state() != before; press++) {
    await context.press(key);
  }
  // The APG leaves it to the page whether Space gives a checkbox its mixed state back.
  if (state() != before && before != 'mixed') {
    context.problem(
      el,
      '$key again should change $name back to "$before" (APG $source).',
    );
  }
}

/// Disclosure: named buttons with aria-expanded, which Enter and Space toggle.
Future<void> disclosure(PatternContext context) async {
  final buttons = [
    for (final el in [
      context.root,
      ...queryAll(context.root, '[aria-expanded]'),
    ])
      if (el.hasAttribute('aria-expanded') && !isGone(el)) el,
  ];
  if (buttons.isEmpty) {
    context.problem(
      context.root,
      'has no button with aria-expanded, so it isn\'t a disclosure (APG disclosure).',
    );
    return;
  }
  for (final button in buttons) {
    if (roleOf(button) != 'button') {
      context.problem(
        button,
        'shows and hides content, so it\'s a button (APG disclosure).',
      );
    }
    requireName(context, button, 'disclosure');
    if (!hasBoolean(button, 'aria-expanded')) {
      context.problem(
        button,
        'has aria-expanded "${button.getAttribute('aria-expanded')}"; it\'s "true" or "false" (APG disclosure).',
      );
    }
  }
  final enabled = buttons.where((el) => !isDisabledElement(el));
  if (enabled.isEmpty) return;
  final button = enabled.first;
  String expanded() => button.getAttribute('aria-expanded') ?? '';
  for (final key in ['Enter', 'Space']) {
    await _checkToggles(
      context,
      button,
      key,
      expanded,
      name: 'aria-expanded',
      source: 'disclosure',
    );
  }
}

/// Accordion: header buttons in headings, with aria-expanded and aria-controls, which Enter and Space toggle.
Future<void> accordion(PatternContext context) async {
  final buttons = withRole(context.root, [
    'button',
  ]).where((el) => el.hasAttribute('aria-expanded')).toList();
  if (buttons.isEmpty) {
    context.problem(
      context.root,
      'has no header button with aria-expanded, so it isn\'t an accordion (APG accordion).',
    );
    return;
  }
  for (final button in buttons) {
    requireName(context, button, 'accordion');
    final heading = button.closest('h1, h2, h3, h4, h5, h6, [role=heading]');
    if (heading == null || !context.root.contains(heading)) {
      context.problem(
        button,
        'sits in no heading; each header button is wrapped in an element with role heading (APG accordion).',
      );
    } else if (heading.getAttribute('role') == 'heading' &&
        !heading.hasAttribute('aria-level')) {
      context.problem(
        heading,
        'is a heading without aria-level (APG accordion).',
      );
    }
    if (!hasBoolean(button, 'aria-expanded')) {
      context.problem(
        button,
        'has aria-expanded "${button.getAttribute('aria-expanded')}"; it\'s "true" or "false" (APG accordion).',
      );
    }
    if (button.getAttribute('aria-expanded') != 'true') continue;
    final controls = ids(button, 'aria-controls');
    final panel = controls.isEmpty ? null : byId(button, controls.first);
    if (panel == null) {
      context.problem(
        button,
        'is expanded but names no panel with aria-controls (APG accordion).',
      );
    } else if (roleOf(panel) == 'region' &&
        ids(panel, 'aria-labelledby').isEmpty) {
      context.problem(
        panel,
        'is a region without aria-labelledby; it\'s labelled by its header button (APG accordion).',
      );
    }
  }
  // A collapsed header, whose Enter can always expand it.
  web.Element? button;
  for (final el in buttons) {
    if (el.getAttribute('aria-expanded') == 'false' && !isDisabledElement(el)) {
      button = el;
      break;
    }
  }
  if (button == null) {
    for (final el in buttons) {
      if (!isDisabledElement(el)) {
        button = el;
        break;
      }
    }
  }
  if (button == null) return;
  for (final key in ['Enter', 'Space']) {
    await _checkAccordionKey(context, buttons, button, key);
  }
}

// Presses `key` on a header button and checks it toggled. Then puts every
// header back as it was, which a single-panel accordion may have changed too.
Future<void> _checkAccordionKey(
  PatternContext context,
  List<web.Element> buttons,
  web.Element button,
  String key,
) async {
  final before = [for (final el in buttons) el.getAttribute('aria-expanded')];
  await context.focus(button);
  await context.press(key);
  if (button.getAttribute('aria-expanded') == before[buttons.indexOf(button)]) {
    context.problem(
      button,
      '$key should toggle its panel, aria-expanded (APG accordion).',
    );
  }
  for (var index = 0; index < buttons.length; index++) {
    final el = buttons[index];
    if (el.getAttribute('aria-expanded') == before[index] ||
        isDisabledElement(el)) {
      continue;
    }
    await context.focus(el);
    await context.press('Enter');
  }
}

/// Switch: a name and aria-checked "true" or "false", which Space toggles.
Future<void> switchPattern(PatternContext context) async {
  final switches = _controls(context, ['switch']);
  if (switches.isEmpty) {
    context.problem(
      context.root,
      'has no element with role switch, so it isn\'t a switch (APG switch).',
    );
    return;
  }
  for (final control in switches) {
    requireName(context, control, 'switch');
    if (!const ['true', 'false'].contains(checkedOf(control))) {
      context.problem(
        control,
        'has no aria-checked; a switch is on, "true", or off, "false" (APG switch).',
      );
    }
  }
  for (final control in switches.where((el) => !isDisabledElement(el))) {
    await _checkToggles(
      context,
      control,
      'Space',
      () => checkedOf(control),
      name: 'aria-checked',
      source: 'switch',
    );
  }
}

/// Checkbox: a name and aria-checked "true", "false" or "mixed", which Space toggles.
Future<void> checkbox(PatternContext context) async {
  final boxes = _controls(context, ['checkbox']);
  if (boxes.isEmpty) {
    context.problem(
      context.root,
      'has no element with role checkbox, so it isn\'t a checkbox (APG checkbox).',
    );
    return;
  }
  for (final box in boxes) {
    requireName(context, box, 'checkbox');
    if (!const ['true', 'false', 'mixed'].contains(checkedOf(box))) {
      context.problem(
        box,
        'has no aria-checked; a checkbox is "true", "false" or "mixed" (APG checkbox).',
      );
    }
  }
  // A mixed checkbox may come back to mixed in three presses, as in the APG's example.
  for (final box in boxes.where((el) => !isDisabledElement(el))) {
    await _checkToggles(
      context,
      box,
      'Space',
      () => checkedOf(box),
      name: 'aria-checked',
      source: 'checkbox',
      cycle: 3,
    );
  }
}

/// Slider: a name and aria-valuenow, arrows that raise and lower it, and Home and End to its bounds.
Future<void> slider(PatternContext context) async {
  final sliders = _controls(context, ['slider']);
  if (sliders.isEmpty) {
    context.problem(
      context.root,
      'has no element with role slider, so it isn\'t a slider (APG slider).',
    );
    return;
  }
  for (final thumb in sliders) {
    if (accessibleName(thumb).isEmpty) {
      context.problem(
        thumb,
        'has no accessible name; each slider thumb has its own aria-label or aria-labelledby (APG slider).',
      );
    }
    if (!thumb.isA<web.HTMLInputElement>() &&
        !thumb.hasAttribute('aria-valuenow')) {
      context.problem(
        thumb,
        'has no aria-valuenow, the value a screen reader reads (APG slider).',
      );
    }
    orientationOf(context, thumb);
  }
  for (final thumb in sliders.where((el) => !isDisabledElement(el))) {
    await _checkSliderKeys(context, thumb);
  }
}

Future<void> _checkSliderKeys(PatternContext context, web.Element thumb) async {
  final input = thumb.isA<web.HTMLInputElement>()
      ? thumb as web.HTMLInputElement
      : null;
  double value() =>
      numberOf(thumb.getAttribute('aria-valuenow') ?? input?.value);
  double min() => numberOf(
    thumb.getAttribute('aria-valuemin') ??
        (input != null && input.min.isNotEmpty ? input.min : '0'),
  );
  double max() => numberOf(
    thumb.getAttribute('aria-valuemax') ??
        (input != null && input.max.isNotEmpty ? input.max : '100'),
  );
  final vertical = orientationOf(context, thumb) == 'vertical';
  final (increase, decrease) = vertical
      ? ('ArrowUp', 'ArrowDown')
      : isRtl(thumb)
      ? ('ArrowLeft', 'ArrowRight')
      : ('ArrowRight', 'ArrowLeft');
  Future<void> expectChange(String key, bool up) async {
    final before = value();
    await context.press(key);
    final after = value();
    if (up ? after > before : after < before) return;
    context.problem(
      thumb,
      '$key should ${up ? 'raise' : 'lower'} the value from ${formatNumber(before)}, but it\'s ${formatNumber(after)} (APG slider).',
    );
  }

  await context.focus(thumb);
  final start = value();
  if (isReadOnly(thumb)) {
    final key = start >= max() ? decrease : increase;
    await context.press(key);
    if (value() != start) {
      context.problem(
        thumb,
        '$key changed the value from ${formatNumber(start)} to ${formatNumber(value())}, but aria-readonly="true" says it can\'t change (ARIA: aria-readonly).',
      );
    }
    return;
  }
  // Up raises in either orientation. At the maximum, each pair lowers first.
  final pairs = vertical
      ? [(increase, decrease)]
      : [('ArrowUp', 'ArrowDown'), (increase, decrease)];
  for (final (up, down) in pairs) {
    final atMax = value() >= max();
    await expectChange(atMax ? down : up, !atMax);
    await expectChange(atMax ? up : down, atMax);
  }
  await context.press('End');
  if (value() != max()) {
    context.problem(
      thumb,
      'End should set the value to its maximum, ${formatNumber(max())}, but it\'s ${formatNumber(value())} (APG slider).',
    );
  }
  await context.press('Home');
  if (value() != min()) {
    context.problem(
      thumb,
      'Home should set the value to its minimum, ${formatNumber(min())}, but it\'s ${formatNumber(value())} (APG slider).',
    );
  }
  // Back to where it started, from the nearer end, a page at a time, then a step at a time.
  if (max() - start < start - min()) await context.press('End');
  await _pressToward(
    context,
    value,
    start,
    value() < start ? 'PageUp' : 'PageDown',
  );
  await _pressToward(
    context,
    value,
    start,
    value() < start ? increase : decrease,
  );
}

// Presses `key` while it moves the value toward `target`, as many times as
// the first press's move fits in the distance.
Future<void> _pressToward(
  PatternContext context,
  double Function() value,
  double target,
  String key,
) async {
  final below = value() < target;
  final distance = (target - value()).abs();
  var presses = 1;
  for (var press = 0; press < presses && value() != target; press++) {
    final before = value();
    await context.press(key);
    final moved = below ? value() - before : before - value();
    if (moved <= 0) return;
    // Fractional steps can divide to just under a whole number, like 0.3 / 0.1.
    if (press == 0) {
      final fits = distance / moved + 1e-9;
      presses = fits.isFinite ? fits.floor() : 0;
    }
  }
}
