// The patterns that open over the page: menu (with its menu button),
// dialog, alert dialog and combobox. Each checks the open popup and its
// trigger, drives its keys, and opens it again when a key closed it.
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'aria.dart';
import 'composite.dart';
import 'pattern_context.dart';
import 'pattern_lists.dart' show menuItemRoles, ownItems;

// Presses `key` on the trigger, and checks it opened the popup with focus inside.
Future<web.Element?> _reopen(
  PatternContext context,
  web.Element trigger,
  String key,
  List<String> roles,
  String source,
) async {
  if (context.doc.activeElement != trigger) return null;
  await context.press(key);
  final popup = popupOf(trigger, roles);
  if (popup == null || !isShown(popup)) {
    context.problem(
      trigger,
      '$key should open its ${roles.first} (APG $source).',
    );
    return null;
  }
  context.watch(popup);
  if (!popup.contains(context.doc.activeElement)) {
    context.problem(
      popup,
      'opened with $key, but focus stayed on ${describe(context.doc.activeElement)}; it moves into the ${roles.first} (APG $source).',
    );
  }
  return popup;
}

// Escape closes the popup and returns focus to its trigger.
Future<bool> _checkEscape(
  PatternContext context,
  web.Element popup,
  web.Element? trigger,
  String source,
) async {
  await context.press('Escape');
  final now =
      (popup.id.isNotEmpty ? context.doc.getElementById(popup.id) : null) ??
      popup;
  if (isShown(now)) {
    context.problem(popup, 'Escape should close it (APG $source).');
    return false;
  }
  final active = context.doc.activeElement;
  if (trigger != null && active != trigger) {
    context.problem(
      trigger,
      'focus should return here when Escape closes ${describe(popup)}, but went to ${describe(active)} (APG $source).',
    );
  }
  return true;
}

/// Menu: an open menu and its button, items with their states, arrows, Home and End, typeahead, Escape and Enter.
Future<void> menu(PatternContext context) async {
  final popup = findWidget(context, ['menu']);
  if (popup == null || !isShown(popup)) {
    context.problem(
      context.root,
      'has no open menu; open it before checking the menu pattern.',
    );
    return;
  }
  context.watch(popup);
  final trigger = triggerOf(popup);
  if (trigger != null) {
    context.watch(trigger);
    if (!const [
      'menu',
      'true',
    ].contains(trigger.getAttribute('aria-haspopup') ?? '')) {
      context.problem(
        trigger,
        'opens a menu, so it has aria-haspopup="menu" or "true" (APG menu button).',
      );
    }
    if (trigger.getAttribute('aria-expanded') != 'true') {
      context.problem(
        trigger,
        'has aria-expanded="true" while its menu is open (APG menu button).',
      );
    }
  }
  checkOwned(context, popup, menuItemRoles, 'menu');
  final items = ownItems(popup);
  if (items.isEmpty) {
    context.problem(
      popup,
      'owns no menuitem; a menu\'s items have role menuitem (APG menu).',
    );
  }
  for (final item in items) {
    final role = roleOf(item);
    final states = role == 'menuitemcheckbox'
        ? const ['true', 'false', 'mixed']
        : const ['true', 'false'];
    if (role != 'menuitem' &&
        !states.contains(item.getAttribute('aria-checked') ?? '')) {
      context.problem(
        item,
        'has no aria-checked; a $role says whether it\'s checked (APG menu).',
      );
    }
  }
  final composite = Composite(
    container: popup,
    items: () => ownItems(popup),
    noun: 'item',
    source: 'menu',
  );
  // Tab leaves a menu, so its items need no tab stop, but never more than one.
  checkTabStop(context, composite, required: false);
  final active = context.doc.activeElement;
  if (!popup.contains(active) &&
      !(active?.hasAttribute('aria-activedescendant') ?? false)) {
    context.problem(
      popup,
      'is open, but focus is on ${describe(active)}; opening a menu moves focus into it (APG menu button).',
    );
    return;
  }
  if (items.isEmpty) return;
  final arrows = arrowsFor(orientationOf(context, popup), isRtl(popup));
  final start =
      currentItem(context, composite) ??
      await expectStep(context, composite, arrows.next, true, null);
  await checkNavigation(
    context,
    composite,
    next: [arrows.next],
    previous: [arrows.previous],
    homeEnd: true,
  );
  await checkTypeahead(context, composite, arrows);
  await returnTo(context, composite, start, arrows);
  if (!await _checkEscape(context, popup, trigger, 'menu button') ||
      trigger == null) {
    return;
  }
  if (trigger.getAttribute('aria-expanded') == 'true') {
    context.problem(
      trigger,
      'still has aria-expanded="true" after its menu closed (APG menu button).',
    );
  }
  final reopened = await _reopen(context, trigger, 'Enter', [
    'menu',
  ], 'menu button');
  if (reopened != null) await _checkEnterActivates(context, reopened, trigger);
}

// Enter on a plain item activates it, which runs its action, and closes the
// menu with focus back on the button. The menu opens again after.
Future<void> _checkEnterActivates(
  PatternContext context,
  web.Element popup,
  web.Element trigger,
) async {
  final composite = Composite(
    container: popup,
    items: () => ownItems(popup),
    noun: 'item',
    source: 'menu',
  );
  web.Element? item;
  for (final el in composite.items()) {
    if (roleOf(el) == 'menuitem' &&
        !el.hasAttribute('aria-haspopup') &&
        !isDisabledElement(el)) {
      item = el;
      break;
    }
  }
  if (item == null) return;
  await returnTo(context, composite, item, (
    next: 'ArrowDown',
    previous: 'ArrowUp',
  ));
  if (currentItem(context, composite) != item) return;
  await context.press('Enter');
  if (isShown(popup)) {
    context.problem(
      item,
      'Enter should activate the item and close the menu (APG menu).',
    );
    return;
  }
  if (context.doc.activeElement != trigger) {
    context.problem(
      trigger,
      'focus should return here when an item\'s Enter closes the menu, but went to ${describe(context.doc.activeElement)} (APG menu button).',
    );
  } else {
    await _reopen(context, trigger, 'Enter', ['menu'], 'menu button');
  }
}

bool _isInert(web.Element el) => el.closest('[inert]') != null;

// The page, or a part of it: inert, or something to read or use, unlike a
// backdrop or a focus guard.
bool _isPage(web.Element el) =>
    !el.matches('script, style, template') &&
    (_isInert(el) ||
        (el.textContent ?? '').trim().isNotEmpty ||
        tabStops(el).isNotEmpty);

// A modal dialog makes the page behind it inert: its trigger, or without one,
// all the content beside it, or beside the nearest element around it that has
// content beside it, like the page beside a dialog's container.
bool _isPageInert(web.Element popup) {
  final trigger = triggerOf(popup);
  if (trigger != null) return _isInert(trigger);
  for (var node = popup; node.parentElement != null;) {
    final parent = node.parentElement!;
    final siblings = parent.children;
    final page = [
      for (var i = 0; i < siblings.length; i++)
        if (siblings.item(i)! != node && _isPage(siblings.item(i)!))
          siblings.item(i)!,
    ];
    if (page.isNotEmpty) return page.every(_isInert);
    node = parent;
  }
  return false;
}

// Dialog and alert dialog: a name, focus inside, and Escape. A modal one, one
// that makes the page behind it inert, also keeps Tab inside and needs
// `aria-modal="true"`. A non-modal one, like a popover with role dialog, lets
// Tab move on.
Future<void> _modal(PatternContext context, String role) async {
  final source = role == 'dialog' ? 'dialog (modal)' : 'alert dialog';
  final popup = findWidget(context, [role]);
  if (popup == null || !isShown(popup)) {
    context.problem(
      context.root,
      'has no open $role; open it before checking the $source pattern.',
    );
    return;
  }
  context.watch(popup);
  requireName(context, popup, source);
  if (role == 'alertdialog' && ids(popup, 'aria-describedby').isEmpty) {
    context.problem(
      popup,
      'has no aria-describedby; an alert dialog points it at its message (APG alert dialog).',
    );
  }
  bool inside() => popup.contains(context.doc.activeElement);
  if (!inside()) {
    context.problem(
      popup,
      'is open, but focus is on ${describe(context.doc.activeElement)}; opening a dialog moves focus into it (APG $source).',
    );
    return;
  }
  // A modal dialog keeps Tab and Shift+Tab inside, past the last stop and the
  // first; a non-modal one lets Tab move on, and focus comes back for Escape.
  final first = context.doc.activeElement as web.HTMLElement?;
  final pageInert = _isPageInert(popup);
  final stops = tabStops(popup).length;
  var trapped = true;
  for (final key in ['Tab', 'Shift+Tab']) {
    final from = context.doc.activeElement;
    var moved = false;
    for (var press = 0; press <= stops && trapped; press++) {
      await context.press(key);
      if (!inside()) trapped = false;
      if (context.doc.activeElement != from) moved = true;
    }
    if (trapped && !moved && stops > 1) {
      context.problem(
        popup,
        '$key keeps focus on ${describe(from)}; it moves through the dialog\'s $stops tab stops, wrapping at the ends (APG $source).',
      );
    }
  }
  final modal = pageInert || popup.getAttribute('aria-modal') == 'true';
  if (modal && !trapped) {
    context.problem(
      popup,
      'is modal, but Tab moved focus out of it, to ${describe(context.doc.activeElement)}; it wraps inside (APG $source).',
    );
  }
  if (modal &&
      popup.getAttribute('aria-modal') != 'true' &&
      !popup.isA<web.HTMLDialogElement>()) {
    context.problem(
      popup,
      'is modal but has no aria-modal="true", which tells screen readers the page behind it is inert (APG $source).',
    );
  }
  if (!inside()) first?.focus();
  final trigger = triggerOf(popup);
  if (await _checkEscape(context, popup, trigger, source) && trigger != null) {
    await _reopen(context, trigger, 'Enter', [role], source);
  }
}

/// Dialog (modal).
Future<void> dialog(PatternContext context) => _modal(context, 'dialog');

/// Alert dialog.
Future<void> alertdialog(PatternContext context) =>
    _modal(context, 'alertdialog');

/// Combobox: a name and aria-expanded, Down opening its popup, Down and Up moving the active option, and Escape.
Future<void> combobox(PatternContext context) async {
  final box = findWidget(context, ['combobox']);
  if (box == null) {
    context.problem(
      context.root,
      'has no element with role combobox, so it isn\'t a combobox.',
    );
    return;
  }
  requireName(context, box, 'combobox');
  bool expanded() => box.getAttribute('aria-expanded') == 'true';
  if (!const [
    'true',
    'false',
  ].contains(box.getAttribute('aria-expanded') ?? '')) {
    context.problem(
      box,
      'has no aria-expanded; a combobox says whether its popup is open, "true" or "false" (APG combobox).',
    );
  }
  if (!tabStops(box).contains(box)) {
    context.problem(
      box,
      'isn\'t a tab stop; a combobox takes Tab (APG combobox).',
    );
  }
  final wasOpen = expanded();
  final initialPopup = wasOpen
      ? popupOf(box, ['listbox', 'grid', 'tree', 'dialog'])
      : null;
  // An inline list such as Command has no Escape key to close it.
  final alwaysOpen =
      initialPopup != null &&
      isShown(initialPopup) &&
      initialPopup.closest('[popover],dialog') ==
          box.closest('[popover],dialog');
  await context.focus(box);
  if (!expanded()) await context.press('ArrowDown');
  if (!expanded()) {
    context.problem(
      box,
      'ArrowDown should open its popup, with aria-expanded="true" (APG combobox).',
    );
    return;
  }
  final popup = popupOf(box, ['listbox', 'grid', 'tree', 'dialog']);
  if (popup == null || !isShown(popup)) {
    context.problem(
      box,
      'is expanded, but its aria-controls names no open listbox, grid, tree or dialog (APG combobox).',
    );
    return;
  }
  context.watch(popup);
  final kind = roleOf(popup);
  // A combobox's popup is a listbox unless aria-haspopup says otherwise (ARIA: combobox).
  if (kind != 'listbox' && box.getAttribute('aria-haspopup') != kind) {
    context.problem(
      box,
      'controls a $kind, so it has aria-haspopup="$kind"; only a listbox popup goes without it (APG combobox).',
    );
  }
  if (kind == 'listbox') await _checkActiveOption(context, box, popup);
  if (alwaysOpen) return;
  await context.press('Escape');
  if (expanded()) {
    context.problem(box, 'Escape should close its popup (APG combobox).');
  }
  if (context.doc.activeElement != box) {
    context.problem(
      box,
      'focus stays here when Escape closes the popup, but went to ${describe(context.doc.activeElement)} (APG combobox).',
    );
  }
  if (wasOpen && !expanded()) await context.press('ArrowDown');
}

// With a listbox popup, DOM focus stays on the combobox while Down and Up move
// the active option, which aria-activedescendant names.
Future<void> _checkActiveOption(
  PatternContext context,
  web.Element box,
  web.Element popup,
) async {
  final composite = Composite(
    container: popup,
    items: () => withRole(popup, ['option']),
    noun: 'option',
    source: 'combobox',
  );
  if (composite.items().isEmpty) return;
  bool stays(String key) {
    if (context.doc.activeElement != box) {
      context.problem(
        box,
        '$key moved DOM focus to ${describe(context.doc.activeElement)}; it stays on the combobox, with aria-activedescendant naming the option (APG combobox).',
      );
    }
    return context.doc.activeElement == box;
  }

  if (currentItem(context, composite) == null) {
    await context.press('ArrowDown');
    if (!stays('ArrowDown')) return;
  }
  if (currentItem(context, composite) == null) {
    context.problem(
      box,
      'ArrowDown should make an option active, with aria-activedescendant (APG combobox).',
    );
    return;
  }
  await expectStep(context, composite, 'ArrowDown', true, null);
  if (!stays('ArrowDown')) return;
  await expectStep(context, composite, 'ArrowUp', false, null);
  stays('ArrowUp');
}
