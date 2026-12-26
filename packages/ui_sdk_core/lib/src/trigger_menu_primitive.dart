import 'group_labels.dart';
import 'controller.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'select.dart';
import 'token_input.dart';
import 'trigger_menu.dart';

class SdkTriggerMenuOptions {
  /// Renders [controller]'s suggestions.
  const SdkTriggerMenuOptions({
    required this.id,
    required TriggerMenuController this.controller,
    this.label = 'Suggestions',
    this.editorLocked = false,
  }) : editor = null,
       editorAdapter = null,
       triggers = const [],
       open = null,
       onOpenChange = null,
       onQueryChange = null,
       onSelect = null,
       onSubmit = null,
       autoHighlight = true,
       onHighlight = null,
       loop = true,
       plainText = false,
       dismissible = true,
       onDismissAttempt = null;

  /// Suggests [triggers] while typing in [editor], a token editor, or
  /// [editorAdapter], an external text editor. A non-null [open] gives
  /// ownership of the open state to the caller.
  const SdkTriggerMenuOptions.declarative({
    required this.id,
    required this.triggers,
    this.editor,
    this.editorAdapter,
    this.label = 'Suggestions',
    this.open,
    this.onOpenChange,
    this.onQueryChange,
    this.onSelect,
    this.onSubmit,
    this.autoHighlight = true,
    this.onHighlight,
    this.loop = true,
    this.plainText = false,
    this.dismissible = true,
    this.onDismissAttempt,
    this.editorLocked = false,
  }) : controller = null;

  /// Prefixes the list and option ids.
  final String id;
  final TriggerMenuController? controller;

  /// Whether the editor is disabled or read-only, so nothing can be chosen. A
  /// [TokenInputController] that mounted editors share and a
  /// [TextEditorAdapter] with `isReadOnly` tell it themselves.
  final bool editorLocked;
  final TokenInputController? editor;
  final TextEditorAdapter? editorAdapter;
  final String label;
  final List<TriggerDefinition> triggers;
  final bool? open;
  final void Function(ValueChange<bool, TriggerMenuReason> change)?
  onOpenChange;
  final void Function(TriggerMatch match, TriggerArgument? argument)?
  onQueryChange;
  final void Function(TriggerSelection selection)? onSelect;
  final void Function()? onSubmit;
  final bool autoHighlight, loop, plainText, dismissible;

  /// Runs when the highlight moves, with the item's index among the
  /// matching items, so a virtualized list can scroll to it.
  final void Function(String? value, int index)? onHighlight;
  final void Function(TriggerMenuReason reason)? onDismissAttempt;
}

/// The editor. Report keys with [key]; a handled key returns true.
typedef TriggerMenuInputState = ({
  bool open,
  String listId,
  String? activeId,
  bool Function(String key) key,
});
typedef TriggerMenuContentState = ({bool open, String? query, String? trigger});

/// An item. [index] is its place among the [count] matching items, -1 when
/// it doesn't match, for a virtualized list's `aria-posinset` and
/// `aria-setsize`.
typedef TriggerMenuItemState = ({
  String id,
  String label,
  bool active,
  bool disabled,
  int index,
  int count,
  void Function() press,
});
typedef TriggerMenuParts = ({
  PrimitiveSlot<void, TriggerMenuInputState> input,
  PrimitiveSlot<void, TriggerMenuContentState> content,
  PrimitiveSlot<void, ({String id, String label, List<SelectOption> items})>
  list,
  PrimitiveSlot<String, TriggerMenuItemState> item,
  PrimitiveSlot<ItemIconProps, ItemIconState> itemIcon,
  PrimitiveSlot<String, ({String id, String? labelledBy})> group,
  PrimitiveSlot<String, ({String id})> groupLabel,
  PrimitiveSlot<void, ({String role})> separator,
  PrimitiveSlot<void, ({bool empty})> empty,
  PrimitiveSlot<void, ({bool loading, Object? error, bool pending})> status,
  PrimitiveSlot<void, ({String? hint})> hint,
});

class TriggerMenuApi {
  TriggerMenuApi._(this._context) {
    SdkTriggerMenuOptions? previous;
    void bind(SdkTriggerMenuOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          old.editor != options.editor ||
          old.editorAdapter != options.editorAdapter ||
          !identical(old.triggers, options.triggers) ||
          (old.open == null) != (options.open == null) ||
          old.autoHighlight != options.autoHighlight ||
          old.loop != options.loop ||
          old.plainText != options.plainText ||
          old.dismissible != options.dismissible) {
        _create();
      } else if (options.open case final open?) {
        _controller.syncOpen(open);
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

  final PrimitiveContext<SdkTriggerMenuOptions, bool> _context;
  late final _groupLabels = BoundGroupLabels(() {
    if (_context.mounted) _context.notifyListeners();
  });
  late TriggerMenuController _controller;
  void Function()? _detach;
  bool _owned = false;

  TriggerMenuController get controller => _controller;
  SdkTriggerMenuOptions get options => _context.options;
  String get listId => '${options.id}-suggestions';
  String optionId(String value) => '$listId-${Uri.encodeComponent(value)}';

  bool setOpen(bool open) => _context.mounted && _controller.setOpen(open);

  void _use(TriggerMenuController next, {bool owned = false}) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    if (_owned) _controller.dispose();
    _owned = owned;
    _controller = next;
    final release = next.bindEditorLocked(
      () => options.editorLocked || _context.formDisabled,
    );
    final stop = _context.listenTo(next, () {
      if (!_context.setState(next.open)) _context.notifyListeners();
    });
    _detach = () {
      release();
      stop();
    };
    _context.setState(next.open);
  }

  void _create() {
    final o = options;
    _use(
      TriggerMenuController(
        o.editor,
        o.triggers,
        editorAdapter: o.editorAdapter,
        loop: o.loop,
        plainText: o.plainText,
        autoHighlight: o.autoHighlight,
        onHighlight: (value, index) =>
            _context.options.onHighlight?.call(value, index),
        dismissible: o.dismissible,
        controlledOpen: o.open,
        onSelect: (selection) => _context.options.onSelect?.call(selection),
        onSubmit: () => _context.options.onSubmit?.call(),
        onOpenChange: (change) => _context.options.onOpenChange?.call(change),
        onQueryChange: (match, argument) =>
            _context.options.onQueryChange?.call(match, argument),
        onDismissAttempt: (reason) =>
            _context.options.onDismissAttempt?.call(reason),
      ),
      owned: true,
    );
  }

  bool _key(String key) {
    final c = _controller;
    if (!_context.mounted || !c.open) return false;
    switch (key) {
      case 'ArrowDown':
        c.move(1);
      case 'ArrowUp':
        c.move(-1);
      case 'Enter':
        return c.accept();
      case 'Tab':
        return c.accept(tab: true);
      case 'Escape':
        c.dismiss();
      default:
        return false;
    }
    return true;
  }

  TriggerMenuItemState _item(String value) {
    final c = _controller;
    final index = c.items.indexWhere((o) => o.value == value);
    final item = index < 0 ? null : c.items[index];
    return (
      id: optionId(value),
      label: item?.label ?? value,
      active: c.active == value,
      disabled: c.editorLocked || (item?.disabled ?? true),
      index: index,
      count: c.items.length,
      press: () {
        if (_context.mounted &&
            !c.editorLocked &&
            item != null &&
            !item.disabled) {
          c.choose(value);
        }
      },
    );
  }
}

final triggerMenuPrimitive =
    PrimitiveDefinition<
      SdkTriggerMenuOptions,
      bool,
      TriggerMenuApi,
      TriggerMenuParts
    >(
      name: 'triggerMenu',
      schema: primitiveSchemas['triggerMenu']!,
      initial: (options) => options.controller?.open ?? options.open ?? false,
      api: TriggerMenuApi._,
      observedKey: 'open',
      agentItems: (_, api) => api.controller.agentChoices(),
      agentStepConfirms: (api, step) => api.controller.agentConfirms(step),
      agentActions: (_, api) => {
        'close': (args) =>
            args.isEmpty &&
            (!api.controller.open ||
                api.setOpen(false) && !api.controller.open),
        if (api.controller.open && !api.controller.editorLocked)
          'choose': api.controller.chooseFromAgent,
      },
      bindings: (api) => {
        'group-label': api._groupLabels.bind,
        'empty': (_) {
          final unbind = api.controller.bindEmptyPart();
          return (update: (_) {}, dispose: unbind);
        },
        'item': (_) {
          final unbind = api.controller.bindItemPart();
          return (update: (_) {}, dispose: unbind);
        },
      },
      parts: (_, api) => (
        input: PrimitiveSlot<void, TriggerMenuInputState>(
          (_) => (
            open: api.controller.open,
            listId: api.listId,
            activeId: switch (api.controller.active) {
              final active? when api.controller.open => api.optionId(active),
              _ => null,
            },
            key: api._key,
          ),
        ),
        content: PrimitiveSlot<void, TriggerMenuContentState>(
          (_) => (
            open: api.controller.open,
            query: api.controller.match?.query,
            trigger: api.controller.match?.rule.trigger,
          ),
        ),
        list:
            PrimitiveSlot<
              void,
              ({String id, String label, List<SelectOption> items})
            >(
              (_) => (
                id: api.listId,
                label: api.options.label,
                items: api.controller.items,
              ),
            ),
        item: PrimitiveSlot<String, TriggerMenuItemState>(api._item),
        itemIcon: PrimitiveSlot<ItemIconProps, ItemIconState>(
          (icon) => itemIconState(
            'trigger-menu-item-icon',
            icon,
            active: api.controller.active == icon.item,
          ),
        ),
        group: PrimitiveSlot<String, ({String id, String? labelledBy})>(
          (group) => (
            id: '${api.options.id}-group-$group',
            labelledBy: api._groupLabels.labelledBy(
              group,
              '${api.options.id}-group-$group-label',
            ),
          ),
        ),
        groupLabel: PrimitiveSlot<String, ({String id})>(
          (group) => (id: '${api.options.id}-group-$group-label'),
        ),
        separator: PrimitiveSlot<void, ({String role})>(
          (_) => (role: 'separator'),
        ),
        empty: PrimitiveSlot<void, ({bool empty})>(
          (_) => (
            empty:
                api.controller.open &&
                !api.controller.loading &&
                api.controller.error == null &&
                api.controller.items.isEmpty,
          ),
        ),
        status:
            PrimitiveSlot<void, ({bool loading, Object? error, bool pending})>(
              (_) => (
                loading: api.controller.loading,
                error: api.controller.error,
                pending: api.controller.announcePending,
              ),
            ),
        hint: PrimitiveSlot<void, ({String? hint})>(
          (_) => (hint: api.controller.hint),
        ),
      ),
    );
