// Development checks of the roles parts render with, as upstream's
// `kernel/roles.ts` and the role checks of `kernel/dev.ts`: a role from the
// WAI-ARIA list, what it needs of its slot, the ARIA it takes, the states it
// requires, focus the element can take, and a name. Everything is silent in a
// release build (asserts off), since [SdkDevtools.warn] is.
import 'devtools.dart';

/// The roles a part can declare.
const Set<String> knownRoles = {
  'alert', 'alertdialog', 'application', 'article', 'banner', 'blockquote', //
  'button', 'caption', 'cell', 'checkbox', 'code', 'columnheader',
  'combobox', 'complementary', 'contentinfo', 'definition', 'deletion',
  'dialog', 'document', 'emphasis', 'feed', 'figure', 'form', 'generic',
  'grid', 'gridcell', 'group', 'heading', 'img', 'insertion', 'link', 'list',
  'listbox', 'listitem', 'log', 'main', 'marquee', 'math', 'menu', 'menubar',
  'menuitem', 'menuitemcheckbox', 'menuitemradio', 'meter', 'navigation',
  'none', 'note', 'option', 'paragraph', 'presentation', 'progressbar',
  'radio', 'radiogroup', 'region', 'row', 'rowgroup', 'rowheader',
  'scrollbar', 'search', 'searchbox', 'separator', 'slider', 'spinbutton',
  'status', 'strong', 'subscript', 'superscript', 'switch', 'tab', 'table',
  'tablist', 'tabpanel', 'term', 'textbox', 'time', 'timer', 'toolbar',
  'tooltip', 'tree', 'treegrid', 'treeitem',
};

/// Roles that take focus. Not `separator`, which does only as a splitter.
const Set<String> focusableRoles = {
  'button', 'checkbox', 'combobox', 'gridcell', 'link', 'menuitem', //
  'menuitemcheckbox', 'menuitemradio', 'option', 'radio', 'searchbox',
  'slider', 'spinbutton', 'switch', 'tab', 'textbox', 'treeitem',
};

/// Roles that activate.
const Set<String> pressableRoles = {
  'button', 'checkbox', 'link', 'menuitem', 'menuitemcheckbox', //
  'menuitemradio', 'option', 'radio', 'switch', 'tab', 'treeitem',
};

/// Roles that move with keys.
const Set<String> keyedRoles = {
  'combobox', 'grid', 'listbox', 'menu', 'menubar', 'radiogroup', 'slider', //
  'spinbutton', 'tablist', 'toolbar', 'tree', 'treegrid',
};

/// Each role-specific ARIA attribute with the roles that take it, from
/// WAI-ARIA 1.2 with what subclass roles inherit. Global ones, like
/// `aria-label`, aren't listed: every role takes them.
const Map<String, Set<String>> ariaSupport = {
  'aria-activedescendant': {
    'application', 'combobox', 'grid', 'group', 'listbox', 'menu', 'menubar', //
    'radiogroup', 'row', 'searchbox', 'spinbutton', 'tablist', 'textbox',
    'toolbar', 'tree', 'treegrid',
  },
  'aria-autocomplete': {'combobox', 'searchbox', 'textbox'},
  'aria-checked': {
    'checkbox', 'menuitemcheckbox', 'menuitemradio', 'option', 'radio', //
    'switch', 'treeitem',
  },
  'aria-colcount': {'grid', 'table', 'treegrid'},
  'aria-colindex': {'cell', 'columnheader', 'gridcell', 'row', 'rowheader'},
  'aria-colspan': {'cell', 'columnheader', 'gridcell', 'rowheader'},
  'aria-expanded': {
    'application', 'button', 'checkbox', 'columnheader', 'combobox', //
    'gridcell', 'link', 'listbox', 'menuitem', 'menuitemcheckbox',
    'menuitemradio', 'row', 'rowheader', 'switch', 'tab', 'treeitem',
  },
  'aria-level': {'heading', 'listitem', 'row', 'treeitem'},
  'aria-modal': {'alertdialog', 'dialog'},
  'aria-multiline': {'searchbox', 'textbox'},
  'aria-multiselectable': {'grid', 'listbox', 'tablist', 'tree', 'treegrid'},
  'aria-orientation': {
    'listbox', 'menu', 'menubar', 'radiogroup', 'scrollbar', 'separator', //
    'slider', 'tablist', 'toolbar', 'tree', 'treegrid',
  },
  'aria-placeholder': {'searchbox', 'textbox'},
  'aria-posinset': {
    'article', 'listitem', 'menuitem', 'menuitemcheckbox', 'menuitemradio', //
    'option', 'radio', 'row', 'tab', 'treeitem',
  },
  'aria-pressed': {'button'},
  'aria-readonly': {
    'checkbox', 'columnheader', 'combobox', 'grid', 'gridcell', 'listbox', //
    'menuitemcheckbox', 'menuitemradio', 'radiogroup', 'rowheader',
    'searchbox', 'slider', 'spinbutton', 'switch', 'textbox',
  },
  'aria-required': {
    'checkbox', 'columnheader', 'combobox', 'gridcell', 'listbox', //
    'radiogroup', 'rowheader', 'searchbox', 'spinbutton', 'switch', 'textbox',
    'tree', 'treegrid',
  },
  'aria-rowcount': {'grid', 'table', 'treegrid'},
  'aria-rowindex': {'cell', 'columnheader', 'gridcell', 'row', 'rowheader'},
  'aria-rowspan': {'cell', 'columnheader', 'gridcell', 'rowheader'},
  'aria-selected': {
    'columnheader', 'gridcell', 'option', 'row', 'rowheader', 'tab', //
    'treeitem',
  },
  'aria-setsize': {
    'article', 'listitem', 'menuitem', 'menuitemcheckbox', 'menuitemradio', //
    'option', 'radio', 'row', 'tab', 'treeitem',
  },
  'aria-sort': {'columnheader', 'rowheader'},
  'aria-valuemax': _range,
  'aria-valuemin': _range,
  'aria-valuenow': _range,
  'aria-valuetext': _range,
};

const Set<String> _range = {
  'meter', 'progressbar', 'scrollbar', 'separator', 'slider', 'spinbutton', //
};

/// Roles that can't be named: an `aria-label` on them is ignored.
const Set<String> namelessRoles = {
  'caption', 'code', 'deletion', 'emphasis', 'generic', 'insertion', 'none', //
  'paragraph', 'presentation', 'strong', 'subscript', 'superscript',
};

/// The states a role's pattern can't work without.
const Map<String, List<String>> requiredStates = {
  'checkbox': ['aria-checked'],
  'combobox': ['aria-expanded'],
  'menuitemcheckbox': ['aria-checked'],
  'menuitemradio': ['aria-checked'],
  'meter': ['aria-valuenow'],
  'option': ['aria-selected'],
  'radio': ['aria-checked'],
  'slider': ['aria-valuenow'],
  'switch': ['aria-checked'],
  'tab': ['aria-selected'],
};

// States an input exposes on its own, by its `type`.
const Map<String, List<String>> _nativeStates = {
  'checkbox': ['aria-checked'],
  'number': ['aria-valuenow'],
  'radio': ['aria-checked'],
  'range': ['aria-valuenow'],
};

/// A need a slot's role has that another element meets, with the reason.
class SlotNone {
  const SlotNone(this.why);
  final String why;
}

/// What a part's slot declares about its role, as upstream's slot fields:
/// [role] (or [roleOf] from state, with every pick in [roles]), how it takes
/// [focus] (`roving`, `tab-stop`, `active-descendant`, `native` or a
/// [SlotNone]), whether it handles [press], the [keys] it handles (a list or a
/// [SlotNone]) and whether an `on.keydown` handles them ([keydown]).
class SlotRole {
  const SlotRole({
    this.role,
    this.roleOf,
    this.roles,
    this.focus,
    this.press = false,
    this.keys,
    this.keydown = false,
  });
  final String? role;
  final String? Function(Object? state)? roleOf;
  final List<String>? roles;
  final Object? focus;
  final bool press;
  final Object? keys;
  final bool keydown;
}

/// The ARIA attributes [attrs] carries that [role] doesn't take, and the
/// states [role] requires that [attrs] goes without.
({List<String> notAllowed, List<String> missing}) ariaProblems(
  String role,
  Map<String, Object?> attrs,
) {
  final notAllowed = <String>[];
  for (final MapEntry(:key, :value) in attrs.entries) {
    if (value == null) continue;
    final supported = ariaSupport[key];
    if (supported != null && !supported.contains(role)) notAllowed.add(key);
    if ((key == 'aria-label' || key == 'aria-labelledby') &&
        namelessRoles.contains(role)) {
      notAllowed.add(key);
    }
  }
  final native = _nativeStates[attrs['type']] ?? const [];
  return (
    notAllowed: notAllowed,
    missing: [
      for (final name in requiredStates[role] ?? const <String>[])
        if (attrs[name] == null && !native.contains(name)) name,
    ],
  );
}

/// The needs [role] has that [slot] doesn't meet.
List<String> unmetNeeds(String role, SlotRole slot) => [
  if (focusableRoles.contains(role) && slot.focus == null) 'focus',
  if (pressableRoles.contains(role) && !slot.press) 'press',
  if (keyedRoles.contains(role) && slot.keys == null) 'keys',
  if (slot.keys is List && !slot.keydown) 'keydown',
];

const Map<String, String> _needMessages = {
  'focus':
      'takes focus, so its slot needs `focus`: "roving", "tab-stop", '
      '"active-descendant" or "native", or `{ none: "why" }` when another '
      'element takes it',
  'press': 'activates, so its slot needs `press`',
  'keys':
      'moves with keys, so its slot needs `keys`, the keys its `on.keydown` '
      'handles, or `{ none: "why" }` when another element handles them',
  'keydown':
      'lists `keys`, so its slot needs an `on.keydown` that handles them',
};

String _a(String role) => RegExp('^[aeiou]').hasMatch(role) ? 'an' : 'a';

/// Checks each slot's declared role, and that the slot meets what the role
/// needs, as upstream's `checkRoles` does when a primitive is defined.
void checkSlotRoles(Map<String, SlotRole> slots, {required String component}) {
  if (!SdkDevtools.enabled) return;
  for (final MapEntry(key: slot, value: definition) in slots.entries) {
    if (definition.role == null && definition.roleOf == null) continue;
    if (definition.roleOf != null && (definition.roles ?? const []).isEmpty) {
      SdkDevtools.warn(
        'the "$slot" part picks its role from state, so its slot lists every '
        'role it can pick in `roles`.',
        component: component,
      );
    }
    for (final each
        in definition.role != null
            ? [definition.role!]
            : definition.roles ?? const <String>[]) {
      if (!knownRoles.contains(each)) {
        SdkDevtools.warn(
          'the "$slot" part\'s role "$each" isn\'t a WAI-ARIA role.',
          component: component,
        );
      }
      for (final need in unmetNeeds(each, definition)) {
        SdkDevtools.warn(
          'the "$slot" part is ${_a(each)} $each, which ${_needMessages[need]}.',
          component: component,
        );
      }
    }
  }
}

final Expando<bool> _warnedRole = Expando();
final Expando<Set<String>> _warnedAria = Expando();

/// Checks the role a part renders with against its slot's declaration, and
/// the ARIA it writes (its [own] attributes and its [live] ones) against
/// that role. Once per declaration, and once per declaration and attribute.
void checkSlotRole(
  SlotRole definition,
  String slot,
  Map<String, Object?>? own,
  String? role, {
  required String component,
  String? id,
  Map<String, Object?>? live,
}) {
  if (!SdkDevtools.enabled) return;
  if (role != null) {
    checkPartAria(
      definition,
      slot,
      role,
      {...?own, ...?live},
      component: component,
      id: id,
    );
  }
  if (_warnedRole[definition] == true) return;
  if (own?['role'] != null && definition.role != null) {
    _warnedRole[definition] = true;
    SdkDevtools.warn(
      'the "$slot" part declares its role, and its `attrs` writes one too. '
      'Leave `role` out of `attrs`.',
      component: component,
      id: id,
    );
  } else if (definition.roleOf != null &&
      role != null &&
      !(definition.roles ?? const []).contains(role)) {
    _warnedRole[definition] = true;
    SdkDevtools.warn(
      'the "$slot" part picked the role "$role", which its slot\'s `roles` '
      'doesn\'t list.',
      component: component,
      id: id,
    );
  }
}

/// Warns about ARIA [written] carries that [role] doesn't take, or a state
/// [role] requires that it goes without, once per [owner] and attribute.
void checkPartAria(
  Object owner,
  String slot,
  String role,
  Map<String, Object?> written, {
  required String component,
  String? id,
}) {
  if (!SdkDevtools.enabled) return;
  final (:notAllowed, :missing) = ariaProblems(role, written);
  if (notAllowed.isEmpty && missing.isEmpty) return;
  final warned = _warnedAria[owner] ??= <String>{};
  final a = _a(role);
  for (final name in notAllowed) {
    if (!warned.add(name)) continue;
    SdkDevtools.warn(
      'the "$slot" part is $a $role, which doesn\'t take `$name`, so '
      'assistive technology ignores it.',
      component: component,
      id: id,
    );
  }
  for (final name in missing) {
    if (!warned.add(name)) continue;
    SdkDevtools.warn(
      'the "$slot" part is $a $role, which needs `$name`, and neither its '
      '`attrs` nor its `live` writes it.',
      component: component,
      id: id,
    );
  }
}

/// Resolves a part's attributes the way upstream's `partAttrs` does: the
/// declared role, from [state] too, over one in [own], after checking them.
Map<String, Object?> slotRoleAttrs(
  SlotRole definition,
  String slot, {
  Object? state,
  Map<String, Object?> own = const {},
  Map<String, Object?>? live,
  required String component,
  String? id,
}) {
  final role = definition.roleOf?.call(state) ?? definition.role;
  checkSlotRole(
    definition,
    slot,
    own,
    role,
    component: component,
    id: id,
    live: live,
  );
  return {...own, ...?live, if (role != null) 'role': role};
}

/// What a bound element shows about the focus it can take.
class SlotElementFocus {
  const SlotElementFocus({
    required this.tag,
    required this.focusesOnItsOwn,
    required this.hasTabindex,
    required this.hasId,
    this.connected = true,
    this.unavailable = false,
  });

  /// Its local name, like `div`.
  final String tag;

  /// Whether it matches what focuses natively, like a button or `a[href]`.
  final bool focusesOnItsOwn;
  final bool hasTabindex, hasId, connected;

  /// Whether it's inside something disabled, inert or hidden, so it isn't
  /// meant to take focus now.
  final bool unavailable;
}

/// Checks a bound element can take focus the way its slot says.
void checkSlotFocus(
  Object? focus,
  String slot,
  SlotElementFocus el, {
  required String component,
  String? id,
}) {
  if (!SdkDevtools.enabled || focus is! String) return;
  if (!el.connected || el.unavailable) return;
  final tag = '<${el.tag}>';
  if (focus == 'native' && !el.focusesOnItsOwn) {
    SdkDevtools.warn(
      'the "$slot" part\'s focus is "native", but a $tag doesn\'t take focus '
      'on its own. Render a native control, or use "roving" or "tab-stop" '
      'with a tabindex.',
      component: component,
      id: id,
    );
  } else if ((focus == 'roving' || focus == 'tab-stop') &&
      !el.hasTabindex &&
      !el.focusesOnItsOwn) {
    SdkDevtools.warn(
      'the "$slot" part\'s focus is "$focus", but its $tag has no tabindex, '
      'so it can\'t take focus.',
      component: component,
      id: id,
    );
  } else if (focus == 'active-descendant' && !el.hasId) {
    SdkDevtools.warn(
      'the "$slot" part\'s focus is "active-descendant", but it has no id for '
      '`aria-activedescendant` to point at.',
      component: component,
      id: id,
    );
  }
}

/// Warns that [part] has no accessible name, unless it's off the page,
/// inside `aria-hidden` (it needs none), named, or named by another
/// component. Renderers read these from the element a task after it binds.
void checkPartName(
  String part, {
  required bool connected,
  required bool hidden,
  required bool named,
  required String component,
  String? id,
}) {
  if (!SdkDevtools.enabled || !connected || hidden || named) return;
  SdkDevtools.warn(
    '$part has no accessible name. Add text or an aria-label.',
    component: component,
    id: id,
  );
}
