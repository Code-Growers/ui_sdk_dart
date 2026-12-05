// The composite patterns whose items sit in one list: listbox, tabs, radio
// group, toolbar, menubar and tree view. Each checks its roles and states,
// then drives its keys from the tab stop and puts focus back where it was.
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'aria.dart';
import 'composite.dart';
import 'pattern_context.dart';

bool _isSelected(web.Element el) =>
    el.getAttribute('aria-selected') == 'true' ||
    el.getAttribute('aria-checked') == 'true';

bool _isChecked(web.Element el) => checkedOf(el) == 'true';

void _missing(PatternContext context, String roles, String pattern) =>
    context.problem(
      context.root,
      'has no element with role $roles, so it isn\'t a $pattern.',
    );

web.Element? _first(Iterable<web.Element> items) =>
    items.isEmpty ? null : items.first;

/// Listbox: options with aria-selected, one tab stop, arrows, Home and End, selection and typeahead.
Future<void> listbox(PatternContext context) async {
  final box = findWidget(context, ['listbox']);
  if (box == null) return _missing(context, 'listbox', 'listbox');
  context.watch(box);
  requireName(context, box, 'listbox');
  checkOwned(context, box, ['option'], 'listbox');
  final multiple = box.getAttribute('aria-multiselectable') == 'true';
  final options = withRole(box, ['option']);
  if (options.isEmpty) {
    context.problem(
      box,
      'owns no option; a listbox\'s items have role option (APG listbox).',
    );
  }
  for (final option in options) {
    if (!option.hasAttribute('aria-selected') &&
        !(multiple && option.hasAttribute('aria-checked'))) {
      context.problem(
        option,
        'has no aria-selected; a selectable option says whether it\'s selected, "true" or "false" (APG listbox).',
      );
    }
  }
  final selected = options.where(_isSelected).toList();
  if (!multiple && selected.length > 1) {
    context.problem(
      box,
      'has ${selected.length} selected options without aria-multiselectable="true" (APG listbox).',
    );
  }
  final composite = Composite(
    container: box,
    items: () => withRole(box, ['option']),
    noun: 'option',
    source: 'listbox',
  );
  final arrows = arrowsFor(orientationOf(context, box), isRtl(box));
  // A combobox's popup is reached from the combobox, which is the tab stop,
  // and choosing an option there closes it.
  final owner = triggerOf(box);
  final popup = owner != null && roleOf(owner) == 'combobox';
  checkTabStop(context, composite, required: !popup);
  if (options.length < 2) return;
  await enter(context, composite);
  final start = await checkNavigation(
    context,
    composite,
    next: [arrows.next],
    previous: [arrows.previous],
    homeEnd: true,
  );
  final readOnly =
      box.getAttribute('aria-readonly') == 'true' || isDisabledElement(box);
  if (!readOnly && (multiple || !popup)) {
    await _checkSpaceSelects(context, composite, arrows, multiple);
  }
  await checkTypeahead(context, composite, arrows);
  await returnTo(context, composite, start, arrows);
}

// Space selects the focused option, or toggles it in a multi-select listbox,
// when selection doesn't follow focus already. Puts the selection back after.
Future<void> _checkSpaceSelects(
  PatternContext context,
  Composite composite,
  Arrows arrows,
  bool multiple,
) async {
  final before = composite.items().where(_isSelected).toList();
  var option = currentItem(context, composite);
  if (option != null && (_isSelected(option) || isDisabledElement(option))) {
    await context.press(arrows.next);
    option = currentItem(context, composite);
  }
  if (option == null || _isSelected(option) || isDisabledElement(option)) {
    return;
  }
  await context.press('Space');
  if (!_isSelected(option)) {
    context.problem(
      option,
      'Space should select the focused option (APG listbox).',
    );
    return;
  }
  if (multiple) {
    await context.press('Space');
  } else if (before.isNotEmpty) {
    await returnTo(context, composite, before.first, arrows);
    if (!_isSelected(before.first)) await context.press('Space');
  }
}

/// Tabs: tabs with aria-selected, linked to their panels, one tab stop, wrapping arrows and activation.
Future<void> tabs(PatternContext context) async {
  final list = findWidget(context, ['tablist']);
  if (list == null) return _missing(context, 'tablist', 'tabs');
  requireName(context, list, 'tabs');
  checkOwned(context, list, ['tab'], 'tabs');
  final all = withRole(list, ['tab']);
  if (all.isEmpty) {
    context.problem(
      list,
      'owns no tab; a tablist\'s items have role tab (APG tabs).',
    );
  }
  for (final tab in all) {
    if (!hasBoolean(tab, 'aria-selected')) {
      context.problem(
        tab,
        'has no aria-selected; the active tab has aria-selected="true" and the others "false" (APG tabs).',
      );
    }
  }
  final selected = all.where(_isSelected).toList();
  if (selected.length > 1) {
    context.problem(
      list,
      'has ${selected.length} selected tabs; one tab is active (APG tabs).',
    );
  }
  _checkPanels(context, all);
  final composite = Composite(
    container: list,
    items: () => withRole(list, ['tab']),
    noun: 'tab',
    source: 'tabs',
  );
  final arrows = arrowsFor(orientationOf(context, list), isRtl(list));
  checkTabStop(context, composite);
  final stop = _first(tabStops(list));
  if (stop != null &&
      selected.isNotEmpty &&
      !isDisabledElement(selected.first) &&
      stop != selected.first) {
    context.problem(
      stop,
      'takes Tab, but the active tab, ${describe(selected.first)}, should (APG tabs).',
    );
  }
  if (all.length < 2) return;
  final start = await enter(context, composite);
  await checkNavigation(
    context,
    composite,
    next: [arrows.next],
    previous: [arrows.previous],
    wraps: true,
    homeEnd: true,
  );
  // Automatic tabs activate a tab when it takes focus; manual ones on Enter or Space.
  for (final key in ['Enter', 'Space']) {
    final tab = await expectStep(context, composite, arrows.next, true, true);
    if (_isSelected(tab) || isDisabledElement(tab)) continue;
    await context.press(key);
    if (!_isSelected(tab)) {
      context.problem(tab, '$key should activate the focused tab (APG tabs).');
    }
    _checkPanels(context, composite.items());
  }
  await returnTo(context, composite, start, arrows);
  if (start != null && !_isSelected(start)) await context.press('Enter');
}

// The active tab names its tabpanel with aria-controls, and every panel a
// tab names is a tabpanel labelled by that tab.
void _checkPanels(PatternContext context, List<web.Element> all) {
  for (final tab in all) {
    final panels = [
      for (final id in ids(tab, 'aria-controls'))
        if (context.doc.getElementById(id) case final panel?) panel,
    ];
    if (_isSelected(tab) && panels.isEmpty) {
      context.problem(
        tab,
        'is active but names no tabpanel with aria-controls (APG tabs).',
      );
    }
    for (final panel in panels) {
      if (roleOf(panel) != 'tabpanel') {
        context.problem(
          tab,
          'aria-controls points at ${describe(panel)}, which isn\'t a tabpanel (APG tabs).',
        );
        continue;
      }
      if (tab.id.isEmpty || !ids(panel, 'aria-labelledby').contains(tab.id)) {
        context.problem(
          panel,
          'is labelled by its tab, ${describe(tab)}, with aria-labelledby (APG tabs).',
        );
      }
    }
  }
}

/// Radio group: radios with aria-checked, one tab stop on the checked radio, arrows that move and check.
Future<void> radioGroup(PatternContext context) async {
  final group = findWidget(context, ['radiogroup']);
  if (group == null) return _missing(context, 'radiogroup', 'radio group');
  requireName(context, group, 'radio group');
  checkOwned(context, group, ['radio'], 'radio group');
  final radios = withRole(group, ['radio']);
  if (radios.isEmpty) {
    context.problem(
      group,
      'owns no radio; a radiogroup\'s items have role radio (APG radio group).',
    );
  }
  for (final radio in radios) {
    if (!radio.isA<web.HTMLInputElement>() &&
        !hasBoolean(radio, 'aria-checked')) {
      context.problem(
        radio,
        'has no aria-checked; a radio says whether it\'s checked, "true" or "false" (APG radio group).',
      );
    }
  }
  final checked = radios.where(_isChecked).toList();
  if (checked.length > 1) {
    context.problem(
      group,
      'has ${checked.length} checked radios; one is checked at most (APG radio group).',
    );
  }
  final composite = Composite(
    container: group,
    items: () => withRole(group, ['radio']),
    noun: 'radio',
    source: 'radio group',
  );
  checkTabStop(context, composite);
  final stop = _first(tabStops(group));
  final firstChecked = _first(checked);
  if (stop != null &&
      firstChecked != null &&
      !isDisabledElement(firstChecked) &&
      stop != firstChecked) {
    context.problem(
      stop,
      'takes Tab, but the checked radio, ${describe(firstChecked)}, should (APG radio group).',
    );
  }
  if (radios.length < 2) return;
  final start = await enter(context, composite);
  // A read-only group moves focus and keeps the radio it has checked.
  final readOnly = isReadOnly(group);
  var held = firstChecked;
  void kept(String key, web.Element radio) {
    if (_isChecked(radio) && radio != firstChecked) {
      context.problem(
        radio,
        '$key checked it, but the group\'s aria-readonly="true" says it can\'t change (ARIA: aria-readonly).',
      );
    } else if (held != null && !_isChecked(held!)) {
      context.problem(
        held,
        '$key unchecked it, but the group\'s aria-readonly="true" says it can\'t change (ARIA: aria-readonly).',
      );
      held = null;
    }
  }

  // Space checks a focused radio that isn't checked, which can't be undone.
  if (start != null && !_isChecked(start) && !isDisabledElement(start)) {
    await context.press('Space');
    if (readOnly) {
      kept('Space', start);
    } else if (!_isChecked(start)) {
      context.problem(
        start,
        'Space should check the focused radio (APG radio group).',
      );
    }
  }
  // Down and Right move forward, Up and Left back, with left and right swapped right to left.
  final rtl = isRtl(group);
  final (forward, back) = rtl
      ? ('ArrowLeft', 'ArrowRight')
      : ('ArrowRight', 'ArrowLeft');
  await checkNavigation(
    context,
    composite,
    next: ['ArrowDown', forward],
    previous: ['ArrowUp', back],
    wraps: true,
    homeEnd: false,
    onMove: (key, radio) {
      if (readOnly) {
        kept(key, radio);
      } else if (!_isChecked(radio) && !isDisabledElement(radio)) {
        context.problem(
          radio,
          '$key should check the radio it moves to (APG radio group).',
        );
      }
    },
  );
  await returnTo(context, composite, start, (
    next: 'ArrowDown',
    previous: 'ArrowUp',
  ));
}

final _nonText = RegExp(
  r'^(button|checkbox|radio|submit|reset|range|color|file|image)$',
);

bool _isEditable(web.Element el) =>
    el.isA<web.HTMLTextAreaElement>() ||
    (el.isA<web.HTMLInputElement>() &&
        !_nonText.hasMatch((el as web.HTMLInputElement).type)) ||
    (el as web.HTMLElement).isContentEditable;

/// Toolbar: one tab stop, arrows along its orientation, Home and End.
Future<void> toolbar(PatternContext context) async {
  final bar = findWidget(context, ['toolbar']);
  if (bar == null) return _missing(context, 'toolbar', 'toolbar');
  // A toolbar needs a name when the page has more than one.
  if (withRole(context.doc.body!, ['toolbar']).length > 1) {
    requireName(context, bar, 'toolbar');
  }
  final composite = Composite(
    container: bar,
    items: () => focusables(bar).where((el) => !isUnreachable(el)).toList(),
    noun: 'control',
    source: 'toolbar',
  );
  final arrows = arrowsFor(orientationOf(context, bar), isRtl(bar));
  checkTabStop(context, composite);
  final items = composite.items();
  // Arrows edit text in a text field, so the toolbar's own arrows can't be checked past one.
  if (items.length < 2 || items.any(_isEditable)) return;
  final start = await enter(context, composite);
  await checkNavigation(
    context,
    composite,
    next: [arrows.next],
    previous: [arrows.previous],
    homeEnd: true,
  );
  await returnTo(context, composite, start, arrows);
}

/// The menu item roles.
const menuItemRoles = ['menuitem', 'menuitemcheckbox', 'menuitemradio'];

/// The items a menu or menubar owns, leaving out those of the menus inside it.
List<web.Element> ownItems(web.Element container) => [
  for (final item in withRole(container, menuItemRoles))
    if (item.parentElement?.closest('[role="menu"], [role="menubar"]') ==
        container)
      item,
];

/// Menubar: one tab stop, wrapping arrows, Home and End, and the arrow across it opening an item's menu.
Future<void> menubar(PatternContext context) async {
  final bar = findWidget(context, ['menubar']);
  if (bar == null) return _missing(context, 'menubar', 'menubar');
  checkOwned(context, bar, menuItemRoles, 'menubar');
  final items = ownItems(bar);
  if (items.isEmpty) {
    context.problem(
      bar,
      'owns no menuitem; a menubar\'s items have role menuitem (APG menubar).',
    );
  }
  for (final item in items) {
    if (item.hasAttribute('aria-haspopup') &&
        !hasBoolean(item, 'aria-expanded')) {
      context.problem(
        item,
        'opens a menu but has no aria-expanded, "true" or "false" (APG menubar).',
      );
    }
  }
  final composite = Composite(
    container: bar,
    items: () => ownItems(bar),
    noun: 'item',
    source: 'menubar',
  );
  final orientation = orientationOf(context, bar);
  final arrows = arrowsFor(orientation, isRtl(bar));
  checkTabStop(context, composite);
  if (items.length < 2) return;
  final start = await enter(context, composite);
  await checkNavigation(
    context,
    composite,
    next: [arrows.next],
    previous: [arrows.previous],
    wraps: true,
    homeEnd: true,
  );
  final opener = _first(
    composite.items().where(
      (item) => item.hasAttribute('aria-haspopup') && !isDisabledElement(item),
    ),
  );
  if (opener != null) {
    await returnTo(context, composite, opener, arrows);
    // A vertical menubar swaps the arrows, so the one across it opens a menu (APG menubar, note 5).
    final opens = orientation == 'vertical'
        ? arrowsFor('horizontal', isRtl(bar)).next
        : 'ArrowDown';
    await _checkSubmenu(context, opener, opens);
  }
  await returnTo(context, composite, start, arrows);
}

// The arrow across a menubar opens an item's menu with focus inside; Escape
// closes it with focus back on the item.
Future<void> _checkSubmenu(
  PatternContext context,
  web.Element item,
  String key,
) async {
  if (context.doc.activeElement != item) return;
  await context.press(key);
  final menu = popupOf(item, ['menu']);
  if (menu == null ||
      !isShown(menu) ||
      item.getAttribute('aria-expanded') != 'true') {
    context.problem(
      item,
      '$key should open its menu, with aria-expanded="true" (APG menubar).',
    );
    return;
  }
  context.watch(menu);
  if (!menu.contains(context.doc.activeElement)) {
    context.problem(
      menu,
      'opened, but focus stayed on ${describe(context.doc.activeElement)}; it moves into the menu (APG menubar).',
    );
  }
  await context.press('Escape');
  if (isShown(menu)) {
    context.problem(menu, 'Escape should close it (APG menubar).');
  } else if (context.doc.activeElement != item) {
    context.problem(
      item,
      'Escape closed its menu, but focus went to ${describe(context.doc.activeElement)}, not back to it (APG menubar).',
    );
  }
}

/// Tree view: treeitems with aria-expanded on branches, one tab stop, arrows, Home and End, branches and typeahead.
Future<void> tree(PatternContext context) async {
  final box = findWidget(context, ['tree']);
  if (box == null) return _missing(context, 'tree', 'tree view');
  requireName(context, box, 'tree view');
  checkOwned(context, box, ['treeitem'], 'tree view');
  final items = withRole(box, ['treeitem'], displayed: false);
  if (items.isEmpty) {
    context.problem(
      box,
      'owns no treeitem; a tree\'s items have role treeitem (APG tree view).',
    );
  }
  for (final item in items) {
    final group = _first(
      withRole(
        item,
        ['group'],
        displayed: false,
      ).where((el) => el.parentElement?.closest('[role="treeitem"]') == item),
    );
    if ((group != null || item.hasAttribute('aria-owns')) &&
        !hasBoolean(item, 'aria-expanded')) {
      context.problem(
        item,
        'has child items but no aria-expanded, "true" or "false" (APG tree view).',
      );
    }
  }
  final composite = Composite(
    container: box,
    items: () => withRole(box, ['treeitem']),
    noun: 'item',
    source: 'tree view',
  );
  orientationOf(context, box);
  checkTabStop(context, composite);
  if (items.isEmpty) return;
  final start = await enter(context, composite);
  const arrows = (next: 'ArrowDown', previous: 'ArrowUp');
  await checkNavigation(
    context,
    composite,
    next: [arrows.next],
    previous: [arrows.previous],
    homeEnd: true,
  );
  await _checkBranch(context, composite, isRtl(box));
  await checkTypeahead(context, composite, arrows);
  await returnTo(context, composite, start, arrows);
}

// On the first branch: Right expands it, Right again moves to its first
// child, Left moves back to it, and Left collapses it. Right to left swaps
// them. Leaves the branch as it was.
Future<void> _checkBranch(
  PatternContext context,
  Composite composite,
  bool rtl,
) async {
  final (open, close) = rtl
      ? ('ArrowLeft', 'ArrowRight')
      : ('ArrowRight', 'ArrowLeft');
  final branch = _first(
    composite.items().where(
      (item) => item.hasAttribute('aria-expanded') && !isDisabledElement(item),
    ),
  );
  if (branch == null) return;
  await returnTo(context, composite, branch, (
    next: 'ArrowDown',
    previous: 'ArrowUp',
  ));
  if (currentItem(context, composite) != branch) return;
  bool expanded() => branch.getAttribute('aria-expanded') == 'true';
  final wasExpanded = expanded();
  if (!wasExpanded) {
    await context.press(open);
    if (!expanded()) {
      context.problem(
        branch,
        '$open should expand a closed branch (APG tree view).',
      );
    } else if (currentItem(context, composite) != branch) {
      context.problem(
        branch,
        '$open should expand the branch and keep focus on it (APG tree view).',
      );
    }
  }
  if (expanded()) {
    final all = composite.items();
    final at = all.indexOf(branch) + 1;
    final next = at < all.length ? all[at] : null;
    final level = numberOf(branch.getAttribute('aria-level'));
    final hasLevel = !level.isNaN && level != 0;
    final isChild =
        next != null &&
        (branch.contains(next) ||
            (hasLevel &&
                numberOf(next.getAttribute('aria-level')) == level + 1));
    if (isChild) {
      await context.press(open);
      if (currentItem(context, composite) != next) {
        context.problem(
          branch,
          '$open on an open branch should move focus to its first child, ${describe(next)} (APG tree view).',
        );
      } else {
        await context.press(close);
        if (currentItem(context, composite) != branch) {
          context.problem(
            next,
            '$close on a child should move focus to its parent, ${describe(branch)} (APG tree view).',
          );
        }
      }
    }
  }
  if (currentItem(context, composite) != branch) return;
  await context.press(close);
  if (expanded()) {
    context.problem(
      branch,
      '$close should collapse an open branch (APG tree view).',
    );
  } else if (wasExpanded) {
    await context.press(open);
  }
}
