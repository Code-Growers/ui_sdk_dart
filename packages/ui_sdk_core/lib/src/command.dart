import 'hidden_options.dart';
import 'agent_string_list.dart';
import 'async_options.dart';
import 'text_match.dart';
import 'shortcuts.dart';
import 'ranked_groups.dart';
import 'list_input_step.dart';
import 'list_composition.dart';
import 'dart:async';
import 'action.dart';
import 'change_request.dart';
import 'controller.dart';
import 'observation.dart';

class CommandItem {
  const CommandItem(
    this.value,
    this.label, {
    this.keywords = const [],
    this.disabled = false,
    this.children,
    this.shortcut,
    this.group,
    this.onSelect,
    this.confirm,
  });
  final String value, label;
  final List<String> keywords;
  final bool disabled;
  final List<CommandItem>? children;
  final String? shortcut, group;
  final FutureOr<void> Function(ActionSelection<CommandReason>)? onSelect;

  /// What a person must approve before an agent runs this command or opens its page, like "Deletes the project".
  final String? confirm;
}

enum CommandFilter { fuzzy, contains, startsWith, none }

enum CommandReason {
  input,
  navigation,
  run,
  back,
  escape,
  imperative,
  shortcut,
  hover,
}

double commandScore(String label, String query) => fuzzyScore(label, query);

class CommandController with ControllerNotifications, HiddenOptions {
  CommandController(
    List<CommandItem> items, {
    this.emptyItems,
    this.filter = CommandFilter.fuzzy,
    this.filterItem,
    this.autoHighlight = true,
    this.loop = true,
    this.onAction,
    this.onActionWithDetails,
    this.onQueryChange,
    this.onPagesChange,
    this.onValueChange,
    this.controlledQuery = false,
    this.controlledPages = false,
    this.controlledValue = false,
    String initialQuery = "",
    List<String> initialPages = const [],
    String? initialValue,
    this.source,
  }) : _items = List.unmodifiable(items),
       _query = initialQuery {
    if (source?.hasLoaded == true) _items = List.unmodifiable(source!.items);
    _warnDuplicateValues(_items);
    _setPages(initialPages);
    _settle();
    if (initialValue != null) _active = initialValue;
    source?.addListener(_sourceChanged);
  }
  List<CommandItem> _items;
  List<CommandItem> get items => _items;

  /// In development (with asserts on), warns when two items of one list share
  /// a value, as upstream does when two rendered items register one value:
  /// the highlight, `run` and the item ids can't tell them apart.
  static void _warnDuplicateValues(List<CommandItem> items) {
    assert(() {
      void check(List<CommandItem> level) {
        final seen = <String>{};
        for (final item in level) {
          if (!seen.add(item.value)) {
            // ignore: avoid_print
            print(
              'command: Two items have the value "${item.value}". '
              'Give each item its own value.',
            );
          }
          if (item.children case final children?) check(children);
        }
      }

      check(items);
      return true;
    }());
  }

  final AsyncOptions<CommandItem>? source;
  final _external = ExternalOptionState();
  final _announcements = PendingAnnouncements();
  bool _disposed = false;
  bool get announcePending => _announcements.active;
  AsyncOptionsStatus get status => _stack.isEmpty
      ? source?.status ?? _external.status
      : AsyncOptionsStatus.idle;
  final bool controlledQuery, controlledPages, controlledValue;
  final _shortcutCleanup = <void Function()>{};
  final _shortcutUpdates = <void Function()>{};
  void _sourceChanged() {
    if (source!.status == AsyncOptionsStatus.idle) {
      replaceItems(source!.items);
    } else {
      notifyListeners();
    }
  }

  void dispose() {
    _disposed = true;
    _announcements.clear();
    source?.removeListener(_sourceChanged);
    for (final remove in _shortcutCleanup.toList()) {
      remove();
    }
  }

  void replaceItems(Iterable<CommandItem> next) {
    final path = pages;
    _items = List.unmodifiable(next);
    _warnDuplicateValues(_items);
    _setPages(path);
    if (!controlledValue &&
        !results.any((i) => i.value == active && !i.disabled)) {
      _settle();
    }
    for (final update in _shortcutUpdates.toList()) {
      update();
    }
    notifyListeners();
  }

  void _setPages(List<String> next) {
    final previous = _stack.toList();
    _stack.clear();
    var level = items;
    for (final (index, key) in next.indexed) {
      final item = level
          .where((i) => i.value == key && i.children != null)
          .firstOrNull;
      if (item == null) break;
      _stack.add((
        item,
        index < previous.length && previous[index].$1.value == key
            ? previous[index].$2
            : query,
      ));
      level = item.children!;
    }
  }

  final _pagesRequest = ChangeRequest();
  final _queryRequest = ChangeRequest();
  final _activeRequest = ChangeRequest();
  late final _latestPages = LatestValue<List<String>>(() => pages);
  late final _latestQuery = LatestValue<String>(() => _query);
  late final _latestActive = LatestValue<String?>(() => _active);

  void syncPages(List<String> path) {
    final next = List<String>.of(path);
    _pagesRequest.sync(() {
      _latestPages.clear();
      _setPages(next);
      if (!controlledValue) _settle();
      notifyListeners();
    });
  }

  int _queryRevision = 0;
  ({String text, CommandReason reason})? _requestedHighlight;

  void syncQuery(String text, {bool composing = false}) {
    final hold =
        composing || _queryRequest.isRequesting && _composingFrom != null;
    _queryRequest.sync(() {
      _latestQuery.clear();
      final revision = ++_queryRevision;
      final request = _requestedHighlight;
      _requestedHighlight = null;
      _composingFrom = hold ? _composingFrom ?? _query : null;
      _query = text;
      if (!hold) {
        if (!controlledValue) _settle();
        if (_stack.isEmpty && source != null && source!.query != text) {
          source!.setQuery(text);
        }
        if (request != null && request.text != text) {
          // Owners may apply the proposed value and normalized text together.
          scheduleMicrotask(() {
            if (!_disposed && revision == _queryRevision) {
              _requestSearchHighlight(text, request.reason);
            }
          });
        }
      }
      notifyListeners();
    });
  }

  void syncValue(String? value) {
    _activeRequest.sync(() {
      _latestActive.clear();
      if (value != active) {
        _active = value;
        notifyListeners();
      }
    });
  }

  bool get hasMore => _stack.isEmpty && (source?.hasMore ?? _external.hasMore);
  bool get canRetry => _stack.isEmpty && (source != null || _external.hasMore);

  /// Reports paging state when the app supplies command results.
  void syncOptionStatus(
    AsyncOptionsStatus status, {
    Object? error,
    FutureOr<void> Function()? onLoadMore,
  }) {
    if (source == null && _external.sync(status, error, onLoadMore)) {
      notifyListeners();
    }
  }

  Object get _search => (query, _stack.lastOrNull?.$1);

  @override
  void notifyListeners() {
    _external.searched(_search);
    super.notifyListeners();
  }

  void loadMore() {
    if (!hasMore || status == AsyncOptionsStatus.loading) return;
    if (source case final loader?) {
      unawaited(loader.loadMore());
    } else {
      unawaited(
        _external.loadMore((_search, results.length), () {
          if (!_disposed) notifyListeners();
        }),
      );
    }
  }

  void retry() {
    if (!canRetry || status != AsyncOptionsStatus.error) return;
    if (hasMore) {
      loadMore();
    } else if (source case final loader?) {
      unawaited(loader.reload());
    }
  }

  final List<CommandItem>? emptyItems;
  final CommandFilter filter;

  /// Overrides [filter] for nonblank queries. Return a positive numeric score
  /// to rank a match, or a boolean to keep or hide it in its original order.
  final Object Function(CommandItem item, String query)? filterItem;
  final bool autoHighlight, loop;
  final FutureOr<void> Function(String value)? onAction;
  final FutureOr<void> Function(String value, ActionDetails details)?
  onActionWithDetails;
  final void Function(QueryChange<CommandReason>)? onQueryChange;
  final void Function(ValueChange<List<String>, CommandReason>)? onPagesChange;
  final void Function(ValueChange<String?, CommandReason>)? onValueChange;
  final _stack = <(CommandItem, String)>[];
  List<String> get pages => List.unmodifiable(_stack.map((v) => v.$1.value));
  String _query;
  String? _composingFrom;
  String get filterQuery => _composingFrom ?? _query;
  String get query => _query;
  String? _active;
  String? get active => _active;
  final _actions = <String, ButtonAction>{};
  bool pending(String value) => _actions[value]?.pending ?? false;
  Object? error(String value) => _actions[value]?.error;
  num _matchScore(CommandItem item, String needle, String text) {
    if (filterItem case final custom?) {
      final match = custom(item, text);
      return switch (match) {
        num score => score,
        bool keep => keep ? 1 : 0,
        _ => throw ArgumentError.value(
          match,
          'filterItem',
          'Expected a score or a boolean',
        ),
      };
    }
    switch (filter) {
      case CommandFilter.fuzzy:
        return fuzzyItemScore(item.label, item.keywords, needle);
      case CommandFilter.contains:
      case CommandFilter.startsWith:
        return itemMatchesNeedle(
              item.label,
              item.keywords,
              needle,
              startsWith: filter == CommandFilter.startsWith,
            )
            ? 1
            : 0;
      case CommandFilter.none:
        return 1;
    }
  }

  /// Each named group ranks by its best match. Ungrouped commands rank separately.
  List<MapEntry<String?, List<CommandItem>>> get resultGroups =>
      _resultGroups(filterQuery);

  List<MapEntry<String?, List<CommandItem>>> _resultGroups(String text) {
    final trimmed = text.trim();
    final source =
        _stack.lastOrNull?.$1.children ??
        (trimmed.isEmpty ? emptyItems : null) ??
        items;
    final needle = foldText(trimmed);
    final groups = <Object, List<CommandItem>>{};
    for (final (index, item) in source.indexed) {
      (groups[item.group ?? index] ??= []).add(item);
    }
    final ordered =
        trimmed.isEmpty || filter == CommandFilter.none && filterItem == null
        ? groups.values
        : rankGroups(groups.values, (item) => _matchScore(item, needle, text));
    return [for (final rows in ordered) MapEntry(rows.first.group, rows)];
  }

  List<CommandItem> get results => [
    for (final section in resultGroups) ...section.value,
  ];

  Map<String?, List<CommandItem>> get groups {
    final groups = <String?, List<CommandItem>>{};
    for (final item in results) {
      (groups[item.group] ??= []).add(item);
    }
    return groups;
  }

  void _settle() => _active = autoHighlight
      ? results.where((i) => !i.disabled).firstOrNull?.value
      : null;
  bool search(
    String text, {
    CommandReason reason = CommandReason.input,
    bool composing = false,
  }) {
    final held = _composingFrom;
    final commit = held != null && !composing;
    if (text == _latestQuery.value && !commit) return false;
    final revision = ++_queryRevision;
    _requestedHighlight = null;
    _composingFrom = composing ? held ?? query : null;
    final change = QueryChange(text, reason, composing: composing);
    final before = active;
    final accepted = _queryRequest.run(
      () {
        onQueryChange?.call(change);
        return !change.cancelled || commit && text == query;
      },
      () {
        if (!controlledQuery || commit && text == query) {
          syncQuery(text, composing: composing);
        } else {
          _latestQuery.ask(text);
        }
      },
    );
    // An uncontrolled highlight that follows the new results is reported.
    if (accepted && !controlledValue && active != before) {
      onValueChange?.call(ValueChange(active, reason));
    }
    if (!accepted) {
      _composingFrom = held;
    } else if (!composing &&
        controlledQuery &&
        controlledValue &&
        (filterItem != null || filter != CommandFilter.none)) {
      if (_queryRevision == revision) {
        _requestedHighlight = (text: text, reason: reason);
        _requestSearchHighlight(text, reason);
      } else {
        _requestSearchHighlight(filterQuery, reason);
      }
    }
    return accepted;
  }

  void _requestSearchHighlight(String text, CommandReason reason) {
    final matches = _resultGroups(text).expand((group) => group.value);
    final next = autoHighlight
        ? matches.where((item) => !item.disabled).firstOrNull?.value
        : matches.where((item) => item.value == active).firstOrNull?.value;
    _requestHighlight(next, reason);
  }

  void endComposition(String text) {
    if (_composingFrom != null || text != query) search(text);
  }

  bool highlight(
    String? value, {
    CommandReason reason = CommandReason.navigation,
  }) {
    if (value != null && !results.any((i) => i.value == value && !i.disabled)) {
      return false;
    }
    return _requestHighlight(value, reason);
  }

  bool _requestHighlight(String? value, CommandReason reason) {
    if (value == _latestActive.value) return false;
    final change = ValueChange(value, reason);
    return _activeRequest.run(
      () {
        onValueChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlledValue) {
          _latestActive.ask(value);
        } else {
          syncValue(value);
        }
      },
    );
  }

  void move(int delta, {bool edge = false}) {
    final enabled = reachableOptions(
      results.where((i) => !i.disabled),
      (item) => item.value,
      active,
    );
    if (enabled.isEmpty) return;
    var next = enabled.indexWhere((i) => i.value == active);
    if (!edge && delta > 0 && next == enabled.length - 1 && hasMore) {
      loadMore();
      return;
    }
    next = next < 0 ? (delta < 0 ? enabled.length - 1 : 0) : next + delta;
    highlight(
      enabled[edge
              ? (delta < 0 ? 0 : enabled.length - 1)
              : loop && delta.abs() == 1
              ? next % enabled.length
              : next.clamp(0, enabled.length - 1)]
          .value,
    );
  }

  bool setPages(List<String> path) {
    var level = items;
    for (final key in path) {
      final item = level
          .where((i) => i.value == key && !i.disabled && i.children != null)
          .firstOrNull;
      if (item == null) return false;
      level = item.children!;
    }
    bool same(List<String> pages) =>
        path.length == pages.length &&
        path.indexed.every((e) => pages[e.$1] == e.$2);
    if (same(_latestPages.value)) return false;
    final event = ValueChange(
      List<String>.unmodifiable(path),
      CommandReason.imperative,
    );
    return _pagesRequest.run(
          () {
            onPagesChange?.call(event);
            return !event.cancelled;
          },
          () {
            if (controlledPages) {
              _latestPages.ask(event.value);
            } else {
              syncPages(event.value);
            }
          },
        ) &&
        same(pages);
  }

  void bindObservation(
    ValueObservationBinding<String?> binding,
    ObservationRegistry? registry, {
    required String label,
  }) {
    Iterable<AgentItem> choices() => results.map(
      (item) => AgentItem(
        item.value,
        item.label,
        disabled: item.disabled,
        confirm: item.confirm,
      ),
    );
    binding.bind(
      registry,
      this,
      component: 'command',
      items: choices,
      normalizeValue: (input) {
        if (input == null || input == active) return input;
        if (input is String) {
          final match = AgentItem.resolve(choices(), input);
          if (match != null) return match.value;
        }
        throw const FormatException(
          'Expected a command value or unique label.',
        );
      },
      key: 'value',
      action: 'setValue',
      read: () => active,
      write: highlight,
      label: label,
      locked: () => false,
      stepConfirms: (step) => step.action == 'setPages'
          ? _pageConfirms(agentStringList(step.arguments.firstOrNull))
          : const [],
      extraActions: () => {
        'run': (args) {
          final value = args.single;
          if (value is! String ||
              !results.any((item) => item.value == value && !item.disabled)) {
            return false;
          }
          return runAction(value);
        },
        'setQuery': (args) =>
            args.length == 1 &&
            args.single is String &&
            (query == args.single ||
                search(
                      args.single as String,
                      reason: CommandReason.imperative,
                    ) &&
                    query == args.single),
        'setPages': (args) {
          final pages = args.length == 1 ? agentStringList(args.single) : null;
          return pages != null && setPages(pages);
        },
      },
    );
  }

  /// The items with [value] an agent's step can name: one it runs, or a page
  /// on the way to another.
  Iterable<CommandItem> agentCommands(String value) {
    final found = <CommandItem>{
      for (final item in results)
        if (item.value == value) item,
    };
    void visit(List<CommandItem> level) {
      for (final item in level) {
        if (item.value == value) found.add(item);
        if (item.children case final children?) visit(children);
      }
    }

    visit(items);
    return found;
  }

  /// What a person must approve for each page on [path].
  Iterable<String?> _pageConfirms(List<String>? path) sync* {
    var level = items;
    for (final key in path ?? const <String>[]) {
      final item = level.where((item) => item.value == key).firstOrNull;
      if (item == null) return;
      yield item.confirm;
      level = item.children ?? const [];
    }
  }

  bool back({CommandReason reason = CommandReason.back}) {
    final pages = _latestPages.value;
    if (pages.isEmpty) return false;
    final change = ValueChange(pages.take(pages.length - 1).toList(), reason);
    return _pagesRequest.run(
      () {
        onPagesChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlledPages) {
          _latestPages.ask(change.value);
          return;
        }
        final (page, prior) = _stack.removeLast();
        _composingFrom = null;
        if (!controlledQuery) _query = prior;
        if (!controlledValue) _active = page.value;
        notifyListeners();
      },
    );
  }

  Iterable<CommandItem> _walk(List<CommandItem> data) sync* {
    for (final item in data) {
      yield item;
      if (item.children case final children?) yield* _walk(children);
    }
  }

  /// Returns the cleanup for this command tree's keyboard registrations.
  void Function() registerShortcuts(
    SdkShortcutRegistry registry, {
    String? scope,
  }) {
    final removers = <void Function()>[];
    void register() {
      for (final remove in removers) {
        remove();
      }
      removers.clear();
      for (final item in _walk(items)) {
        if (item.shortcut case final keys? when keys.isNotEmpty) {
          removers.add(
            registry.register(
              ShortcutBinding(
                keys,
                () => unawaited(
                  _runAction(
                    item.value,
                    CommandReason.shortcut,
                    registry.currentPress ?? const ActionInput(),
                  ),
                ),
                scope: scope,
                description: item.label,
                when: () => !item.disabled && !pending(item.value),
              ),
            ),
          );
        }
      }
    }

    register();
    _shortcutUpdates.add(register);
    void detach() {
      _shortcutCleanup.remove(detach);
      _shortcutUpdates.remove(register);
      for (final remove in removers) {
        remove();
      }
      removers.clear();
    }

    _shortcutCleanup.add(detach);
    return detach;
  }

  Future<void> run([
    String? value,
    ActionInput input = const ActionInput(),
  ]) async {
    await runAction(value, input);
  }

  Future<bool> runAction([
    String? value,
    ActionInput input = const ActionInput(),
  ]) => _runAction(value, CommandReason.run, input);

  Future<bool> _runAction(
    String? value,
    CommandReason reason,
    ActionInput input,
  ) async {
    final key = value ?? active;
    final item =
        results.where((i) => i.value == key).firstOrNull ??
        _walk(items).where((i) => i.value == key).firstOrNull;
    if (_disposed || item == null || item.disabled) return false;
    final action = _actions.putIfAbsent(item.value, ButtonAction.new);
    if (action.running) return false;
    var accepted = false;
    final details = ActionDetails(input);
    await action.pressAll(
      (track) {
        bool select() {
          final selection = ActionSelection(item.value, reason, details);
          track(item.onSelect?.call(selection));
          return !selection.cancelled;
        }

        if (item.children != null) {
          accepted = _enterPage(item, reason, select);
        } else if (select()) {
          accepted = true;
          track(onAction?.call(item.value));
          track(onActionWithDetails?.call(item.value, details));
        }
      },
      changed: () {
        if (_disposed) return;
        _announcements.update(item.value, action.pending, notifyListeners);
        notifyListeners();
      },
    );
    return accepted && action.error == null;
  }

  bool _enterPage(
    CommandItem item,
    CommandReason reason,
    bool Function() select,
  ) {
    final next = [..._latestPages.value, item.value];
    final accepted = _pagesRequest.run(
      () {
        if (!select()) return false;
        final change = ValueChange(List<String>.unmodifiable(next), reason);
        onPagesChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlledPages) {
          _latestPages.ask(next);
          return;
        }
        _stack.add((item, query));
        _composingFrom = null;
        if (!controlledQuery) _query = '';
        if (!controlledValue) _settle();
        notifyListeners();
      },
    );
    return accepted && (!controlledPages || pages.lastOrNull == item.value);
  }

  bool key(
    String key, {
    bool apple = false,
    bool control = false,
    bool meta = false,
    bool alt = false,
    bool shift = false,
    Object? event,
  }) {
    final step = listInputStep(
      key,
      apple: apple,
      control: control,
      meta: meta,
      alt: alt,
      shift: shift,
    );
    if (step != null) {
      move(step.delta, edge: step.edge);
      return true;
    }
    switch (key) {
      case 'Enter':
        run(
          null,
          ActionInput(
            event: event,
            control: control,
            meta: meta,
            alt: alt,
            shift: shift,
          ),
        );
        return true;
      case 'Escape':
        return _latestQuery.value.isNotEmpty
            ? search('', reason: CommandReason.escape)
            : back(reason: CommandReason.escape);
      case 'Backspace':
        return _latestQuery.value.isEmpty && back();
      default:
        return false;
    }
  }
}
