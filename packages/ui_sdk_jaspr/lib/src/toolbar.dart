import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';
import 'observation_names.dart'
    show agentChoiceConfirm, agentConfirm, visibleObservationChoice;
import 'primitive.dart'
    show PrimitiveScopeLookup, SdkObservationScope, enclosingParts;
import 'fieldset_state.dart';
import 'hidden_options.dart';
import 'separator.dart';
import 'button_element.dart' show activateCustomButtonKey;
import 'dom_tree.dart' show elementInTree;

import 'package:universal_web/js_interop.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

class SdkToolbar extends StatefulComponent {
  const SdkToolbar({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.itemBuilder,
    this.child,
  });

  /// Compose independently mounted [SdkToolbarMember]s in a custom layout.
  final Component? child;
  final String id, label;
  final ToolbarController controller;
  final Component Function(ToolbarItem)? itemBuilder;
  @override
  State<SdkToolbar> createState() => _ToolbarState();
}

class _ToolbarState extends State<SdkToolbar> with FieldsetState<SdkToolbar> {
  final root = GlobalNodeKey<web.HTMLElement>();
  @override
  web.HTMLElement? get fieldsetControl => root.currentNode;
  ToolbarController get c => component.controller;
  int request = 0;
  ToolbarComposition? composition;
  bool scanPending = false;
  String? initialStop;
  final joined = <String, ({ToolbarItem item, void Function() focus})>{};
  late final joint = _ComposedJoint(this);

  /// Where the toolbar is for an agent, which presses its buttons by text.
  final placement = _ToolbarPlacement();
  ObservedControl? observed;
  (ObservationRegistry, String)? observedAs;

  void bindObservation(ObservationRegistry? registry) {
    final identity = registry == null ? null : (registry, component.label);
    if (identity == observedAs) return;
    observed?.detach();
    observed = null;
    observedAs = identity;
    if (registry == null || !mounted) return;
    observed = registry.attach(
      'toolbar',
      label: component.label,
      resolvePosition: placement.currentPosition,
      resolveSections: placement.currentSections,
      resolveRow: placement.currentRow,
      hidden: () => root.currentNode == null || placement.isInHiddenScope(),
      resolveSecret: placement.isInSecretScope,
      placement: placement,
      read: () => const {},
      buttons: () {
        final element = root.currentNode;
        if (element == null) return const [];
        final region = agentConfirm(element);
        final found = element.querySelectorAll(
          '[data-slot=toolbar-button], [data-slot=toolbar-link]',
        );
        return [
          for (var index = 0; index < found.length; index++)
            if (found.item(index) as web.HTMLElement case final button
                when visibleObservationChoice(button))
              AgentButton(
                button.textContent?.trim().isNotEmpty == true
                    ? button.textContent!.trim()
                    : button.getAttribute('aria-label') ?? '',
                press: () => button.click(),
                disabled: button.getAttribute('aria-disabled') == 'true',
                confirm: agentChoiceConfirm(button, region),
                key: button,
              ),
        ];
      },
    );
  }

  web.MutationObserver? observer;
  void scheduleScan() {
    if (scanPending || component.child == null || !kIsWeb) return;
    scanPending = true;
    context.binding.addPostFrameCallback(() {
      scanPending = false;
      if (!mounted || component.child == null) return;
      final element = root.currentNode;
      if (element == null) return;
      observer ??= web.MutationObserver((() => syncMembers()).toJS)
        ..observe(
          element,
          web.MutationObserverInit(
            childList: true,
            subtree: true,
            attributes: true,
            attributeFilter: [
              'hidden',
              'inert',
              'aria-hidden',
              'style',
              'class',
            ].map((name) => name.toJS).toList().toJS,
          ),
        );
      syncMembers();
    });
  }

  void syncMembers() {
    if (!mounted || component.child == null) return;
    final element = root.currentNode;
    if (element == null) return;
    final declared = <String, ToolbarItem>{};
    final groupDisabled = <String>{};
    void visit(Element child, bool inGroup) {
      final part = child.component;
      if (part is SdkToolbar) return;
      if (part is SdkToolbarMember) {
        declared[id(part.item.value)] = part.item;
        if (inGroup) groupDisabled.add(part.item.value);
        return;
      }
      final disabled = inGroup || part is SdkToolbarGroup && part.disabled;
      child.visitChildElements((next) => visit(next, disabled));
    }

    context.visitChildElements((child) => visit(child, false));
    final nodes = element.querySelectorAll('[data-toolbar-member]');
    final members = <ToolbarItem>[];
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes.item(i) as web.HTMLElement;
      if (node.closest('[role=toolbar]') != element ||
          node.closest('[hidden],[inert],[aria-hidden=true]') != null ||
          node.getClientRects().length == 0 ||
          web.window.getComputedStyle(node).visibility != 'visible') {
        continue;
      }
      final joinedValue = node.getAttribute('data-toolbar-member');
      final item = joinedValue == null || joinedValue.isEmpty
          ? declared[node.id]
          : joined[joinedValue]?.item;
      if (item != null) members.add(item);
    }
    (composition ??= ToolbarComposition(
      c,
    )).sync(members, groupDisabled: groupDisabled);
  }

  String id(String value) => '${component.id}-${Uri.encodeComponent(value)}';
  void refresh() {
    if (kIsWeb && request != c.focusRequest) {
      request = c.focusRequest;
      final toolbar = root.currentNode;
      final target = toolbar != null && c.ownsFocusRequest(composition)
          ? elementInTree(toolbar, id(c.active!)) as web.HTMLElement?
          : null;
      target?.focus();
      if (target == null &&
          toolbar != null &&
          c.ownsFocusRequest(composition)) {
        joined[c.active]?.focus();
      }
      if (target != null &&
          target.tagName == 'TEXTAREA' &&
          c.caretAtEnd != null) {
        final el = target as web.HTMLTextAreaElement,
            offset = c.caretAtEnd! ? el.value.length : 0;
        el.setSelectionRange(offset, offset);
      }
      if (target != null && target.tagName == 'INPUT' && c.caretAtEnd != null) {
        final el = target as web.HTMLInputElement,
            offset = c.caretAtEnd! ? el.value.length : 0;
        el.setSelectionRange(offset, offset);
      }
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    request = c.focusRequest;
    if (rendersOnClient(context)) attach();
  }

  void Function()? release;
  void attach() {
    c.addListener(refresh);
    release = c.bindFormDisabled(() => fieldsetDisabled);
  }

  @override
  void didUpdateComponent(SdkToolbar old) {
    super.didUpdateComponent(old);
    if (old.controller != c ||
        (old.child == null) != (component.child == null)) {
      observer?.disconnect();
      observer = null;
      old.controller.removeListener(refresh);
      release?.call();
      composition?.dispose();
      composition = null;
      request = c.focusRequest;
      if (rendersOnClient(context)) attach();
    }
  }

  @override
  void dispose() {
    observed?.detach();
    observed = null;
    c.removeListener(refresh);
    release?.call();
    observer?.disconnect();
    composition?.dispose();
    super.dispose();
  }

  String get orientation => c.vertical ? 'vertical' : 'horizontal';

  /// Tab index of a composed member. Before the first scan, the first enabled
  /// member rendered by this build holds the stop.
  int memberTabIndex(String value, bool disabled) {
    if (composition == null && !disabled) initialStop ??= value;
    final stop = composition?.tabStop ?? initialStop;
    return !fieldsetDisabled && stop == value ? 0 : -1;
  }

  bool memberKey(
    String value,
    web.KeyboardEvent e, {
    ToolbarSelection? selection,
  }) => c.key(
    value,
    e.key,
    layout: composition,
    // Items the page hides are out of the arrows' reach.
    renderedOrder: composition != null
        ? null
        : [
            for (final item in c.items)
              if (web.document.getElementById(id(item.value)) case final el?
                  when item.value == value || pageShows(el))
                item.value,
          ],
    rtl:
        web.window.getComputedStyle(e.currentTarget as web.Element).direction ==
        'rtl',
    modified: e.shiftKey || e.altKey || e.ctrlKey || e.metaKey,
    selection: selection,
  );
  Component part(ToolbarPart part, bool inherited, {SdkToolbarMember? member}) {
    if (part is ToolbarSeparator) return const SdkToolbarSeparator();
    if (part is ToolbarGroup) {
      return div(
        attributes: {
          'role': 'group',
          'aria-label': part.label,
          'data-slot': 'toolbar-group',
          if (part.secret) 'data-agent-secret': '',
          if (inherited || part.disabled) 'aria-disabled': 'true',
        },
        [
          for (final child in part.children)
            this.part(child, inherited || part.disabled),
        ],
      );
    }
    final item = part as ToolbarItem,
        value = item.value,
        disabled =
            fieldsetDisabled ||
            inherited ||
            item.disabled ||
            c.isDisabled(value);
    String fieldText() => c.fieldText(value) ?? item.initial;
    final tabIndex = member != null
        ? memberTabIndex(value, disabled)
        : (!fieldsetDisabled && c.active == value ? 0 : -1);
    final tag = item.kind == ToolbarKind.link
        ? 'a'
        : member?.buttonTag ?? 'button';
    final customButton =
        item.kind == ToolbarKind.button &&
        tag != 'button' &&
        !(tag == 'a' && member?.attributes.containsKey('href') == true);
    final attrs = {
      ...?member?.attributes,
      'tabindex': '$tabIndex',
      'data-slot': 'toolbar-${item.kind.name}',
      if (member != null) 'data-toolbar-member': '',
      'data-orientation': orientation,
      if (disabled) 'data-disabled': '',
      if (disabled) 'aria-disabled': 'true',
      'aria-label': item.label,
      if (item.pressed case final pressed?)
        'aria-pressed': pressed().toString(),
    };
    final events = <String, EventCallback>{
      'focus': (_) {
        if (member != null) syncMembers();
        c.didFocus(value, layout: composition);
      },
      'keydown': (event) {
        // A keydown with no key, like the one autofill sends, isn't a key.
        if (!isKeyEvent(event)) return;
        final e = event as web.KeyboardEvent,
            el = e.currentTarget as web.HTMLElement;
        if (e.defaultPrevented || e.isComposing) return;
        if (member != null) syncMembers();
        if (customButton && (e.key == 'Enter' || e.key == ' ')) {
          activateCustomButtonKey(e, el, true);
          return;
        }
        ToolbarSelection? selection;
        if (item.kind == ToolbarKind.input) {
          if (item.multiline) {
            final input = el as web.HTMLTextAreaElement;
            selection = (
              start: input.selectionStart,
              end: input.selectionEnd,
              length: input.value.length,
            );
          } else {
            final input = el as web.HTMLInputElement;
            selection = (
              start: input.selectionStart ?? 0,
              end: input.selectionEnd ?? 0,
              length: input.value.length,
            );
          }
        }
        if (memberKey(value, e, selection: selection)) {
          e.preventDefault();
          e.stopPropagation();
        }
      },
      if (customButton)
        'keyup': (event) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(event)) return;
          final e = event as web.KeyboardEvent;
          if (!e.defaultPrevented && !e.isComposing) {
            activateCustomButtonKey(
              e,
              e.currentTarget as web.HTMLElement,
              false,
            );
          }
        },
      if (item.kind != ToolbarKind.input)
        'click': (event) {
          if (disabled) {
            event.preventDefault();
            event.stopImmediatePropagation();
          } else if (!event.defaultPrevented && !c.activate(value)) {
            event.preventDefault();
          }
        },
    };
    if (item.multiline) {
      return textarea(
        key: ValueKey(value),
        id: id(value),
        disabled: fieldsetDisabled || disabled && !item.focusableWhenDisabled,
        attributes: {...attrs, if (disabled) 'readonly': ''},
        events: {
          ...events,
          'input': (e) => c.input(
            value,
            (e.currentTarget as web.HTMLTextAreaElement).value,
          ),
        },
        [.text(fieldText())],
      );
    }
    if (item.kind == ToolbarKind.input) {
      return input(
        key: ValueKey(value),
        id: id(value),
        type: InputType.text,
        value: fieldText(),
        disabled: fieldsetDisabled || disabled && !item.focusableWhenDisabled,
        attributes: {...attrs, if (disabled) 'readonly': ''},
        events: {
          ...events,
          'input': (e) =>
              c.input(value, (e.currentTarget as web.HTMLInputElement).value),
        },
      );
    }
    final content =
        member?.child ??
        component.itemBuilder?.call(item) ??
        Component.text(item.label);
    return Component.element(
      key: ValueKey(value),
      tag: tag,
      id: id(value),
      attributes: {
        ...attrs,
        if (tag == 'button') 'type': 'button',
        if (tag == 'button' &&
            (fieldsetDisabled || disabled && !item.focusableWhenDisabled))
          'disabled': '',
        if (customButton) 'role': 'button',
        if (item.kind == ToolbarKind.link) 'role': 'link',
        if (item.kind == ToolbarKind.link && !disabled)
          'href': ?safeHref(item.href),
      },
      events: events,
      children: [content],
    );
  }

  @override
  Component build(BuildContext context) {
    initialStop = null;
    scheduleScan();
    final registry = SdkObservationScope.of(
      context,
      placement: placement,
      anchor: () => root.currentNode,
    );
    if (kIsWeb) {
      context.binding.addPostFrameCallback(() => bindObservation(registry));
    }
    final tree = div(
      key: root,
      id: component.id,
      attributes: {
        'role': 'toolbar',
        'aria-label': component.label,
        'aria-orientation': orientation,
        'data-slot': 'toolbar-root',
        if (fieldsetDisabled || c.disabled) 'aria-disabled': 'true',
      },
      [
        if (component.child case final child?)
          child
        else
          for (final p in c.parts) part(p, c.disabled),
      ],
    );
    return _ToolbarScope(host: this, child: tree);
  }
}

class _ToolbarScope extends InheritedComponent {
  const _ToolbarScope({required this.host, required super.child});
  final _ToolbarState host;
  @override
  bool updateShouldNotify(_ToolbarScope old) => true;
}

/// A stop in a toolbar for a control another component renders, such as a
/// toggle. The control marks its root with `data-toolbar-member` set to its
/// value.
sealed class JoinedToolbar {
  bool get disabled;
  String get orientation;
  void join(String value, ToolbarItem item, void Function() focus);
  void leave(String value);
  int tabIndex(String value, bool disabled);
  void didFocus(String value);

  /// Moves focus for an arrow, Home or End key and stops its propagation.
  bool key(String value, web.KeyboardEvent e);
}

class _ComposedJoint extends JoinedToolbar {
  _ComposedJoint(this._host);
  final _ToolbarState _host;
  @override
  bool get disabled => _host.c.disabled;
  @override
  String get orientation => _host.orientation;

  @override
  void join(String value, ToolbarItem item, void Function() focus) {
    _host.joined[value] = (item: item, focus: focus);
    _host.scheduleScan();
  }

  @override
  void leave(String value) {
    if (_host.joined.remove(value) != null && _host.mounted) {
      _host.scheduleScan();
    }
  }

  @override
  int tabIndex(String value, bool disabled) =>
      _host.memberTabIndex(value, disabled);

  @override
  void didFocus(String value) {
    _host.syncMembers();
    _host.c.didFocus(value, layout: _host.composition);
  }

  @override
  bool key(String value, web.KeyboardEvent e) {
    if (e.defaultPrevented || e.isComposing) return false;
    _host.syncMembers();
    final handled = _host.memberKey(value, e);
    if (handled) e.stopPropagation();
    return handled;
  }
}

typedef _TypedToolbar =
    PrimitiveInstance<SdkToolbarOptions, String?, ToolbarApi, ToolbarParts>;

/// Joins a typed [toolbarPrimitive] as one of its buttons.
class _TypedJoint extends JoinedToolbar {
  _TypedJoint(this._toolbar);
  static final _joints = Expando<_TypedJoint>();
  static _TypedJoint of(_TypedToolbar toolbar) =>
      _joints[toolbar] ??= _TypedJoint(toolbar);
  final _TypedToolbar _toolbar;
  ToolbarApi get _api => _toolbar.api;
  ToolbarItemState _view(String value) => _toolbar.parts.button.resolve(value);

  @override
  bool get disabled => _api.disabled;
  @override
  String get orientation => _api.orientation.name;

  @override
  void join(String value, ToolbarItem item, void Function() focus) => _api.join(
    value,
    focus: focus,
    disabled: item.disabled,
    focusableWhenDisabled: item.focusableWhenDisabled,
  );

  @override
  void leave(String value) => _api.leave(value);

  @override
  int tabIndex(String value, bool disabled) => _view(value).tabStop ? 0 : -1;

  @override
  void didFocus(String value) => _view(value).didFocus();

  @override
  bool key(String value, web.KeyboardEvent e) {
    if (e.defaultPrevented || e.isComposing) return false;
    final handled = _view(value).navigate(
      e.key,
      rtl:
          web.window
              .getComputedStyle(e.currentTarget as web.Element)
              .direction ==
          'rtl',
      modified: e.shiftKey || e.altKey || e.ctrlKey || e.metaKey,
    );
    if (handled) e.stopPropagation();
    return handled;
  }
}

/// Whether a disabled [SdkToolbarGroup], or a disabled group part of a typed
/// toolbar, contains [context].
bool toolbarGroupDisabled(BuildContext context) {
  if (context
          .dependOnInheritedComponentOfExactType<_ToolbarGroupScope>()
          ?.disabled ==
      true) {
    return true;
  }
  final typed = toolbarPrimitive.maybeOf(context);
  if (typed == null) return false;
  final group = enclosingParts(context, typed)['group'];
  return group is Map && group['disabled'] == true;
}

/// The nearest composed toolbar or typed [toolbarPrimitive], for controls
/// that take one of its stops.
JoinedToolbar? joinedToolbar(BuildContext context) {
  final scope = context.dependOnInheritedComponentOfExactType<_ToolbarScope>();
  final host = scope?.host;
  if (host != null && host.component.child != null) return host.joint;
  final typed = toolbarPrimitive.maybeOf(context);
  return typed == null ? null : _TypedJoint.of(typed);
}

/// A toolbar control mounted by a descendant of a composed [SdkToolbar].
class SdkToolbarMember extends StatelessComponent {
  const SdkToolbarMember({
    super.key,
    required this.item,
    this.buttonTag = 'button',
    this.attributes = const {},
    this.child,
  });

  /// Root element for a button. An anchor with an href keeps native link behavior.
  final String buttonTag;
  final Map<String, String> attributes;
  final Component? child;
  final ToolbarItem item;
  @override
  Component build(BuildContext context) {
    final scope = context
        .dependOnInheritedComponentOfExactType<_ToolbarScope>();
    if (scope == null) {
      throw StateError('SdkToolbarMember requires a composed SdkToolbar.');
    }
    scope.host.scheduleScan();
    return scope.host.part(
      item,
      scope.host.c.disabled || toolbarGroupDisabled(context),
      member: this,
    );
  }
}

/// A labelled group of composed toolbar controls. Disabling the group keeps
/// its members focusable when their items allow it, but prevents actions.
class SdkToolbarGroup extends StatelessComponent {
  const SdkToolbarGroup({
    super.key,
    required this.label,
    this.disabled = false,
    this.tag = 'div',
    this.attributes = const {},
    required this.child,
  });
  final String label, tag;
  final bool disabled;
  final Map<String, String> attributes;
  final Component child;
  @override
  Component build(BuildContext context) {
    final scope = context
        .dependOnInheritedComponentOfExactType<_ToolbarScope>();
    if (scope == null) {
      throw StateError('SdkToolbarGroup requires a composed SdkToolbar.');
    }
    scope.host.scheduleScan();
    final inactive =
        disabled || scope.host.c.disabled || toolbarGroupDisabled(context);
    return _ToolbarGroupScope(
      disabled: disabled || toolbarGroupDisabled(context),
      child: Component.element(
        tag: tag,
        attributes: {
          ...attributes,
          'role': 'group',
          'aria-label': label,
          'data-slot': 'toolbar-group',
          'data-orientation': scope.host.orientation,
          if (inactive) 'aria-disabled': 'true',
          if (inactive) 'data-disabled': '',
        },
        children: [child],
      ),
    );
  }
}

class _ToolbarGroupScope extends InheritedComponent {
  const _ToolbarGroupScope({required this.disabled, required super.child});
  final bool disabled;
  @override
  bool updateShouldNotify(_ToolbarGroupScope old) => old.disabled != disabled;
}

/// A structural divider perpendicular to the nearest toolbar.
class SdkToolbarSeparator extends StatelessComponent {
  const SdkToolbarSeparator({
    super.key,
    this.tag = 'div',
    this.attributes = const {},
  });
  final String tag;
  final Map<String, String> attributes;
  @override
  Component build(BuildContext context) {
    final scope = context
        .dependOnInheritedComponentOfExactType<_ToolbarScope>();
    if (scope == null) {
      throw StateError('SdkToolbarSeparator requires a toolbar ancestor.');
    }
    return SdkSeparator(
      vertical: !scope.host.c.vertical,
      builder: (attrs, _) => Component.element(
        tag: tag,
        attributes: {...attributes, ...attrs, 'data-slot': 'toolbar-separator'},
      ),
    );
  }
}

class _ToolbarPlacement with ObservationPlacement {}
