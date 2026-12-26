import 'async_options.dart';
import 'command.dart';
import 'controller.dart';
import 'list_composition.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

class SdkCommandOptions {
  /// Renders [controller]'s results, pages and highlight.
  const SdkCommandOptions({
    required this.id,
    required CommandController this.controller,
    this.label = 'Commands',
  }) : items = const [],
       emptyItems = null,
       value = null,
       defaultValue = null,
       onValueChange = null,
       query = null,
       defaultQuery = '',
       onQueryChange = null,
       pages = null,
       defaultPages = const [],
       onPagesChange = null,
       onAction = null,
       filter = CommandFilter.fuzzy,
       autoHighlight = true,
       loop = true;

  /// Non-null [value], [query] or [pages] give ownership of that state to the
  /// caller.
  const SdkCommandOptions.declarative({
    required this.id,
    required this.items,
    this.label = 'Commands',
    this.emptyItems,
    this.value,
    this.defaultValue,
    this.onValueChange,
    this.query,
    this.defaultQuery = '',
    this.onQueryChange,
    this.pages,
    this.defaultPages = const [],
    this.onPagesChange,
    this.onAction,
    this.filter = CommandFilter.fuzzy,
    this.autoHighlight = true,
    this.loop = true,
  }) : controller = null;

  /// Prefixes the input, list and item ids.
  final String id;
  final CommandController? controller;
  final String label;
  final List<CommandItem> items;
  final List<CommandItem>? emptyItems;
  final String? value, defaultValue;
  final void Function(ValueChange<String?, CommandReason> change)?
  onValueChange;
  final String? query;
  final String defaultQuery;
  final void Function(QueryChange<CommandReason> change)? onQueryChange;
  final List<String>? pages;
  final List<String> defaultPages;
  final void Function(ValueChange<List<String>, CommandReason> change)?
  onPagesChange;
  final void Function(String value)? onAction;
  final CommandFilter filter;
  final bool autoHighlight, loop;
}

typedef CommandInputState = ({
  String id,
  String listId,
  String text,
  String? activeId,
  void Function(String text, {bool composing}) edit,
  bool Function(
    String key, {
    bool apple,
    bool control,
    bool meta,
    bool alt,
    bool shift,
  })
  key,
});
typedef CommandItemState = ({
  String id,
  String label,
  bool active,
  bool disabled,
  bool pending,
  Object? error,
  String? shortcut,
  bool hasPage,
  void Function() press,
  void Function() highlight,
});

typedef CommandParts = ({
  PrimitiveSlot<void, ({String id, String label, List<String> pages})> root,
  PrimitiveSlot<void, CommandInputState> input,
  PrimitiveSlot<void, ({String id, String label, int count})> list,
  PrimitiveSlot<String, CommandItemState> item,
  PrimitiveSlot<String, ({String id, String text})> itemText,
  PrimitiveSlot<ItemIconProps, ItemIconState> itemIcon,
  PrimitiveSlot<String, ({String id, String labelledBy})> group,
  PrimitiveSlot<String, ({String id})> groupLabel,
  PrimitiveSlot<void, ({String role})> separator,
  PrimitiveSlot<void, ({bool empty})> empty,
  PrimitiveSlot<void, ({AsyncOptionsStatus status, bool hasMore})> status,
  PrimitiveSlot<void, ({String? page, bool Function() back})> page,
  PrimitiveSlot<String, ({String? keys})> shortcut,
});

class CommandApi {
  CommandApi._(this._context) {
    SdkCommandOptions? previous;
    void bind(SdkCommandOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          (old.value == null) != (options.value == null) ||
          (old.query == null) != (options.query == null) ||
          (old.pages == null) != (options.pages == null) ||
          old.filter != options.filter ||
          old.autoHighlight != options.autoHighlight ||
          old.loop != options.loop ||
          !identical(old.emptyItems, options.emptyItems)) {
        _use(_build(keep: old != null), owned: true);
      } else {
        if (!identical(old.items, options.items)) {
          _controller.replaceItems(options.items);
        }
        if (options.pages case final pages?) _controller.syncPages(pages);
        if (options.query case final query?) _controller.syncQuery(query);
        if (options.value case final value?) _controller.syncValue(value);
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

  final PrimitiveContext<SdkCommandOptions, String?> _context;
  late CommandController _controller;
  void Function()? _detach;
  bool _owned = false;

  CommandController get controller => _controller;
  SdkCommandOptions get options => _context.options;
  String get id => options.id;
  String get listId => '$id-list';
  String itemId(String value) => '$id-command-${Uri.encodeComponent(value)}';

  bool setValue(String? value) =>
      _context.mounted &&
      (value == _controller.active || _controller.highlight(value));

  Future<bool> run([String? value]) async =>
      _context.mounted && await _controller.runAction(value);

  CommandController _build({required bool keep}) {
    final o = options;
    final old = keep ? _controller : null;
    return CommandController(
      o.items,
      emptyItems: o.emptyItems,
      filter: o.filter,
      autoHighlight: o.autoHighlight,
      loop: o.loop,
      controlledQuery: o.query != null,
      controlledPages: o.pages != null,
      controlledValue: o.value != null,
      initialQuery: o.query ?? old?.query ?? o.defaultQuery,
      initialPages: o.pages ?? old?.pages ?? o.defaultPages,
      initialValue: o.value ?? old?.active ?? o.defaultValue,
      onAction: (value) => _context.options.onAction?.call(value),
      onQueryChange: (change) => _context.options.onQueryChange?.call(change),
      onPagesChange: (change) => _context.options.onPagesChange?.call(change),
      onValueChange: (change) => _context.options.onValueChange?.call(change),
    );
  }

  void _use(CommandController next, {bool owned = false}) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    if (_owned) _controller.dispose();
    _owned = owned;
    _controller = next;
    _detach = _context.listenTo(next, () {
      if (!_context.setState(next.active)) _context.notifyListeners();
    });
    _context.setState(next.active);
  }

  CommandItem? _find(String value) =>
      _controller.results.where((i) => i.value == value).firstOrNull;

  CommandItemState _item(String value) {
    final c = _controller, item = _find(value);
    final disabled = item == null || item.disabled;
    return (
      id: itemId(value),
      label: item?.label ?? value,
      active: c.active == value,
      disabled: disabled,
      pending: c.pending(value),
      error: c.error(value),
      shortcut: item?.shortcut,
      hasPage: item?.children != null,
      press: () {
        if (_context.mounted && !disabled) c.run(value);
      },
      highlight: () {
        if (_context.mounted && !disabled) {
          c.highlight(value, reason: CommandReason.hover);
        }
      },
    );
  }

  Map<String, AgentMethod> _agentActions() {
    final c = _controller;
    return {
      'setValue': (args) =>
          args.length == 1 &&
          (args.single == null || args.single is String) &&
          setValue(args.single as String?),
      'search': (args) =>
          args.length == 1 &&
          args.single is String &&
          (c.query == args.single || c.search(args.single as String)) &&
          c.query == args.single,
      'back': (args) => args.isEmpty && c.back(),
    };
  }
}

final commandPrimitive =
    PrimitiveDefinition<SdkCommandOptions, String?, CommandApi, CommandParts>(
      name: 'command',
      schema: primitiveSchemas['command']!,
      initial: (options) =>
          options.controller?.active ?? options.value ?? options.defaultValue,
      api: CommandApi._,
      observedKey: 'value',
      restore: (api, value) => api.setValue(value),
      agentActions: (_, api) => api._agentActions(),
      parts: (_, api) => (
        root: PrimitiveSlot(
          (_) => (
            id: api.id,
            label: api.options.label,
            pages: api.controller.pages,
          ),
        ),
        input: PrimitiveSlot(
          (_) => (
            id: '${api.id}-search',
            listId: api.listId,
            text: api.controller.query,
            activeId: switch (api.controller.active) {
              final active? => api.itemId(active),
              null => null,
            },
            edit: (text, {composing = false}) {
              if (api._context.mounted) {
                api.controller.search(text, composing: composing);
              }
            },
            key:
                (
                  key, {
                  apple = false,
                  control = false,
                  meta = false,
                  alt = false,
                  shift = false,
                }) =>
                    api._context.mounted &&
                    api.controller.key(
                      key,
                      apple: apple,
                      control: control,
                      meta: meta,
                      alt: alt,
                      shift: shift,
                    ),
          ),
        ),
        list: PrimitiveSlot(
          (_) => (
            id: api.listId,
            label: api.options.label,
            count: api.controller.results.length,
          ),
        ),
        item: PrimitiveSlot(api._item),
        itemText: PrimitiveSlot(
          (value) =>
              (id: '${api.itemId(value)}-text', text: api._item(value).label),
        ),
        itemIcon: PrimitiveSlot(
          (icon) => itemIconState(
            'command-item-icon',
            icon,
            active: api.controller.active == icon.item,
          ),
        ),
        group: PrimitiveSlot(
          (group) => (
            id: '${api.id}-group-$group',
            labelledBy: '${api.id}-group-$group-label',
          ),
        ),
        groupLabel: PrimitiveSlot(
          (group) => (id: '${api.id}-group-$group-label'),
        ),
        separator: PrimitiveSlot((_) => (role: 'separator')),
        empty: PrimitiveSlot(
          (_) => (
            empty:
                api.controller.status == AsyncOptionsStatus.idle &&
                api.controller.results.isEmpty,
          ),
        ),
        status: PrimitiveSlot(
          (_) =>
              (status: api.controller.status, hasMore: api.controller.hasMore),
        ),
        page: PrimitiveSlot(
          (_) => (
            page: api.controller.pages.lastOrNull,
            back: () => api._context.mounted && api.controller.back(),
          ),
        ),
        shortcut: PrimitiveSlot((value) => (keys: api._find(value)?.shortcut)),
      ),
    );
