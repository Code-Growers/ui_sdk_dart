import 'group_labels.dart';
import 'dart:async';

import 'controller.dart';
import 'menu.dart';
import 'observation.dart';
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
typedef MenuParts = ({
  PrimitiveSlot<MenuTriggerProps, MenuTriggerState> trigger,
  PrimitiveSlot<void, MenuContentState> content,
  PrimitiveSlot<void, ({int depth})> viewport,
  PrimitiveSlot<String, MenuItemState> item,
  PrimitiveSlot<ItemIconProps, ItemIconState> itemIcon,
  PrimitiveSlot<String, ({String id, String? labelledBy})> group,
  PrimitiveSlot<String, ({String id})> groupLabel,
  PrimitiveSlot<void, ({String role})> separator,
  PrimitiveSlot<String, ({String? keys})> shortcut,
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

  Map<String, AgentMethod> _agentActions() {
    final c = _controller;
    MenuEntry? resolve(Object? input) {
      if (input is! String) return null;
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

      visit(c.entries);
      final byId = all.where((e) => e.id == input);
      if (byId.length == 1) return byId.single;
      final byLabel = all.where((e) => e.label == input);
      return byLabel.length == 1 ? byLabel.single : null;
    }

    return {
      'open': (args) => args.isEmpty && (c.open || setOpen(true) && c.open),
      'close': (args) => args.isEmpty && (!c.open || setOpen(false) && !c.open),
      'select': (args) {
        if (args.length != 1) return false;
        final entry = resolve(args.single);
        if (entry == null ||
            entry.disabled ||
            entry.kind == MenuEntryKind.submenu ||
            c.pending(entry.id)) {
          return false;
        }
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
      bindings: (api) => {'group-label': api._groupLabels.bind},
      parts: (_, api) => (
        trigger: PrimitiveSlot<MenuTriggerProps, MenuTriggerState>(
          (props) => (
            open: api.controller.open,
            expanded:
                api.controller.open &&
                (api.controller.activeTrigger == null ||
                    api.controller.activeTrigger == props.id),
            menu: api.id,
          ),
        ),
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
      ),
    );
