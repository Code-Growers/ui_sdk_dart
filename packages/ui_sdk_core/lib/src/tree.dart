import 'agent_string_list.dart';
import 'typeahead.dart';
import 'virtualizer.dart';
import 'dart:async';
import 'dart:convert';
import 'change_request.dart';
import 'controller.dart';
import 'observation.dart';
import 'action.dart';
import 'toggle.dart';

class TreeItem {
  TreeItem(
    this.value,
    this.label, {
    Iterable<TreeItem>? children,
    this.disabled = false,
    this.confirm,
  }) : children = children == null ? null : List.unmodifiable(children);
  final String value, label;
  final List<TreeItem>? children;
  final bool disabled;

  /// What a person must approve before an agent selects, checks, expands or drops this item, like "Grants delete".
  final String? confirm;
  bool get branch => children != null;
}

const _maxPathDepth = 256;

/// Slash-separated paths preserve input order within folders and files. A path
/// deeper than 256 levels keeps the rest of its segments together in
/// the last level's label.
List<TreeItem> treeFromPaths(Iterable<String> paths) {
  final children = <String, Set<String>>{'': {}};
  final labels = <String, String>{};
  for (final path in paths) {
    final parts = path.split('/').where((part) => part.isNotEmpty).toList();
    if (parts.length > _maxPathDepth) {
      final rest = parts.sublist(_maxPathDepth - 1).join('/');
      parts
        ..length = _maxPathDepth - 1
        ..add(rest);
    }
    var parent = '';
    for (final (i, part) in parts.indexed) {
      final key = parent.isEmpty ? part : '$parent/$part';
      children.putIfAbsent(parent, () => {}).add(key);
      labels[key] = part;
      if (i < parts.length - 1 || path.endsWith('/')) {
        children.putIfAbsent(key, () => {});
      }
      parent = key;
    }
  }
  List<TreeItem> build(String parent) {
    final keys = children[parent]!;
    return [
      for (final key in [
        ...keys.where(children.containsKey),
        ...keys.where((v) => !children.containsKey(v)),
      ])
        TreeItem(
          key,
          labels[key]!,
          children: children.containsKey(key) ? build(key) : null,
        ),
    ];
  }

  return build('');
}

class TreeLoadRequest {
  final _cancel = Completer<void>();
  final _finished = Completer<void>();
  bool get cancelled => _cancel.isCompleted;
  Future<void> get whenCancelled => _cancel.future;
}

enum TreeMode { none, single, multiple }

enum TreeReason {
  itemPress,
  indicatorPress,
  navigation,
  findInPage,
  imperative,
}

enum TreeCheckStrategy { leaf, trunk, branch, independent }

enum TreeAnnouncementType { expanded, collapsed, loading, loadFailed }

class TreeAnnouncement {
  const TreeAnnouncement(this.type, this.value, this.label);
  final TreeAnnouncementType type;
  final String value, label;

  bool get focusOnly =>
      type == TreeAnnouncementType.expanded ||
      type == TreeAnnouncementType.collapsed;

  String get defaultText => switch (type) {
    TreeAnnouncementType.expanded => 'Expanded',
    TreeAnnouncementType.collapsed => 'Collapsed',
    TreeAnnouncementType.loading => 'Loading',
    TreeAnnouncementType.loadFailed => "Couldn't load $label.",
  };
}

typedef TreeChange = void Function(ValueChange<List<String>, TreeReason>);

class TreeController with ControllerNotifications {
  TreeController(
    Iterable<TreeItem> items, {
    this.mode = TreeMode.single,
    Iterable<String> selected = const [],
    Iterable<String> expanded = const [],
    Iterable<String> checked = const [],
    String? current,
    this.checkable = false,
    this.strategy = TreeCheckStrategy.leaf,
    this.automatic = false,
    this.controlledSelection = false,
    this.controlledExpansion = false,
    this.controlledChecks = false,
    this.expandOnPress = true,
    this.disabled = false,
    this.focusableWhenDisabled = true,
    this.onSelect,
    this.onExpand,
    this.onCheck,
    this.onAction,
    this.onActionWithDetails,
    this.pendingAnnouncement = 'Loading',
    this.onHighlight,
    this.loadChildren,
  }) : _roots = List.unmodifiable(items) {
    final indexed = _index(roots);
    _items = indexed.items;
    _parents = indexed.parents;
    _selected = _ordered(selected);
    if (mode == TreeMode.none && _selected.isNotEmpty ||
        mode == TreeMode.single && _selected.length > 1) {
      throw ArgumentError('Selection does not fit tree mode.');
    }
    _expanded = _ordered(expanded).where((v) => _items[v]!.branch).toSet();
    _checks = _expandChecks(_ordered(checked));
    _refreshChecks();
    assert(() {
      if (checkable && mode != TreeMode.none) {
        // ignore: avoid_print
        print(
          'tree: has checkboxes and a selection, so items are both checked '
          'and selected. Pass `mode: TreeMode.none` unless both mean '
          'something.',
        );
      }
      return true;
    }());
    if (current == '') throw ArgumentError.value(current, 'current');
    if (!controlledExpansion &&
        current != null &&
        _items.containsKey(current)) {
      _expanded = _ordered({..._expanded, ..._ancestors(current)});
    }
    _current = current;
    _active = _items.containsKey(current)
        ? current
        : _selected.where((v) => visible.contains(v)).firstOrNull;
    _repairFocus();
  }
  List<TreeItem> _roots;
  List<TreeItem> get roots => _roots;
  final bool controlledSelection, controlledExpansion, controlledChecks;

  static ({Map<String, TreeItem> items, Map<String, String?> parents}) _index(
    List<TreeItem> roots,
  ) {
    final items = <String, TreeItem>{}, parents = <String, String?>{};
    // A loop rather than recursion, since items can nest without a limit.
    final waiting = [
      for (final item in roots.reversed) (item, null as String?),
    ];
    while (waiting.isNotEmpty) {
      final (item, parent) = waiting.removeLast();
      if (item.value.isEmpty || items.containsKey(item.value)) {
        throw ArgumentError('Tree values must be unique and nonempty.');
      }
      items[item.value] = item;
      parents[item.value] = parent;
      for (final child in (item.children ?? const <TreeItem>[]).reversed) {
        waiting.add((child, item.value));
      }
    }
    return (items: items, parents: parents);
  }

  void replaceItems(Iterable<TreeItem> items) => _replaceItems(items);

  void _replaceItems(
    Iterable<TreeItem> items, {
    String? loaded,
    TreeReason? loadReason,
  }) {
    final previousDeep = _knownDeepBranches();
    final next = List<TreeItem>.unmodifiable(items);
    final index = _index(next);
    final current = _current;
    final currentArrived =
        current != null &&
        !_items.containsKey(current) &&
        index.items.containsKey(current);
    final ancestors = _active == null
        ? const <String>[]
        : _ancestors(_active!).toList();
    for (final key in _loading.keys.toList()) {
      if (!identical(index.items[key], _items[key])) {
        if (_stepInto?.parent == key) cancelPendingNavigation();
        _loading.remove(key)!._cancel.complete();
      }
    }
    _loaded.removeWhere((key) => !identical(index.items[key], _items[key]));
    _failures.removeWhere(
      (key, _) => !identical(index.items[key], _items[key]),
    );
    for (final key in _actions.keys.toList()) {
      if (!identical(index.items[key], _items[key])) {
        _actions.remove(key);
        _timers.remove(key)?.cancel();
        _announced.remove(key);
      }
    }
    _roots = next;
    _items = index.items;
    _parents = index.parents;
    if (!_items.containsKey(_pendingReveal)) _pendingReveal = null;
    if (loaded != null) _loaded.add(loaded);
    _deepRoots.removeWhere((value) => _items[value]?.branch != true);
    _selected = _ordered(_selected.where(_items.containsKey));
    _expanded = _ordered(_expanded.where((key) => _items[key]?.branch == true));
    _checks = _expandChecks(_ordered(_checks.where(_items.containsKey)));
    _refreshChecks();
    if (!_items.containsKey(_active)) {
      _active = ancestors.where(_items.containsKey).firstOrNull;
    }
    if (!_items.containsKey(_anchor)) _anchor = null;
    _rangeBase = null;
    _repairFocus();
    if (_stepInto != null && _stepInto?.parent != active) {
      cancelPendingNavigation();
    }
    final added = _knownDeepBranches().difference(previousDeep);
    if (loaded != null || currentArrived || added.isNotEmpty) {
      final accepted = setExpanded(
        {
          ..._expandedNow,
          if (loaded != null) loaded,
          if (currentArrived) ..._ancestors(current),
          ...added,
        },
        reason:
            loadReason ?? (added.isEmpty ? TreeReason.imperative : _deepReason),
      );
      if (!accepted && loaded != null && !isExpanded(loaded)) {
        _deepRoots.remove(loaded);
        if (_stepInto?.parent == loaded) cancelPendingNavigation();
      }
    }
    _enterLoadedChild();
    if (_pendingReveal != null && visible.contains(_pendingReveal)) {
      _finishReveal();
    }
    notifyListeners();
  }

  final _selectionRequest = ChangeRequest();
  final _expansionRequest = ChangeRequest();
  final _checkRequest = ChangeRequest();
  late final _latestSelected = LatestValue<Set<String>>(() => _selected);
  late final _latestExpanded = LatestValue<Set<String>>(() => _expanded);
  late final _latestChecks = LatestValue<Set<String>>(() => _checks);

  // What the next command builds on. Items can go while a controlled change
  // waits for its owner.
  Set<String> get _selectedNow =>
      _latestSelected.value.where(_items.containsKey).toSet();
  Set<String> get _expandedNow =>
      _latestExpanded.value.where((key) => _items[key]?.branch == true).toSet();
  Set<String> get _checksNow =>
      _latestChecks.value.where(_items.containsKey).toSet();

  /// The expanded branches the last controlled change in this tick asked for,
  /// and [expanded] otherwise. A command that builds on them reads it.
  List<String> get latestExpanded => List.unmodifiable(_expandedNow);

  void syncSelected(Iterable<String> values) {
    final next = _ordered(values);
    if (mode == TreeMode.none && next.isNotEmpty ||
        mode == TreeMode.single && next.length > 1) {
      throw ArgumentError('Selection does not fit tree mode.');
    }
    _selectionRequest.sync(() {
      _latestSelected.clear();
      _selected = next;
      notifyListeners();
    });
  }

  void syncExpanded(Iterable<String> values) {
    final next = _ordered(values).where((v) => item(v).branch).toSet();
    _expansionRequest.sync(() {
      _latestExpanded.clear();
      final closed = _expanded.difference(next);
      final changed = closed.isNotEmpty || next.length != _expanded.length;
      _deepRoots.removeAll(closed);
      if (closed.contains(_stepInto?.parent)) cancelPendingNavigation();
      _expanded = next;
      _repairFocus();
      _enterLoadedChild();
      if (changed) _finishReveal();
      notifyListeners();
    });
  }

  void syncChecked(Iterable<String> values) {
    final next = _ordered(values);
    _checkRequest.sync(() {
      _latestChecks.clear();
      _checks = _expandChecks(next);
      _refreshChecks();
      notifyListeners();
    });
  }

  final TreeMode mode;
  final TreeCheckStrategy strategy;
  final bool automatic,
      expandOnPress,
      disabled,
      focusableWhenDisabled,
      checkable;
  final TreeChange? onSelect, onExpand, onCheck;
  final FutureOr<void> Function(String value)? onAction;
  final FutureOr<void> Function(String value, ActionDetails details)?
  onActionWithDetails;
  final String pendingAnnouncement;
  final _announcementListeners = <void Function(TreeAnnouncement)>{};

  void addAnnouncementListener(void Function(TreeAnnouncement) listener) =>
      _announcementListeners.add(listener);
  void removeAnnouncementListener(void Function(TreeAnnouncement) listener) =>
      _announcementListeners.remove(listener);

  void _announce(TreeAnnouncementType type, String value) {
    final node = _items[value];
    if (node == null || _announcementListeners.isEmpty) return;
    final change = TreeAnnouncement(type, value, node.label);
    for (final listener in _announcementListeners.toList()) {
      if (_announcementListeners.contains(listener)) listener(change);
    }
  }

  final _actions = <String, ButtonAction>{};
  final _timers = <String, Timer>{};
  final _announced = <String>{};
  bool pending(String value) => _actions[value]?.pending ?? false;
  Object? actionError(String value) => _actions[value]?.error;
  String get announcement => _announced.isEmpty ? '' : pendingAnnouncement;

  void _act(String value, ActionInput input) {
    if (onAction == null && onActionWithDetails == null) return;
    final details = ActionDetails(input);
    final action = _actions.putIfAbsent(value, ButtonAction.new);
    unawaited(
      action.pressAll(
        (track) {
          track(onAction?.call(value));
          track(onActionWithDetails?.call(value, details));
        },
        changed: () {
          if (_actions[value] != action) return;
          _timers.remove(value)?.cancel();
          if (action.pending && pendingAnnouncement.isNotEmpty) {
            _timers[value] = Timer(const Duration(seconds: 1), () {
              if (_actions[value] == action && action.pending) {
                _announced.add(value);
                notifyListeners();
              }
            });
          } else {
            _announced.remove(value);
          }
          notifyListeners();
        },
      ),
    );
  }

  final void Function(String value, int visibleIndex)? onHighlight;
  final FutureOr<Iterable<TreeItem>> Function(
    String value,
    TreeLoadRequest request,
  )?
  loadChildren;
  final _loading = <String, TreeLoadRequest>{};
  final _failures = <String, Object>{};
  final _loaded = <String>{};
  bool loading(String value) => _loading.containsKey(value);
  Object? loadError(String value) => _failures[value];

  void dispose() {
    _pendingReveal = null;
    cancelPendingNavigation();
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _announced.clear();
    _announcementListeners.clear();
    _actions.clear();
    for (final request in _loading.values) {
      request._cancel.complete();
    }
    _loading.clear();
  }

  Future<void> _load(
    String value,
    TreeLoadRequest request,
    TreeReason reason,
  ) async {
    try {
      final result = loadChildren!(value, request);
      if (result is Future<Iterable<TreeItem>> && !request.cancelled) {
        _announce(TreeAnnouncementType.loading, value);
      }
      final children = await result;
      if (request.cancelled) return;
      final affected = {value, ..._ancestors(value)};
      TreeItem replace(TreeItem node) => !affected.contains(node.value)
          ? node
          : TreeItem(
              node.value,
              node.label,
              disabled: node.disabled,
              confirm: node.confirm,
              children: node.value == value
                  ? children
                  : node.children!.map(replace),
            );
      final next = roots.map(replace).toList();
      _loading.remove(value);
      _replaceItems(next, loaded: value, loadReason: reason);
    } catch (error) {
      if (request.cancelled) return;
      _loading.remove(value);
      _failures[value] = error;
      if (_stepInto?.parent == value) cancelPendingNavigation();
      _announce(TreeAnnouncementType.loadFailed, value);
      notifyListeners();
    } finally {
      request._finished.complete();
    }
  }

  late Map<String, TreeItem> _items;
  late Map<String, String?> _parents;
  late Set<String> _selected, _expanded, _checks;
  Map<String, CheckState> _states = {};
  String? _active, _current, _anchor;
  Set<String>? _rangeBase;
  final _typeahead = Typeahead();
  String? get active => _active;
  String? get current => _current;
  List<String> get selected => List.unmodifiable(_selected);
  List<String> get expanded => List.unmodifiable(_expanded);
  bool containsItem(String key) => _items.containsKey(key);
  TreeItem item(String key) => _items[key]!;
  bool isDisabled(String v) => disabled || item(v).disabled;
  bool isExpanded(String v) => _expanded.contains(v);
  bool isSelected(String v) => _selected.contains(v);
  CheckState checkState(String v) => _states[v] ?? CheckState.unchecked;

  /// The branches the item [value] is in, the nearest first.
  Iterable<String> ancestorsOf(String value) => _ancestors(value);

  Iterable<String> _ancestors(String v) sync* {
    for (var parent = _parents[v]; parent != null; parent = _parents[parent]) {
      yield parent;
    }
  }

  Set<String> _ordered(Iterable<String> values) {
    final keys = values.toSet();
    if (!keys.every(_items.containsKey)) {
      throw ArgumentError('Unknown tree value.');
    }
    return _items.keys.where(keys.contains).toSet();
  }

  List<String> get visible {
    final result = <String>[];
    final waiting = roots.reversed.toList();
    while (waiting.isNotEmpty) {
      final item = waiting.removeLast();
      result.add(item.value);
      if (isExpanded(item.value)) {
        waiting.addAll((item.children ?? const <TreeItem>[]).reversed);
      }
    }
    return result;
  }

  List<String> get _stops =>
      visible.where((v) => focusableWhenDisabled || !isDisabled(v)).toList();
  void _repairFocus() {
    final stops = _stops;
    if (stops.contains(_active)) return;
    _active = _active == null
        ? stops.firstOrNull
        : _ancestors(_active!).where(stops.contains).firstOrNull ??
              stops.firstOrNull;
  }

  bool _accept(
    Set<String> old,
    Set<String> next,
    TreeReason reason,
    TreeChange? handler,
  ) {
    if (old.length == next.length && old.containsAll(next)) return false;
    final change = ValueChange(List<String>.unmodifiable(next), reason);
    handler?.call(change);
    return !change.cancelled;
  }

  bool setExpanded(
    Iterable<String> values, {
    TreeReason reason = TreeReason.imperative,
  }) {
    final next = _ordered(values).where((v) => item(v).branch).toSet();
    return _expansionRequest.run(
      () => _accept(_expandedNow, next, reason, onExpand),
      () {
        if (controlledExpansion) {
          _latestExpanded.ask(next);
        } else {
          syncExpanded(next);
        }
      },
    );
  }

  /// Lists known rows in tree order, including descendants of collapsed branches.
  Iterable<AgentItem> observationItems({
    Iterable<String>? values,
    bool disabledByAncestor = false,
  }) sync* {
    for (final value in values ?? _items.keys) {
      final node = item(value);
      yield AgentItem(
        value,
        node.label,
        disabled: disabledByAncestor || isDisabled(value),
        confirm: node.confirm,
      );
    }
  }

  String? _agentItemKey(String input) => containsItem(input)
      ? input
      : AgentItem.resolve(observationItems(), input)?.value;

  List<String>? _agentItemKeys(Object? input) {
    final values = agentStringList(input);
    if (values == null) return null;
    final matches = AgentItem.resolveAll(observationItems(), values);
    return matches?.map((row) => row.value).toList();
  }

  FutureOr<bool> _observeBranchChange(String value, bool open) {
    if (open) {
      if (isExpanded(value)) return true;
      expand(value);
      final request = _loading[value];
      if (request != null) {
        return Future.any([request._finished.future, request.whenCancelled])
            .timeout(const Duration(seconds: 1), onTimeout: () {})
            .then((_) => !request.cancelled && isExpanded(value));
      }
    } else {
      collapse(value);
    }
    return isExpanded(value) == open;
  }

  Map<String, AgentMethod> expansionActions({
    bool Function(Iterable<String>)? write,
  }) {
    final change = write ?? setExpanded;
    bool apply(Iterable<String> raw) {
      final ids = raw.toSet();
      if (disabled || !ids.every((id) => containsItem(id) && item(id).branch)) {
        return false;
      }
      if ({
        ...ids,
        ...expanded,
      }.any((v) => isDisabled(v) && ids.contains(v) != isExpanded(v))) {
        return false;
      }
      bool applied() => ids.length == expanded.length && ids.every(isExpanded);
      return applied() || change(ids) && applied();
    }

    return {
      'setExpanded': (args) {
        final keys = args.length == 1 ? _agentItemKeys(args.single) : null;
        return keys != null && apply(keys);
      },
      for (final open in [true, false])
        (open ? 'expand' : 'collapse'): (args) {
          if (args.length != 1 || args.single is! String) return false;
          final v = _agentItemKey(args.single as String);
          if (v == null || isDisabled(v)) return false;
          if (write == null) return _observeBranchChange(v, open);
          return apply(
            open ? {...expanded, v} : expanded.where((id) => id != v),
          );
        },
      for (final open in [true, false])
        (open ? 'expandAll' : 'collapseAll'): (args) {
          if (args.isNotEmpty) return false;
          final next = open
              ? {...expanded, ..._bulkBranches(enabledOnly: true)}
              : expanded.where(isDisabled);
          if (!apply(next)) return false;
          if (write == null) {
            _rememberBulk(open, TreeReason.imperative, enabledOnly: true);
          }
          return true;
        },
    };
  }

  /// Why an agent's step didn't take, when it says so better than the
  /// registry can: a setExpanded that names an item with no children.
  String? agentRefusal(AgentStep step, String name, bool secret) {
    if (secret || step.action != 'setExpanded' || step.arguments.length != 1) {
      return null;
    }
    final asked = step.arguments.single;
    for (final value in asked is List ? asked : [asked]) {
      if (value is! String) continue;
      final key = _agentItemKey(value);
      if (key != null && !item(key).branch) {
        return 'setExpanded on $name takes items with children, and '
            '${jsonEncode(value)} has none.';
      }
    }
    return null;
  }

  /// The items an agent's [step] changes beside those it names: the ones a
  /// set takes out, and the ones that check with their parent or children.
  Iterable<String> observationChanges(AgentStep step) {
    if (step.arguments.length != 1) return const [];
    final asked = step.arguments.single;
    final keys = asked == null ? const <String>[] : _agentItemKeys(asked);
    if (keys == null) return const [];
    final (next, held) = switch (step.action) {
      'setValue' => (keys.toSet(), selected.toSet()),
      'setChecked' when checkable => (
        _allChecked(_compute(_expandChecks(_ordered(keys)))),
        _allChecked(_states),
      ),
      'setExpanded' => (keys.toSet(), _expanded),
      _ => (const <String>{}, const <String>{}),
    };
    return {
      ...next,
      ...held,
    }.where((value) => next.contains(value) != held.contains(value));
  }

  Map<String, AgentMethod> observationActions() => {
    ...expansionActions(),
    if (mode != TreeMode.none)
      'setValue': (args) {
        if (args.length != 1) return false;
        final raw = args.single;
        final ids = raw == null ? <String>[] : _agentItemKeys(raw);
        if (ids == null ||
            ids.toSet().length != ids.length ||
            {...ids, ...selected}.any(
              (v) => isDisabled(v) && ids.contains(v) != selected.contains(v),
            )) {
          return false;
        }
        bool applied() =>
            ids.length == selected.length && ids.every(selected.contains);
        return applied() || setSelected(ids) && applied();
      },
    if (checkable)
      'setChecked': (args) {
        final keys = args.length == 1 ? _agentItemKeys(args.single) : null;
        if (keys == null) return false;
        final expected = _expandChecks(_ordered(keys));
        bool applied() =>
            expected.length == _checks.length && expected.containsAll(_checks);
        return applied() || setChecked(keys) && applied();
      },
  };

  /// Opens a branch and its ancestors as a single cancellable expansion.
  bool revealBranch(
    String value, {
    TreeReason reason = TreeReason.imperative,
  }) =>
      containsItem(value) &&
      item(value).branch &&
      setExpanded({
        ..._expandedNow,
        ..._ancestors(value),
        value,
      }, reason: reason);

  String? _pendingReveal;
  int _focusRequest = 0;

  /// Changes when a reveal asks the renderer to move focus and scroll the row into view.
  int get focusRequest => _focusRequest;

  /// Opens the ancestors of a known item and focuses it after expansion is accepted.
  bool reveal(String value) {
    _pendingReveal = null;
    if (!containsItem(value) || !focusableWhenDisabled && isDisabled(value)) {
      return false;
    }
    cancelPendingNavigation();
    _pendingReveal = value;
    final expanded = _expandedNow;
    final hidden = _ancestors(
      value,
    ).where((key) => !expanded.contains(key)).toList();
    if (hidden.isEmpty) {
      // Ancestors a controlled change asked to open finish it once they show.
      if (!_ancestors(value).every(isExpanded)) return true;
      _finishReveal();
      notifyListeners();
      return true;
    }
    if (setExpanded({...expanded, ...hidden})) return true;
    if (_pendingReveal == value) _pendingReveal = null;
    return false;
  }

  void _finishReveal() {
    final value = _pendingReveal;
    if (value == null) return;
    _pendingReveal = null;
    final index = visible.indexOf(value);
    if (index < 0 || !focusableWhenDisabled && isDisabled(value)) return;
    _active = value;
    _focusRequest++;
    onHighlight?.call(value, index);
  }

  final _deepRoots = <String>{};
  bool _deepAll = false;
  bool _deepEnabledOnly = false;
  TreeReason _deepReason = TreeReason.imperative;

  bool _needsLoad(TreeItem node) =>
      loadChildren != null &&
      node.branch &&
      node.children!.isEmpty &&
      !_loaded.contains(node.value);

  Iterable<TreeItem> _branches(TreeItem node) sync* {
    if (!node.branch) return;
    yield node;
    for (final child in node.children!) {
      yield* _branches(child);
    }
  }

  Set<String> _knownDeepBranches() => {
    if (_deepAll) ..._bulkBranches(enabledOnly: _deepEnabledOnly),
    for (final root in _deepRoots)
      if (_items[root] case final node?)
        for (final branch in _branches(node))
          if (!_needsLoad(branch)) branch.value,
  };

  bool _setSubtree(String v, bool open, TreeReason reason) {
    final branches = _branches(item(v)).toList();
    final keys = {for (final branch in branches) branch.value};
    if (open && _needsLoad(item(v))) {
      // Only fetch the branch the user opened. Unknown descendants remain lazy.
      _deepRoots.add(v);
      _deepReason = reason;
      return toggleBranch(v, reason: reason);
    }
    final expanded = _expandedNow;
    final next = open
        ? {
            ...expanded,
            for (final branch in branches)
              if (!_needsLoad(branch)) branch.value,
          }
        : expanded.difference(keys);
    final changed =
        next.length != expanded.length || !expanded.containsAll(next);
    if (changed && !setExpanded(next, reason: reason)) return false;
    if (open) {
      _deepRoots.add(v);
      _deepReason = reason;
    } else {
      _deepRoots.removeAll(keys);
      if (keys.contains(_stepInto?.parent)) cancelPendingNavigation();
      final cancelled = keys.where(_loading.containsKey).toList();
      for (final key in cancelled) {
        _loading.remove(key)!._cancel.complete();
      }
      if (cancelled.isNotEmpty) notifyListeners();
    }
    return changed;
  }

  bool toggleBranch(
    String v, {
    TreeReason reason = TreeReason.indicatorPress,
    bool recursive = false,
  }) {
    if (!containsItem(v) || isDisabled(v) || !item(v).branch) return false;
    if (recursive) return _setSubtree(v, !_expandedNow.contains(v), reason);
    if (_expandedNow.contains(v) || loading(v)) {
      return collapse(v, reason: reason);
    }
    return expand(v, reason: reason);
  }

  /// Opens a known branch, loading its children on demand.
  bool expand(String v, {TreeReason reason = TreeReason.imperative}) {
    if (!containsItem(v) || !item(v).branch) return false;
    final expanded = _expandedNow;
    if (expanded.contains(v)) return false;
    if (_needsLoad(item(v))) {
      if (loading(v)) return collapse(v, reason: reason);
      final request = _loading[v] = TreeLoadRequest();
      _failures.remove(v);
      notifyListeners();
      if (!request.cancelled) unawaited(_load(v, request, reason));
      return true;
    }
    final accepted = setExpanded({...expanded, v}, reason: reason);
    if (accepted) _announce(TreeAnnouncementType.expanded, v);
    return accepted;
  }

  /// Closes a branch or cancels an outstanding request to open it.
  bool collapse(String v, {TreeReason reason = TreeReason.imperative}) {
    if (!containsItem(v) || !item(v).branch) return false;
    final expanded = _expandedNow, changed = expanded.contains(v);
    if (changed &&
        !setExpanded(expanded.where((key) => key != v), reason: reason)) {
      return false;
    }
    _deepRoots.remove(v);
    if (_stepInto?.parent == v) cancelPendingNavigation();
    final pending = _loading.remove(v);
    if (pending != null) {
      pending._cancel.complete();
      notifyListeners();
    }
    if (changed) _announce(TreeAnnouncementType.collapsed, v);
    return changed || pending != null;
  }

  Iterable<String> _bulkBranches({required bool enabledOnly}) sync* {
    for (final item in _items.values) {
      if (item.branch &&
          !_needsLoad(item) &&
          (!enabledOnly || !isDisabled(item.value))) {
        yield item.value;
      }
    }
  }

  void _rememberBulk(bool open, TreeReason reason, {bool enabledOnly = false}) {
    _deepAll = open;
    _deepEnabledOnly = enabledOnly;
    if (open) {
      _deepReason = reason;
    } else {
      _deepRoots.clear();
    }
  }

  /// Opens loaded branches and follows branches supplied by later item updates.
  bool expandAll({TreeReason reason = TreeReason.imperative}) {
    final expanded = _expandedNow;
    final next = {...expanded, ..._bulkBranches(enabledOnly: false)};
    final changed = next.length != expanded.length;
    if (changed && !setExpanded(next, reason: reason)) return false;
    _rememberBulk(true, reason);
    return changed;
  }

  /// Closes all branches and ends recursive expansion for later items.
  bool collapseAll({TreeReason reason = TreeReason.imperative}) {
    final changed = _expandedNow.isNotEmpty;
    if (changed && !setExpanded([], reason: reason)) return false;
    _rememberBulk(false, reason);
    return changed;
  }

  void setCurrent(String? value) {
    if (value == '') throw ArgumentError.value(value, 'current');
    _current = value;
    if (value != null && _items.containsKey(value)) {
      setExpanded({..._expandedNow, ..._ancestors(value)});
      _active = value;
    }
    _repairFocus();
    notifyListeners();
  }

  bool setSelected(
    Iterable<String> values, {
    TreeReason reason = TreeReason.imperative,
  }) {
    final next = _ordered(values);
    if (mode == TreeMode.none || mode == TreeMode.single && next.length > 1) {
      return false;
    }
    return _selectionRequest.run(
      () => _accept(_selectedNow, next, reason, onSelect),
      () {
        if (controlledSelection) {
          _latestSelected.ask(next);
        } else {
          syncSelected(next);
        }
      },
    );
  }

  Iterable<String> _leaves(String key, {bool skipDisabled = false}) sync* {
    if (skipDisabled && isDisabled(key)) return;
    final children = item(key).children;
    if (children == null || children.isEmpty) {
      yield key;
      return;
    }
    for (final child in children) {
      yield* _leaves(child.value, skipDisabled: skipDisabled);
    }
  }

  Set<String> _expandChecks(Set<String> values) =>
      strategy == TreeCheckStrategy.independent
      ? values
      : {for (final v in values) ..._leaves(v)};
  Map<String, CheckState> _compute(Set<String> checks) {
    final states = <String, CheckState>{};
    for (final v in _items.keys.toList().reversed) {
      final children = item(v).children;
      if (strategy == TreeCheckStrategy.independent ||
          children == null ||
          children.isEmpty) {
        states[v] = checks.contains(v)
            ? CheckState.checked
            : CheckState.unchecked;
      } else {
        final first = states[children.first.value]!;
        states[v] = children.every((c) => states[c.value] == first)
            ? first
            : CheckState.mixed;
      }
    }
    return states;
  }

  static Set<String> _allChecked(Map<String, CheckState> states) => {
    for (final MapEntry(:key, :value) in states.entries)
      if (value == CheckState.checked) key,
  };

  void _refreshChecks() => _states = _compute(_checks);
  List<String> _report(Set<String> checks, Map<String, CheckState> states) => [
    for (final v in _items.keys)
      if (switch (strategy) {
        TreeCheckStrategy.independent ||
        TreeCheckStrategy.leaf => checks.contains(v),
        TreeCheckStrategy.branch => states[v] == CheckState.checked,
        TreeCheckStrategy.trunk =>
          states[v] == CheckState.checked &&
              states[_parents[v]] != CheckState.checked,
      })
        v,
  ];
  List<String> get checked => _report(_checks, _states);
  bool toggleCheck(String v) {
    if (!checkable || isDisabled(v)) return false;
    final targets = strategy == TreeCheckStrategy.independent
        ? [v]
        : _leaves(v, skipDisabled: true).toList();
    if (targets.isEmpty) return false;
    final next = _checksNow;
    if (targets.every(next.contains)) {
      next.removeAll(targets);
    } else {
      next.addAll(targets);
    }
    return _changeChecks(next, TreeReason.itemPress);
  }

  bool setChecked(Iterable<String> values) {
    if (disabled || !checkable) return false;
    final next = _expandChecks(_ordered(values));
    final checks = _checksNow;
    if ({
      ...next,
      ...checks,
    }.any((v) => isDisabled(v) && next.contains(v) != checks.contains(v))) {
      return false;
    }
    return _changeChecks(next, TreeReason.imperative);
  }

  bool _changeChecks(Set<String> next, TreeReason reason) {
    final states = _compute(next), before = _checksNow;
    return _checkRequest.run(
      () => _accept(
        _report(before, _compute(before)).toSet(),
        _report(next, states).toSet(),
        reason,
        onCheck,
      ),
      () {
        if (controlledChecks) {
          _latestChecks.ask(next);
        } else {
          _checks = next;
          _states = states;
          notifyListeners();
        }
      },
    );
  }

  ({String parent, bool Function()? stillFocused, Object? event})? _stepInto;

  /// Forget a queued arrow-key move when focus leaves the tree.
  void cancelPendingNavigation() => _stepInto = null;

  void _enterLoadedChild() {
    final step = _stepInto;
    if (step == null) return;
    final parent = step.parent;
    if (parent != active || loading(parent) || !isExpanded(parent)) return;
    final target = item(parent).children!
        .where((child) => focusableWhenDisabled || !isDisabled(child.value))
        .firstOrNull;
    if (target == null) return;
    cancelPendingNavigation();
    if (step.stillFocused?.call() == false) return;
    focus(target.value);
    onHighlight?.call(target.value, visible.indexOf(target.value));
    if (automatic && mode == TreeMode.single) {
      withChangeEvent(
        step.event,
        () => _select(
          target.value,
          shift: false,
          toggle: false,
          reason: TreeReason.navigation,
          from: parent,
        ),
      );
    }
  }

  void focus(String v) {
    if (_active != v && _stops.contains(v)) {
      cancelPendingNavigation();
      _active = v;
      notifyListeners();
    }
  }

  void _select(
    String v, {
    required bool shift,
    required bool toggle,
    required TreeReason reason,
    String? from,
  }) {
    if (mode == TreeMode.none || isDisabled(v)) return;
    if (mode == TreeMode.multiple && shift) {
      final visibleKeys = visible;
      if (!visibleKeys.contains(_anchor)) _anchor = from ?? v;
      final a = visibleKeys.indexOf(_anchor!), b = visibleKeys.indexOf(v);
      _rangeBase ??= _selectedNow;
      setSelected({
        ..._rangeBase!,
        ...visibleKeys
            .sublist(a < b ? a : b, (a > b ? a : b) + 1)
            .where((k) => !isDisabled(k)),
      }, reason: reason);
    } else {
      _anchor = v;
      _rangeBase = null;
      final selected = _selectedNow;
      if (toggle && selected.contains(v)) {
        setSelected(selected.where((k) => k != v), reason: reason);
      } else {
        setSelected([
          if (mode == TreeMode.multiple && toggle) ...selected,
          v,
        ], reason: reason);
      }
    }
  }

  void press(
    String v, {
    bool shift = false,
    bool modifier = false,
    void Function()? requestFocus,
    ActionInput input = const ActionInput(),
  }) {
    final from = active;
    focus(v);
    if (active == v) requestFocus?.call();
    if (isDisabled(v) || pending(v)) return;
    _select(
      v,
      shift: shift,
      toggle: mode == TreeMode.multiple || modifier,
      reason: TreeReason.itemPress,
      from: from,
    );
    if (expandOnPress && item(v).branch) {
      toggleBranch(v, reason: TreeReason.itemPress);
    }
    _act(v, input);
  }

  /// Handles a tree key. When an arrow waits for lazy children, [stillFocused]
  /// lets the renderer confirm the requesting row still owns focus.
  /// Handles a key on the active item. [event] is the renderer's own key
  /// event, which the changes the key makes carry, even one that waits for a
  /// loading branch's children.
  bool key(
    String key, {
    ActionInput input = const ActionInput(),
    bool rtl = false,
    bool alt = false,
    bool fieldsetDisabled = false,
    bool Function()? stillFocused,
    bool shift = false,
    bool modifier = false,
    Duration? elapsed,
    String Function(String value)? labelForSearch,
    Object? event,
  }) => withChangeEvent(
    event ?? currentChangeEvent,
    () => _key(
      key,
      input: input,
      rtl: rtl,
      alt: alt,
      fieldsetDisabled: fieldsetDisabled,
      stillFocused: stillFocused,
      shift: shift,
      modifier: modifier,
      elapsed: elapsed,
      labelForSearch: labelForSearch,
    ),
  );

  bool _key(
    String key, {
    required ActionInput input,
    required bool rtl,
    required bool alt,
    required bool fieldsetDisabled,
    required bool Function()? stillFocused,
    required bool shift,
    required bool modifier,
    required Duration? elapsed,
    required String Function(String value)? labelForSearch,
  }) {
    final v = active;
    final inactive = disabled || fieldsetDisabled;
    if (v == null || inactive && !focusableWhenDisabled) return false;
    final forward = rtl ? 'ArrowLeft' : 'ArrowRight';
    final backward = rtl ? 'ArrowRight' : 'ArrowLeft';
    if (alt) {
      if (inactive ||
          modifier ||
          key != forward && key != backward ||
          !item(v).branch ||
          isDisabled(v)) {
        return false;
      }
      _setSubtree(v, key == forward, TreeReason.navigation);
      return true;
    }
    if (modifier && (key == forward || key == backward)) return false;
    final stops = _stops, at = stops.indexOf(v);
    final now = _typeahead.time(elapsed);
    String? target;
    if (key == 'ArrowUp' || key == 'ArrowDown') {
      target =
          stops[(at + (key == 'ArrowDown' ? 1 : -1)).clamp(
            0,
            stops.length - 1,
          )];
    } else if (key == 'Home' || key == 'End') {
      target = key == 'Home' ? stops.first : stops.last;
    } else if (key == forward) {
      if (!item(v).branch) return false;
      if (!_expandedNow.contains(v)) {
        if (inactive || isDisabled(v)) return false;
        if (loading(v)) {
          // The key that stepped in is the change's, once the child lands.
          _stepInto = (
            parent: v,
            stillFocused: stillFocused,
            event: currentChangeEvent,
          );
        } else {
          toggleBranch(v, reason: TreeReason.navigation);
        }
        return true;
      }
      target = item(
        v,
      ).children!.map((n) => n.value).where(stops.contains).firstOrNull;
    } else if (key == backward) {
      if (_expandedNow.contains(v) && !inactive && !isDisabled(v)) {
        toggleBranch(v, reason: TreeReason.navigation);
        return true;
      }
      target = _ancestors(v).where(stops.contains).firstOrNull;
    } else if (inactive &&
        (key == '*' ||
            key == 'Enter' ||
            key == ' ' && !_typeahead.active(now) ||
            modifier)) {
      return false;
    } else if (key == '*') {
      setExpanded({
        ..._expandedNow,
        for (final sibling in _items.values)
          if (_parents[sibling.value] == _parents[v] &&
              sibling.branch &&
              !isDisabled(sibling.value) &&
              !_needsLoad(sibling))
            sibling.value,
      }, reason: TreeReason.navigation);
      return true;
    } else if (key == 'Enter' && !modifier) {
      press(v, shift: shift, modifier: modifier, input: input);
      return true;
    } else if (key == ' ' && !_typeahead.active(now)) {
      if (checkable) {
        toggleCheck(v);
      } else if (mode != TreeMode.none) {
        _select(v, shift: shift, toggle: true, reason: TreeReason.itemPress);
      } else {
        return false;
      }
      return true;
    } else if (modifier &&
        !shift &&
        key.toLowerCase() == 'a' &&
        mode == TreeMode.multiple) {
      final allowed = visible.where((k) => !isDisabled(k)).toSet();
      setSelected(
        _selectedNow.containsAll(allowed) ? [] : allowed,
        reason: TreeReason.navigation,
      );
      return true;
    } else if (!modifier && key.runes.length == 1) {
      target = _typeahead.search(
        key,
        stops,
        at,
        labelForSearch ?? (v) => item(v).label,
        now,
      );
    } else {
      return false;
    }
    if (target == null) return false;
    focus(target);
    onHighlight?.call(target, visible.indexOf(target));
    if (inactive) return true;
    // Only vertical moves extend a range or stay put with Shift. Stepping in,
    // stepping out and typeahead follow focus with automatic activation.
    final vertical =
        key == 'ArrowUp' || key == 'ArrowDown' || key == 'Home' || key == 'End';
    final follows = mode == TreeMode.single && automatic && !modifier;
    if (vertical &&
            mode == TreeMode.multiple &&
            shift &&
            (!(key == 'Home' || key == 'End') || modifier) ||
        follows && (!vertical || !shift)) {
      _select(
        target,
        shift: shift,
        toggle: false,
        reason: TreeReason.navigation,
        from: v,
      );
    }
    return true;
  }
}

typedef TreeRow = ({TreeItem item, int level, int position, int siblings});

/// Flattens expanded branches while preserving each row's hierarchical metadata.
class TreeWindow {
  TreeWindow(this.controller)
    : _active = controller.active,
      _focusRequest = controller.focusRequest {
    _flatten();
    layout = Virtualizer(
      keys: rows.map((r) => r.item.value),
      estimate: (_) => 32,
    );
    controller.addListener(_sync);
  }
  final TreeController controller;
  late final Virtualizer layout;
  late List<TreeRow> rows;
  String? _active;
  int _focusRequest;
  void _flatten() {
    final next = <TreeRow>[];
    void visit(List<TreeItem> siblings, int level) {
      for (final (index, item) in siblings.indexed) {
        next.add((
          item: item,
          level: level,
          position: index + 1,
          siblings: siblings.length,
        ));
        if (controller.isExpanded(item.value) && item.children != null) {
          visit(item.children!, level + 1);
        }
      }
    }

    visit(controller.roots, 1);
    rows = next;
  }

  void _sync() {
    _flatten();
    final keys = rows.map((r) => r.item.value).toList();
    if (keys.length != layout.keys.length ||
        keys.indexed.any((e) => layout.keys[e.$1] != e.$2)) {
      layout.replaceKeys(keys);
    }
    if (_active != controller.active ||
        _focusRequest != controller.focusRequest) {
      _focusRequest = controller.focusRequest;
      _active = controller.active;
      final index = keys.indexOf(_active ?? '');
      if (index >= 0) layout.scrollToIndex(index);
    }
  }

  void dispose() {
    controller.removeListener(_sync);
    layout.dispose();
  }
}
