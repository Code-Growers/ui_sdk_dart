// Development checks of what parts render: the ARIA an app's attributes
// write on a part element against its role, the focus an element can take,
// and a name. They read the DOM a task after binding, as upstream's
// `checkFocus` and `checkName` do. Silent in a release build.
import 'dart:async';

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'observation_names.dart' show nativeAccessibleName;

const _focusesOnItsOwn =
    'button, input, select, textarea, a[href], summary, iframe, '
    '[contenteditable]:not([contenteditable="false"])';

// One owner per component and slot, so each warns once like upstream's per
// slot definition.
final Map<String, Object> _owners = {};
Object _owner(String component, String slot) =>
    _owners.putIfAbsent('$component/$slot', Object.new);
final Set<String> _warnedRole = {};

/// Checks the attributes an app puts on a part element against what the
/// part renders: a `role` over the part's own one, and ARIA the resulting
/// role doesn't take. [own] is what the part writes itself, [app] what the
/// app adds. The part's role wins, so an app's role is reported, not used.
/// [implicitRole] is the element's own, like a `<button>`'s, which an app's
/// role may replace.
void checkAppAttributes(
  String slot,
  Map<String, String> own,
  Map<String, String> app, {
  required String component,
  String? id,
  String? implicitRole,
}) {
  if (!SdkDevtools.enabled) return;
  final declared = own['role'];
  if (declared != null &&
      app['role'] != null &&
      app['role'] != declared &&
      _warnedRole.add('$component/$slot')) {
    SdkDevtools.warn(
      'the "$slot" part declares its role, and its `attrs` writes one too. '
      'Leave `role` out of `attrs`.',
      component: component,
      id: id,
    );
  }
  final role = declared ?? app['role'] ?? implicitRole;
  if (role == null) return;
  final aria = {
    for (final MapEntry(:key, :value) in app.entries)
      if (key.startsWith('aria-')) key: value,
  };
  if (aria.isEmpty) return;
  // Only what the app writes: a state the part requires is the part's job.
  final (:notAllowed, missing: _) = ariaProblems(role, aria);
  if (notAllowed.isEmpty) return;
  checkPartAria(
    _owner(component, slot),
    slot,
    role,
    {for (final name in notAllowed) name: aria[name]},
    component: component,
    id: id,
  );
}

/// Checks the ARIA a bound part element renders against its role, and the
/// states its role requires, once per component, slot and attribute.
void checkRenderedRole(
  web.Element el,
  String slot, {
  required String component,
  String? id,
}) {
  if (!SdkDevtools.enabled) return;
  final role = el.getAttribute('role');
  if (role == null || !knownRoles.contains(role)) return;
  final names = el.getAttributeNames().toDart;
  checkPartAria(
    _owner(component, slot),
    slot,
    role,
    {
      for (final name in names)
        if (name.toDart.startsWith('aria-') || name.toDart == 'type')
          name.toDart: el.getAttribute(name.toDart),
    },
    component: component,
    id: id,
  );
}

/// Checks [el] can take focus the way [focus] says (`native`, `roving`,
/// `tab-stop` or `active-descendant`), a task later, once its attributes are
/// written. A part inside something disabled, inert or hidden isn't asked.
void checkElementFocus(
  web.Element el,
  String? focus,
  String slot, {
  required String component,
  String? id,
}) {
  if (!SdkDevtools.enabled || focus == null) return;
  Timer.run(() {
    checkSlotFocus(
      focus,
      slot,
      SlotElementFocus(
        tag: el.localName,
        focusesOnItsOwn: el.matches(_focusesOnItsOwn),
        hasTabindex: el.hasAttribute('tabindex'),
        hasId: el.id.isNotEmpty,
        connected: el.isConnected,
        unavailable:
            el.closest(
              '[aria-disabled="true"], [disabled], [inert], [hidden]',
            ) !=
            null,
      ),
      component: component,
      id: id,
    );
  });
}

/// Warns, a task later, when [el] has no accessible name. A part inside
/// `aria-hidden` needs none. [part] names it in the message, like "The trigger".
void checkName(
  web.Element el,
  String part, {
  required String component,
  String? id,
  bool Function()? namedElsewhere,
}) {
  if (!SdkDevtools.enabled) return;
  Timer.run(() {
    checkPartName(
      part,
      connected: el.isConnected,
      hidden: el.closest('[aria-hidden="true"]') != null,
      named:
          nativeAccessibleName(el as web.HTMLElement).isNotEmpty ||
          (namedElsewhere?.call() ?? false),
      component: component,
      id: id,
    );
  });
}

/// Checks every role-bearing element under [root] as [checkRenderedRole]
/// does, by its `data-slot`, like a sweep of every component's parts.
void checkRenderedRoles(web.Element root, {String component = 'page'}) {
  final all = root.querySelectorAll('[role]');
  for (var i = 0; i < all.length; i++) {
    final el = all.item(i)! as web.Element;
    checkRenderedRole(
      el,
      el.getAttribute('data-slot') ?? el.localName,
      component: component,
    );
  }
}
