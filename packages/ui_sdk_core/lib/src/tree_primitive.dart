import 'dart:async';

import 'controller.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'toggle.dart';
import 'tree.dart';

class SdkTreeOptions {
  /// Renders [controller]'s items.
  const SdkTreeOptions({
    required this.id,
    required TreeController this.controller,
    this.label = '',
  }) : items = const [],
       mode = TreeMode.single,
       value = null,
       defaultValue = const [],
       onValueChange = null,
       automatic = false,
       expanded = null,
       defaultExpanded = const [],
       onExpandedChange = null,
       expandOnPress = true,
       checkable = false,
       checked = null,
       defaultChecked = const [],
       onCheckedChange = null,
       checkStrategy = TreeCheckStrategy.leaf,
       onAction = null,
       pendingAnnouncement = 'Loading',
       loadChildren = null,
       current = null,
       onHighlight = null,
       disabled = false,
       focusableWhenDisabled = true;

  /// Non-null [value], [expanded] or [checked] give ownership of that state
  /// to the caller. [treeFromPaths] builds [items] from paths.
  const SdkTreeOptions.declarative({
    required this.id,
    required this.items,
    this.label = '',
    this.mode = TreeMode.single,
    this.value,
    this.defaultValue = const [],
    this.onValueChange,
    this.automatic = false,
    this.expanded,
    this.defaultExpanded = const [],
    this.onExpandedChange,
    this.expandOnPress = true,
    this.checkable = false,
    this.checked,
    this.defaultChecked = const [],
    this.onCheckedChange,
    this.checkStrategy = TreeCheckStrategy.leaf,
    this.onAction,
    this.pendingAnnouncement = 'Loading',
    this.loadChildren,
    this.current,
    this.onHighlight,
    this.disabled = false,
    this.focusableWhenDisabled = true,
  }) : controller = null;

  /// Prefixes the item, label and group ids.
  final String id;
  final TreeController? controller;
  final String label;
  final List<TreeItem> items;
  final TreeMode mode;
  final List<String>? value, expanded, checked;
  final List<String> defaultValue, defaultExpanded, defaultChecked;
  final TreeChange? onValueChange, onExpandedChange, onCheckedChange;

  /// Whether moving focus selects in single mode.
  final bool automatic, expandOnPress, checkable, disabled;
  final bool focusableWhenDisabled;
  final TreeCheckStrategy checkStrategy;
  final FutureOr<void> Function(String value)? onAction;
  final String pendingAnnouncement;
  final FutureOr<Iterable<TreeItem>> Function(
    String value,
    TreeLoadRequest request,
  )?
  loadChildren;
  final String? current;
  final void Function(String value, int visibleIndex)? onHighlight;
}

/// The tree. Report keys from a focused item with [key].
typedef TreeRootState = ({
  String label,
  bool multiple,
  bool disabled,
  String announcement,
  List<TreeItem> items,
  bool Function(
    String key, {
    bool shift,
    bool modifier,
    bool alt,
    bool rtl,
    ActionInput input,
    Object? event,
  })
  key,
});
typedef TreeItemState = ({
  String id,
  String labelId,
  String groupId,
  String label,
  int level,
  int position,
  int siblings,
  bool branch,
  bool? expanded,
  bool? selected,
  CheckState? checked,
  bool current,
  bool disabled,
  bool busy,
  bool tabbable,
  void Function({bool shift, bool modifier, ActionInput input}) press,
  void Function() focused,
});
typedef TreeGroupState = ({String id, String labelledBy, bool open});
typedef TreeParts = ({
  PrimitiveSlot<void, TreeRootState> root,
  PrimitiveSlot<String, TreeItemState> item,
  PrimitiveSlot<String, ({String id})> label,
  PrimitiveSlot<
    String,
    ({bool? expanded, void Function({bool recursive}) press})
  >
  indicator,
  PrimitiveSlot<
    String,
    ({CheckState state, bool disabled, void Function() press})
  >
  checkbox,
  PrimitiveSlot<String, TreeGroupState> group,
});

typedef _Place = ({int level, int position, int siblings});

class TreeApi {
  TreeApi._(this._context) {
    SdkTreeOptions? previous;
    void bind(SdkTreeOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          old.mode != options.mode ||
          (old.value == null) != (options.value == null) ||
          (old.expanded == null) != (options.expanded == null) ||
          (old.checked == null) != (options.checked == null) ||
          old.automatic != options.automatic ||
          old.expandOnPress != options.expandOnPress ||
          old.checkable != options.checkable ||
          old.checkStrategy != options.checkStrategy ||
          old.disabled != options.disabled ||
          old.focusableWhenDisabled != options.focusableWhenDisabled ||
          old.pendingAnnouncement != options.pendingAnnouncement ||
          (old.loadChildren == null) != (options.loadChildren == null)) {
        _create(keep: old != null);
      } else {
        if (!identical(old.items, options.items)) {
          _controller.replaceItems(options.items);
        }
        if (options.value case final value?) _controller.syncSelected(value);
        if (options.expanded case final value?) {
          _controller.syncExpanded(value);
        }
        if (options.checked case final value?) _controller.syncChecked(value);
        if (options.current != old.current) {
          _controller.setCurrent(options.current);
        }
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

  final PrimitiveContext<SdkTreeOptions, List<String>> _context;
  late TreeController _controller;
  void Function()? _detach;
  void Function(String value)? _focus;
  bool _owned = false;
  int _request = 0;
  List<TreeItem>? _placedRoots;
  Map<String, _Place> _places = const {};

  TreeController get controller => _controller;
  SdkTreeOptions get options => _context.options;

  String itemId(String value) => '${options.id}-${Uri.encodeComponent(value)}';

  /// Moves focus to a rendered item after keyboard moves and reveals.
  void bindFocusHandler(void Function(String value) focus) => _focus = focus;

  bool setValue(List<String> value) =>
      _context.mounted && _controller.setSelected(value);

  void _use(TreeController next, {bool owned = false}) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    if (_owned) _controller.dispose();
    _owned = owned;
    _controller = next;
    _request = next.focusRequest;
    _detach = _context.listenTo(next, () {
      if (next.focusRequest != _request) {
        _request = next.focusRequest;
        if (next.active case final active?) _focus?.call(active);
      }
      if (!_context.setState(next.selected)) _context.notifyListeners();
    });
    _context.setState(next.selected);
  }

  void _create({required bool keep}) {
    final o = options;
    final before = keep ? _controller : null;
    _use(
      TreeController(
        o.items,
        mode: o.mode,
        selected: o.value ?? before?.selected ?? o.defaultValue,
        expanded: o.expanded ?? before?.expanded ?? o.defaultExpanded,
        checked: o.checked ?? before?.checked ?? o.defaultChecked,
        current: o.current,
        checkable: o.checkable,
        strategy: o.checkStrategy,
        automatic: o.automatic,
        controlledSelection: o.value != null,
        controlledExpansion: o.expanded != null,
        controlledChecks: o.checked != null,
        expandOnPress: o.expandOnPress,
        disabled: o.disabled,
        focusableWhenDisabled: o.focusableWhenDisabled,
        pendingAnnouncement: o.pendingAnnouncement,
        onSelect: (change) => _context.options.onValueChange?.call(change),
        onExpand: (change) => _context.options.onExpandedChange?.call(change),
        onCheck: (change) => _context.options.onCheckedChange?.call(change),
        onAction: o.onAction == null
            ? null
            : (value) => _context.options.onAction?.call(value),
        onHighlight: (value, index) =>
            _context.options.onHighlight?.call(value, index),
        loadChildren: o.loadChildren == null
            ? null
            : (value, request) =>
                  _context.options.loadChildren!(value, request),
      ),
      owned: true,
    );
  }

  _Place _place(String value) {
    if (!identical(_placedRoots, _controller.roots)) {
      final places = <String, _Place>{};
      void visit(List<TreeItem> items, int level) {
        for (final (i, item) in items.indexed) {
          places[item.value] = (
            level: level,
            position: i + 1,
            siblings: items.length,
          );
          if (item.children case final children?) visit(children, level + 1);
        }
      }

      visit(_controller.roots, 1);
      _placedRoots = _controller.roots;
      _places = places;
    }
    return _places[value] ?? (level: 1, position: 1, siblings: 1);
  }

  void _focusActive() {
    if (_controller.active case final active?) _focus?.call(active);
  }

  bool _isDisabled(String value) =>
      _context.formDisabled || _controller.isDisabled(value);

  TreeItemState _item(String value) {
    final c = _controller;
    final node = c.item(value);
    final place = _place(value);
    final disabled = _isDisabled(value);
    final id = itemId(value);
    return (
      id: id,
      labelId: '$id-label',
      groupId: '$id-group',
      label: node.label,
      level: place.level,
      position: place.position,
      siblings: place.siblings,
      branch: node.branch,
      expanded: node.branch ? c.isExpanded(value) : null,
      selected: c.mode == TreeMode.none ? null : c.isSelected(value),
      checked: c.checkable ? c.checkState(value) : null,
      current: c.current == value,
      disabled: disabled,
      busy: c.loading(value) || c.pending(value),
      tabbable: c.active == value && (!disabled || c.focusableWhenDisabled),
      press: ({shift = false, modifier = false, input = const ActionInput()}) {
        if (!_context.mounted || _context.formDisabled) return;
        c.press(
          value,
          shift: shift,
          modifier: modifier,
          input: input,
          requestFocus: () => _focus?.call(value),
        );
      },
      focused: () {
        if (_context.mounted && (!disabled || c.focusableWhenDisabled)) {
          c.focus(value);
        }
      },
    );
  }

  TreeRootState _root() => (
    label: options.label,
    multiple: _controller.mode == TreeMode.multiple,
    disabled: _controller.disabled || _context.formDisabled,
    announcement: _controller.announcement,
    items: _controller.roots,
    key:
        (
          key, {
          shift = false,
          modifier = false,
          alt = false,
          rtl = false,
          input = const ActionInput(),
          event,
        }) {
          if (!_context.mounted) return false;
          final handled = _controller.key(
            key,
            input: input,
            rtl: rtl,
            alt: alt,
            fieldsetDisabled: _context.formDisabled,
            shift: shift,
            modifier: modifier,
            event: event,
          );
          if (handled) _focusActive();
          return handled;
        },
  );

  Map<String, AgentMethod> _agentActions() => {
    ..._controller.observationActions(),
    ..._controller.expansionActions(),
  };
}

final treePrimitive =
    PrimitiveDefinition<SdkTreeOptions, List<String>, TreeApi, TreeParts>(
      name: 'tree',
      schema: primitiveSchemas['tree']!,
      initial: (options) =>
          options.controller?.selected ?? options.value ?? options.defaultValue,
      api: TreeApi._,
      observedKey: 'value',
      // A disabled item keeps its selection for an agent.
      restore: (api, value) => currentChangeSource == ChangeSource.agent
          ? api._agentActions()['setValue']?.call([value]) == true
          : api.setValue(value),
      agentActions: (_, api) => api._agentActions(),
      agentItems: (_, api) => api.controller.observationItems(),
      agentStepItems: (api, step) => api.controller.observationChanges(step),
      agentReads: (api) => {
        if (api.controller.checkable)
          'checked': () => [
            for (final row in api.controller.observationItems())
              if (api.controller.checkState(row.value) == CheckState.checked)
                row.value,
          ],
      },
      parts: (_, api) => (
        root: PrimitiveSlot<void, TreeRootState>((_) => api._root()),
        item: PrimitiveSlot<String, TreeItemState>(api._item),
        label: PrimitiveSlot<String, ({String id})>(
          (value) => (id: '${api.itemId(value)}-label'),
        ),
        indicator:
            PrimitiveSlot<
              String,
              ({bool? expanded, void Function({bool recursive}) press})
            >(
              (value) => (
                expanded: api.controller.item(value).branch
                    ? api.controller.isExpanded(value)
                    : null,
                press: ({recursive = false}) {
                  if (!api._context.mounted || api._isDisabled(value)) return;
                  api.controller.focus(value);
                  api.controller.toggleBranch(value, recursive: recursive);
                  api._focus?.call(value);
                },
              ),
            ),
        checkbox:
            PrimitiveSlot<
              String,
              ({CheckState state, bool disabled, void Function() press})
            >(
              (value) => (
                state: api.controller.checkState(value),
                disabled: api._isDisabled(value),
                press: () {
                  if (!api._context.mounted || api._isDisabled(value)) return;
                  api.controller.focus(value);
                  api.controller.toggleCheck(value);
                  api._focus?.call(value);
                },
              ),
            ),
        group: PrimitiveSlot<String, TreeGroupState>(
          (value) => (
            id: '${api.itemId(value)}-group',
            labelledBy: '${api.itemId(value)}-label',
            open: api.controller.isExpanded(value),
          ),
        ),
      ),
    );
