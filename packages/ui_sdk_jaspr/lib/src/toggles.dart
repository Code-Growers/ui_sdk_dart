import 'disclosure_panel.dart';
import 'disclosure_trigger.dart';
import 'button_element.dart';
import 'input_source.dart';
export 'check_controls.dart';
import 'primitive.dart';
import 'dom_part.dart';
import 'part_styles.dart';
import 'toolbar.dart' show JoinedToolbar, joinedToolbar, toolbarGroupDisabled;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

class SdkToggle extends StatefulComponent {
  const SdkToggle({
    super.key,
    this.pressed,
    this.mixed,
    this.value,
    this.label,
    this.onChanged,
    required this.child,
    this.id,
    this.tag = 'button',
    this.attributes = const {},
    this.defaultPressed = false,
    this.defaultMixed = false,
    this.disabled,
    this.focusableWhenDisabled = false,
    this.controller,
    this.onChange,
  });
  final String? id;
  final String tag;
  final Map<String, String> attributes;
  final String? value, label;
  final bool? pressed, mixed, disabled;
  final bool defaultPressed, defaultMixed, focusableWhenDisabled;
  final void Function(bool)? onChanged;
  final void Function(ToggleChange)? onChange;
  final ToggleController? controller;
  final Component child;
  @override
  State<SdkToggle> createState() => _Toggle();
}

class _Toggle extends State<SdkToggle> {
  static var _toolbarMembers = 0;
  final element = ButtonElementBinding();
  // A toolbar stop for this toggle. Toggles in different groups may share a
  // value, so the toolbar tracks each mounted toggle separately.
  final toolbarValue = 'ui-toggle-${++_toolbarMembers}';
  JoinedToolbar? toolbar;

  @override
  void dispose() {
    toolbar?.leave(toolbarValue);
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final w = component;
    final group = toggleGroupPrimitive.maybeOf(context, nearest: true)?.api;
    final toolbar = joinedToolbar(context);
    if (!identical(toolbar, this.toolbar)) {
      this.toolbar?.leave(toolbarValue);
      this.toolbar = toolbar;
    }
    final roving = group != null || toolbar != null;
    return SdkPrimitive(
      definition: togglePrimitive,
      observationLabel: w.label,
      options: ToggleOptions(
        group: group,
        value: w.value ?? w.id,
        label: w.label,
        pressed: w.pressed,
        mixed: w.mixed,
        defaultPressed: w.defaultPressed,
        defaultMixed: w.defaultMixed,
        disabled:
            (w.disabled ??
                (group == null &&
                    (w.pressed != null || w.mixed != null) &&
                    w.onChanged == null &&
                    w.onChange == null)) ||
            toolbar != null &&
                (toolbar.disabled || toolbarGroupDisabled(context)),
        controller: w.controller,
        onFocus: () {
          final el = element.node.currentNode;
          if (el == null) return;
          el.focus();
          // Like the toolbar's own focus requests, do not wait for the event.
          toolbar?.didFocus(toolbarValue);
        },
        onChange: (event) {
          w.onChange?.call(event);
          if (!event.cancelled) w.onChanged?.call(event.value);
        },
      ),
      builder: (instance) {
        final root = instance.parts.root.resolve(null);
        void claimToolbarStop() {
          instance.api.didFocus();
          toolbar!.didFocus(toolbarValue);
        }

        toolbar?.join(
          toolbarValue,
          ToolbarItem.button(
            toolbarValue,
            w.label ?? '',
            disabled: root.disabled,
          ),
          () => element.node.currentNode?.focus(),
        );
        return element.render(
          tag: w.tag,
          id: w.id,
          disabled: root.disabled,
          focusableWhenDisabled: roving || w.focusableWhenDisabled,
          tabIndex: toolbar != null
              ? toolbar.tabIndex(toolbarValue, root.disabled)
              : instance.api.tabIndex,
          onFocus: toolbar != null
              ? claimToolbarStop
              : group == null
              ? null
              : instance.api.didFocus,
          onKeyDown: toolbar != null
              ? (event) => toolbar.key(toolbarValue, event)
              : group == null
              ? null
              : (event) => instance.api.move(
                  event.key,
                  rtl:
                      web.window
                          .getComputedStyle(event.currentTarget as web.Element)
                          .direction ==
                      'rtl',
                  modified:
                      event.shiftKey ||
                      event.ctrlKey ||
                      event.altKey ||
                      event.metaKey,
                ),
          activate: (event) {
            if (roving) {
              final el = event.currentTarget as web.HTMLElement;
              if (!el.matches(':focus')) {
                el.focus(web.FocusOptions(preventScroll: true));
              }
              // The focus event does not fire while the window is inactive.
              // The press still makes this toggle the toolbar's tab stop.
              if (toolbar != null) claimToolbarStop();
            }
            root.press(event);
          },
          child: w.child,
          attributes: {
            ...w.attributes,
            'data-slot': 'toggle',
            if (toolbar != null) 'data-toolbar-member': toolbarValue,
            if (instance.api.orientation?.name ?? toolbar?.orientation
                case final direction?)
              'data-orientation': direction,
            'aria-pressed': root.mixed ? 'mixed' : root.pressed.toString(),
            if (root.pressed) 'data-pressed': '',
            if (root.mixed) 'data-mixed': '',
          },
        );
      },
    );
  }
}

/// A decorative icon inside a toggle. Directional icons can mirror in RTL.
class SdkToggleIcon extends StatelessComponent {
  const SdkToggleIcon({super.key, required this.child, this.mirror = false});
  final Component child;
  final bool mirror;

  @override
  Component build(BuildContext context) {
    final instance = togglePrimitive.maybeOf(context, nearest: true);
    Component icon(bool flip) => SdkDomPart(
      slot: 'icon',
      dataSlot: 'toggle-icon',
      tag: 'span',
      attributes: {'aria-hidden': 'true', if (flip) 'data-mirror': ''},
      bind: _bindToggleIcon,
      children: [child],
    );
    if (instance == null) return icon(mirror);
    return SdkPrimitivePart(
      slot: 'icon',
      properties: {'mirror': mirror},
      builder: (props) => icon(
        instance.parts.icon
            .resolve(ToggleIconProps(mirror: props['mirror'] == true))
            .mirror,
      ),
    );
  }
}

final _itemIcons = Expando<int>(), _groupIcons = Expando<int>();
void Function() _bindToggleIcon(web.Element el) {
  web.Element? item, group;
  late final web.MutationObserver observer;
  final path = <web.Node, web.Node>{};

  void mark(web.Element? node, Expando<int> counts, String attr, int delta) {
    if (node == null) return;
    final count = (counts[node] ?? 0) + delta;
    counts[node] = count == 0 ? null : count;
    if (count == 0) {
      node.removeAttribute(attr);
    } else if (!node.hasAttribute(attr)) {
      node.setAttribute(attr, '');
    }
  }

  void sync() {
    observer.disconnect();
    path.clear();
    ensureMirrorStyle(el);
    final nextItem = el.parentElement?.closest(
      '[data-slot=toggle], [aria-pressed]',
    );
    final nextGroup = nextItem?.parentElement?.closest(
      '[data-slot=toggle-group]',
    );
    if (nextItem != item) mark(item, _itemIcons, 'data-has-icon', -1);
    if (nextGroup != group) mark(group, _groupIcons, 'data-has-icons', -1);
    // Jaspr reconciles DOM attributes when the owner rebuilds. Restore a
    // removed marker without counting its icon twice.
    mark(nextItem, _itemIcons, 'data-has-icon', nextItem == item ? 0 : 1);
    mark(nextGroup, _groupIcons, 'data-has-icons', nextGroup == group ? 0 : 1);
    item = nextItem;
    group = nextGroup;

    final changes = web.MutationObserverInit(
      childList: true,
      attributeFilter: [
        'data-slot'.toJS,
        'aria-pressed'.toJS,
        'data-has-icon'.toJS,
        'data-has-icons'.toJS,
      ].toJS,
    );
    for (web.Node child = el; child.parentNode != null;) {
      final parent = child.parentNode!;
      path[parent] = child;
      observer.observe(parent, changes);
      child = parent;
    }
    final doc = el.ownerDocument;
    if (!el.isConnected && doc != null) {
      observer.observe(
        doc,
        web.MutationObserverInit(childList: true, subtree: true),
      );
    }
  }

  void changed(JSArray<web.MutationRecord> records) {
    for (final record in records.toDart) {
      if (record.type == 'attributes' || !path.containsKey(record.target)) {
        sync();
        return;
      }
      final child = path[record.target];
      for (var i = 0; i < record.removedNodes.length; i++) {
        if (record.removedNodes.item(i) == child) {
          sync();
          return;
        }
      }
    }
  }

  observer = web.MutationObserver(changed.toJS);
  sync();
  return () {
    observer.disconnect();
    mark(item, _itemIcons, 'data-has-icon', -1);
    mark(group, _groupIcons, 'data-has-icons', -1);
  };
}

class SdkCollapsible extends StatefulComponent {
  const SdkCollapsible({
    super.key,
    required this.id,
    this.expanded,
    this.onChanged,
    this.onOpenChangeComplete,
    this.defaultOpen = false,
    this.disabled,
    this.controller,
    this.onChange,
    this.keepMounted = false,
    this.hiddenUntilFound = false,
    this.triggerTag = 'button',
    this.triggerAttributes = const {},
    required this.trigger,
    required this.content,
  });
  final String id;
  final bool hiddenUntilFound;
  final bool? expanded, disabled;
  final bool defaultOpen, keepMounted;
  final void Function(bool)? onChanged, onOpenChangeComplete;
  final void Function(CollapsibleChange)? onChange;
  final CollapsibleController? controller;
  final String triggerTag;
  final Map<String, String> triggerAttributes;
  final Component trigger, content;
  @override
  State<SdkCollapsible> createState() => _Collapsible();
}

class _Collapsible extends State<SdkCollapsible> {
  final node = GlobalNodeKey<web.HTMLElement>();
  final input = InputSource();
  @override
  void initState() {
    super.initState();
    if (kIsWeb) input.attach();
  }

  @override
  void dispose() {
    if (kIsWeb) input.dispose();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final w = component;
    return SdkPrimitive(
      definition: collapsiblePrimitive,
      confirm: w.triggerAttributes['data-agent-confirm'],
      options: CollapsibleOptions(
        open: w.expanded,
        defaultOpen: w.defaultOpen,
        disabled: w.disabled ?? false,
        controller: w.controller,
        onOpenChangeComplete: w.onOpenChangeComplete,
        onFocus: () => node.currentNode?.focus(),
        onChange: (change) {
          w.onChange?.call(change);
          if (!change.cancelled) w.onChanged?.call(change.value);
        },
      ),
      builder: (instance) {
        final root = instance.parts.root.resolve(null);
        final trigger = instance.parts.trigger.resolve(null);
        final panel = instance.parts.panel.resolve(
          CollapsiblePanelProps(
            keepMounted: w.keepMounted,
            hiddenUntilFound: w.hiddenUntilFound,
          ),
        );
        final attrs = {
          if (root.open) 'data-open': '' else 'data-closed': '',
          if (root.disabled) 'data-disabled': '',
        };
        return div(
          attributes: {...attrs, 'data-slot': 'collapsible'},
          [
            DisclosurePanel(
              id: w.id,
              slot: 'collapsible-panel',
              animateOnToggle: true,
              open: panel.open,
              opening: panel.opening,
              keepMounted: w.keepMounted,
              hiddenUntilFound: w.hiddenUntilFound,
              attributes: {if (root.disabled) 'data-disabled': ''},
              onComplete: instance.api.settled,
              focusTrigger: () => node.currentNode?.focus(
                web.FocusOptions(preventScroll: true),
              ),
              onReveal: (event) =>
                  InputSource.run(event, () => panel.reveal(event)),
              triggerBuilder: (present) => disclosureTrigger(
                tag: w.triggerTag,
                key: node,
                disabled: trigger.disabled,
                attributes: {
                  ...w.triggerAttributes,
                  ...attrs,
                  'data-slot': 'collapsible-trigger',
                  'aria-expanded': '${trigger.open}',
                  if (present) 'aria-controls': w.id,
                  if (trigger.disabled) 'aria-disabled': 'true',
                },
                press: trigger.press,
                child: w.trigger,
              ),
              builder: () => w.content,
            ),
          ],
        );
      },
    );
  }
}
