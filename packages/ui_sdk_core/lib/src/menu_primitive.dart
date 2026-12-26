import 'group_labels.dart';
import 'dart:async';

import 'controller.dart';
import 'menu.dart';
import 'observation.dart';
import 'popover.dart' show PointerPosition;
import 'popup_triggers.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

class SdkMenuOptions {
  /// Renders [controller]'s entries.
  const SdkMenuOptions({
    required this.id,
    required SdkMenuController this.controller,
    this.label = 'Menu',
  }) : items = const [],
       open = null,
       defaultOpen = false,
       onOpenChange = null,
       onPayloadChange = null,
       onAction = null,
       onCheckedChange = null,
       onValueChange = null,
       itemShortcuts = true,
       loop = true,
       delay = const Duration(milliseconds: 100),
       dismissible = true,
       onDismissAttempt = null,
       onSubmenuClose = null;

  /// A non-null [open] gives ownership of the open state to the caller.
  const SdkMenuOptions.declarative({
    required this.id,
    required this.items,
    this.label = 'Menu',
    this.open,
    this.defaultOpen = false,
    this.onOpenChange,
    this.onPayloadChange,
    this.onAction,
    this.onCheckedChange,
    this.onValueChange,
    this.itemShortcuts = true,
    this.loop = true,
    this.delay = const Duration(milliseconds: 100),
    this.dismissible = true,
    this.onDismissAttempt,
    this.onSubmenuClose,
  }) : controller = null;

  /// The menu's id, which prefixes its panels and items.
  final String id;
  final SdkMenuController? controller;

  /// The accessible name of the menu and its built-in trigger.
  final String label;
  final List<MenuEntry> items;

  /// Asked before an open submenu closes; a cancelled change keeps it open.
  final void Function(String submenu, ValueChange<bool, SubmenuCloseReason>)?
  onSubmenuClose;
  final bool? open;
  final bool defaultOpen;
  final void Function(PopupOpenChange<MenuReason, Object?> change)?
  onOpenChange;
  final void Function(ValueChange<Object?, MenuReason> change)? onPayloadChange;
  final FutureOr<void> Function(String id)? onAction;
  final void Function(String id, ValueChange<bool, MenuReason> change)?
  onCheckedChange;

  /// Reports radio group changes by group id.
  final void Function(String group, ValueChange<String, MenuReason> change)?
  onValueChange;
  final bool itemShortcuts, loop, dismissible;

  /// How long a hovered submenu waits before it opens.
  final Duration delay;
  final void Function(MenuReason reason)? onDismissAttempt;
}

class MenuTriggerProps {
  const MenuTriggerProps(this.id, {this.payload, this.disabled = false});
  final String id;
  final Object? payload;
  final bool disabled;
}

typedef MenuTriggerState = ({bool open, bool expanded, String menu});
typedef MenuContentState = ({bool open, int depth, String label});
typedef MenuItemState = ({
  String id,
  String label,
  MenuEntryKind kind,
  bool active,
  bool checked,
  bool disabled,
  bool destructive,
  bool pending,
  String? shortcut,
  void Function() highlight,
  void Function({ActionInput input}) press,
});

/// A checkbox item, from a [MenuEntryKind.checkbox] entry. [press] toggles
/// it, closing the menu only when the entry closes on select.
typedef MenuCheckboxItemState = ({
  String id,
  String label,
  bool active,
  bool checked,
  bool disabled,
  void Function() highlight,
  void Function({ActionInput input}) press,
});

/// A radio item, from a [MenuEntryKind.radio] entry: the [value] it gives
/// its radio [group]. [press] checks it; pressing the checked item changes
/// nothing but still closes a menu whose entry closes on select.
typedef MenuRadioItemState = ({
  String id,
  String label,
  String group,
  String value,
  bool active,
  bool checked,
  bool disabled,
  void Function() highlight,
  void Function({ActionInput input}) press,
});

/// A radio group by its key: a [MenuRadioGroup]'s id or the `group` its
/// radio items name. [value] is the checked item's value, or null.
typedef MenuRadioGroupState = ({String id, String? labelledBy, String? value});

/// The check or dot inside the checkbox or radio item it's keyed by. It's
/// decoration, hidden from assistive technology, and typically rendered only
/// while [checked].
typedef MenuItemIndicatorState = ({bool checked, bool disabled});

/// An area that opens the menu at the pointer on right-click or a long
/// press, or at itself from the keyboard. [open] while the menu is open from
/// this area. [openAt] opens it with the area's payload, at [point] in
/// popup viewport coordinates, or at the area itself without one. Opening
/// again while open moves the menu to the new point.
typedef MenuContextTriggerState = ({
  bool open,
  bool disabled,
  void Function({PointerPosition? point}) openAt,
});

typedef MenuParts = ({
  PrimitiveSlot<MenuTriggerProps, MenuTriggerState> trigger,
  PrimitiveSlot<void, MenuContentState> content,
  PrimitiveSlot<void, ({int depth})> viewport,
  PrimitiveSlot<void, ({bool open})> arrow,
  PrimitiveSlot<String, MenuItemState> item,
  PrimitiveSlot<ItemIconProps, ItemIconState> itemIcon,
  PrimitiveSlot<String, ({String id, String? labelledBy})> group,
  PrimitiveSlot<String, ({String id})> groupLabel,
  PrimitiveSlot<void, ({String role})> separator,
  PrimitiveSlot<String, ({String? keys})> shortcut,
  PrimitiveSlot<String, MenuCheckboxItemState> checkboxItem,
  PrimitiveSlot<String, MenuRadioGroupState> radioGroup,
  PrimitiveSlot<String, MenuRadioItemState> radioItem,
  PrimitiveSlot<String, MenuItemIndicatorState> itemIndicator,
  PrimitiveSlot<MenuTriggerProps, MenuContextTriggerState> contextTrigger,
});

class MenuApi {
  MenuApi._(this._context) {
    SdkMenuOptions? previous;
    void bind(SdkMenuOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          (old.open == null) != (options.open == null) ||
          old.loop != options.loop ||
          old.delay != options.delay ||
          old.dismissible != options.dismissible) {
        _create(keep: old != null);
      } else {
        if (!identical(old.items, options.items)) {
          _controller.replaceEntries(options.items);
        }
        _controller.itemShortcuts = options.itemShortcuts;
        if (options.open case final open?) _controller.syncOpen(open);
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      _detach?.call();
      if (_owned) _controller.dispose();
    });
  }

  final PrimitiveContext<SdkMenuOptions, bool> _context;
  late final _groupLabels = BoundGroupLabels(() {
    if (_context.mounted) _context.notifyListeners();
  });
  late SdkMenuController _controller;
  void Function()? _detach;
  bool _owned = false;

  SdkMenuController get controller => _controller;
  SdkMenuOptions get options => _context.options;
  String get id => options.id;
  String itemId(String item) => '$id-item-${Uri.encodeComponent(item)}';

  /// A group's id. A name with spaces still makes one id.
  String groupId(String group) => '$id-group-${Uri.encodeComponent(group)}';

  late final _triggers = PopupTriggers(_context);

  /// Whether a rendered trigger can be used now, or null while none is
  /// rendered. The renderer asks `enabled` with the props of a trigger part.
  void bindRenderedTriggers(
    bool? Function(bool Function(Map<String, Object?> props) enabled) usable,
  ) {
    if (_context.mounted) _triggers.rendered = usable;
  }

  String? get _unavailable {
    if (_controller.open) return null;
    // A hosted trigger registers itself. One read for its state only says
    // nothing of whether that one is disabled.
    return switch (_controller.agentTriggersUsable(owner: id)) {
      true => null,
      false => _triggers.usable ? null : 'its trigger is disabled',
      null => _triggers.unavailable,
    };
  }

  bool setOpen(bool open) => _context.mounted && _controller.setOpen(open);

  void _use(SdkMenuController next, {bool owned = false}) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    if (_owned) _controller.dispose();
    _owned = owned;
    _controller = next;
    _detach = _context.listenTo(next, () {
      if (!_context.setState(next.open)) _context.notifyListeners();
    });
    _context.setState(next.open);
  }

  void _create({required bool keep}) {
    final o = options;
    final before = keep ? _controller : null;
    _use(
      SdkMenuController(
        o.items,
        loop: o.loop,
        dismissible: o.dismissible,
        onDismissAttempt: (reason) =>
            _context.options.onDismissAttempt?.call(reason),
        itemShortcuts: o.itemShortcuts,
        initialOpen: before?.open ?? o.defaultOpen,
        controlledOpen: o.open,
        hoverDelay: o.delay,
        onAction: o.onAction == null
            ? null
            : (id) => _context.options.onAction?.call(id),
        onOpenChange: (change) => _context.options.onOpenChange?.call(change),
        onSubmenuClose: (submenu, change) =>
            _context.options.onSubmenuClose?.call(submenu, change),
        onPayloadChange: (change) =>
            _context.options.onPayloadChange?.call(change),
        onCheckedChange: (id, change) =>
            _context.options.onCheckedChange?.call(id, change),
        onRadioChange: (group, change) =>
            _context.options.onValueChange?.call(group, change),
      ),
      owned: true,
    );
  }

  MenuEntry? _entry(String id) {
    MenuEntry? find(List<MenuEntry> entries) {
      for (final entry in entries) {
        if (entry.id == id) return entry;
        if (find(entry.children) case final found?) return found;
      }
      return null;
    }

    return find(_controller.entries);
  }

  MenuItemState _item(String id) {
    final c = _controller;
    final entry = _entry(id);
    if (entry == null) throw ArgumentError.value(id, 'id');
    return (
      id: itemId(id),
      label: entry.label,
      kind: entry.kind,
      active: c.active == id,
      checked: c.checked(entry),
      disabled: entry.disabled,
      destructive: entry.destructive,
      pending: c.pending(id),
      shortcut: entry.shortcut,
      highlight: () {
        if (_context.mounted) c.highlight(id);
      },
      press: ({input = const ActionInput()}) {
        if (!_context.mounted || entry.disabled) return;
        if (entry.kind == MenuEntryKind.submenu) {
          c.enter(id);
        } else {
          unawaited(c.choose(id, input));
        }
      },
    );
  }

  MenuEntry _checkable(String id, MenuEntryKind kind) {
    final entry = _entry(id);
    if (entry == null || entry.kind != kind) {
      throw ArgumentError.value(id, 'id', 'Not a ${kind.name} item');
    }
    return entry;
  }

  MenuCheckboxItemState _checkboxItem(String id) {
    _checkable(id, MenuEntryKind.checkbox);
    final item = _item(id);
    return (
      id: item.id,
      label: item.label,
      active: item.active,
      checked: item.checked,
      disabled: item.disabled,
      highlight: item.highlight,
      press: item.press,
    );
  }

  MenuRadioItemState _radioItem(String id) {
    final entry = _checkable(id, MenuEntryKind.radio);
    final item = _item(id);
    return (
      id: item.id,
      label: item.label,
      group: _controller.radioGroupOf(id)!,
      value: entry.radioValue ?? entry.id,
      active: item.active,
      checked: item.checked,
      disabled: item.disabled,
      highlight: item.highlight,
      press: item.press,
    );
  }

  MenuRadioGroupState _radioGroup(String group) => (
    id: groupId(group),
    labelledBy: _groupLabels.labelledBy(group, '${groupId(group)}-label'),
    value: _controller.radioValue(group),
  );

  MenuItemIndicatorState _itemIndicator(String id) {
    final entry = _entry(id);
    return (
      checked: entry != null && _controller.checked(entry),
      disabled: entry?.disabled ?? false,
    );
  }

  MenuContextTriggerState _contextTrigger(MenuTriggerProps props) {
    _triggers.saw(props.id, disabled: props.disabled);
    return (
      open: _controller.open && _controller.activeTrigger == props.id,
      disabled: props.disabled,
      openAt: ({point}) {
        if (!_context.mounted || props.disabled) return;
        _controller.triggerFrom(
          props.id,
          payload: props.payload,
          toggle: false,
          reason: MenuReason.contextTrigger,
          anchor: point == null
              ? null
              : (x: point.x, y: point.y, width: 0, height: 0),
        );
      },
    );
  }

  /// The entries an agent can select, those of submenus included.
  List<MenuEntry> _agentEntries() {
    final all = <MenuEntry>[];
    void visit(List<MenuEntry> entries) {
      for (final entry in entries) {
        if (entry.kind != MenuEntryKind.separator &&
            entry.kind != MenuEntryKind.group) {
          all.add(entry);
        }
        visit(entry.children);
      }
    }

    visit(_controller.entries);
    return all;
  }

  Iterable<AgentItem> _agentItems() => [
    for (final entry in _agentEntries())
      AgentItem(
        entry.id,
        entry.label,
        disabled: entry.disabled,
        confirm: _controller.agentConfirm(entry.id),
      ),
  ];

  /// The entry a select names, while it can be selected.
  MenuEntry? _selectable(List<Object?> args) {
    if (args.length != 1 || args.single is! String) return null;
    final all = _agentEntries();
    final byId = all.where((e) => e.id == args.single);
    final byLabel = all.where((e) => e.label == args.single);
    final entry = byId.length == 1
        ? byId.single
        : byLabel.length == 1
        ? byLabel.single
        : null;
    return entry == null ||
            entry.disabled ||
            entry.kind == MenuEntryKind.submenu ||
            _controller.pending(entry.id)
        ? null
        : entry;
  }

  Map<String, AgentMethod> _agentActions() {
    final c = _controller;

    return {
      'open': (args) => args.isEmpty && (c.open || setOpen(true) && c.open),
      'close': (args) => args.isEmpty && (!c.open || setOpen(false) && !c.open),
      'select': (args) {
        final entry = _selectable(args);
        if (entry == null) return false;
        if (!c.open && !setOpen(true)) return false;
        unawaited(c.choose(entry.id));
        return true;
      },
    };
  }
}

final menuPrimitive =
    PrimitiveDefinition<SdkMenuOptions, bool, MenuApi, MenuParts>(
      name: 'menu',
      schema: primitiveSchemas['menu']!,
      initial: (options) =>
          options.controller?.open ?? options.open ?? options.defaultOpen,
      api: MenuApi._,
      observedKey: 'open',
      restore: (api, open) => api.setOpen(open),
      agentActions: (_, api) => api._agentActions(),
      agentItems: (_, api) => api._agentItems(),
      agentUnavailable: (api) => api._unavailable,
      agentTakes: (api, step) =>
          step.action != 'select' || api._selectable(step.arguments) != null,
      bindings: (api) => {
        'group-label': api._groupLabels.bind,
        'trigger': api._triggers.bind,
        'context-trigger': api._triggers.bind,
      },
      parts: (_, api) => (
        trigger: PrimitiveSlot<MenuTriggerProps, MenuTriggerState>((props) {
          // Read for its state only, beside a trigger that is hosted.
          if (api.controller.agentTriggersUsable(owner: api.id) == null) {
            api._triggers.saw(props.id, disabled: props.disabled);
          }
          return (
            open: api.controller.open,
            expanded:
                api.controller.open &&
                (api.controller.activeTrigger == null ||
                    api.controller.activeTrigger == props.id),
            menu: api.id,
          );
        }),
        content: PrimitiveSlot<void, MenuContentState>(
          (_) => (
            open: api.controller.open,
            depth: api.controller.path.length,
            label: api.options.label,
          ),
        ),
        viewport: PrimitiveSlot<void, ({int depth})>(
          (_) => (depth: api.controller.path.length),
        ),
        arrow: PrimitiveSlot<void, ({bool open})>(
          (_) => (open: api.controller.open),
        ),
        item: PrimitiveSlot<String, MenuItemState>(api._item),
        itemIcon: PrimitiveSlot<ItemIconProps, ItemIconState>(
          (icon) => itemIconState('menu-item-icon', icon),
        ),
        group: PrimitiveSlot<String, ({String id, String? labelledBy})>(
          (group) => (
            id: api.groupId(group),
            labelledBy: api._groupLabels.labelledBy(
              group,
              '${api.groupId(group)}-label',
            ),
          ),
        ),
        groupLabel: PrimitiveSlot<String, ({String id})>(
          (group) => (id: '${api.groupId(group)}-label'),
        ),
        separator: PrimitiveSlot<void, ({String role})>(
          (_) => (role: 'separator'),
        ),
        shortcut: PrimitiveSlot<String, ({String? keys})>(
          (id) => (keys: api._entry(id)?.shortcut),
        ),
        checkboxItem: PrimitiveSlot<String, MenuCheckboxItemState>(
          api._checkboxItem,
        ),
        radioGroup: PrimitiveSlot<String, MenuRadioGroupState>(api._radioGroup),
        radioItem: PrimitiveSlot<String, MenuRadioItemState>(api._radioItem),
        itemIndicator: PrimitiveSlot<String, MenuItemIndicatorState>(
          api._itemIndicator,
        ),
        contextTrigger:
            PrimitiveSlot<MenuTriggerProps, MenuContextTriggerState>(
              api._contextTrigger,
            ),
      ),
    );
