import 'observed_value.dart';
import 'dart:async';
import 'change_source.dart';
export 'change_source.dart'
    show
        ChangeSource,
        currentChangeSource,
        withChangeSource,
        currentChangeEvent,
        withChangeEvent;
import 'primitive_schema.dart' show primitiveSchemas;
import 'controller.dart';
import 'text_match.dart';

class ObservedChange {
  const ObservedChange({
    required this.ref,
    required this.component,
    required this.label,
    required this.key,
    required this.previous,
    required this.value,
    required this.reason,
    required this.source,
    required this.redacted,
    this.reverted = false,
  });
  final String ref, component, key, reason;
  final String? label;
  final Object? previous, value;
  final ChangeSource source;
  final bool redacted, reverted;
  ObservedChange asReverted() => _copy(value, reverted: true);
  ObservedChange _copy(Object? next, {bool reverted = false}) => ObservedChange(
    ref: ref,
    component: component,
    label: label,
    key: key,
    previous: previous,
    value: next,
    reason: reason,
    source: source,
    redacted: redacted,
    reverted: reverted,
  );
}

typedef AgentMethod = FutureOr<bool> Function(List<Object?> arguments);

/// Bind an action with no arguments and verify that its state actually changed.
AgentMethod agentCommand<T>(T Function() read, bool Function() run) => (args) {
  if (args.isNotEmpty) return false;
  final before = read();
  return run() && before != read();
};

class AgentStep {
  AgentStep(this.ref, this.action, [Iterable<Object?> arguments = const []])
    : arguments = List.unmodifiable(arguments);

  /// Checks a value or option label before later steps run.
  AgentStep.expect(String ref, Object? value, {String key = 'value'})
    : this(ref, 'expect', [key, value]);

  final String ref, action;
  final List<Object?> arguments;
}

/// An app-declared route to a control that may be unmounted.
class AgentRevealPath {
  AgentRevealPath(this.target, Iterable<AgentStep> steps, {this.settled})
    : steps = List.unmodifiable(steps) {
    if (target.trim().isEmpty || this.steps.isEmpty)
      throw ArgumentError(
        'A reveal path needs a target and at least one step.',
      );
  }

  final String target;
  final List<AgentStep> steps;

  /// Waits for the renderer to mount newly visible controls after each step.
  final FutureOr<void> Function()? settled;
}

/// Maximum number of data-only choices shown inline in the upstream page snapshot.
const agentDataPreviewLimit = 10;

class AgentItem {
  const AgentItem(this.value, this.label, {this.disabled = false});
  final String value, label;
  final bool disabled;

  /// An exact value wins over labels. A folded label must name a single item.
  static AgentItem? resolve(Iterable<AgentItem> items, String target) =>
      resolveAll(items, [target])?.single;

  /// Resolves every target against the same set of choices in one pass.
  static List<AgentItem>? resolveAll(
    Iterable<AgentItem> items,
    List<String> targets, {
    bool allowCustomValue = false,
  }) {
    if (targets.isEmpty) return [];
    final wantedKeys = targets.toSet();
    final wantedLabels = wantedKeys.map(_foldAgentText).toSet()..remove('');
    final keys = <String, AgentItem?>{}, names = <String, AgentItem?>{};
    for (final item in items) {
      if (wantedKeys.contains(item.value)) {
        keys[item.value] = keys.containsKey(item.value) ? null : item;
      }
      final label = _foldAgentText(item.label);
      if (wantedLabels.contains(label)) {
        names[label] = names.containsKey(label) ? null : item;
      }
    }
    final result = <AgentItem>[];
    for (final target in targets) {
      final folded = _foldAgentText(target);
      if (allowCustomValue &&
          target.isNotEmpty &&
          !keys.containsKey(target) &&
          !names.containsKey(folded)) {
        result.add(AgentItem(target, target));
        continue;
      }
      final item = keys.containsKey(target) ? keys[target] : names[folded];
      if (item == null) return null;
      result.add(item);
    }
    return result;
  }
}

class AgentComponent {
  AgentComponent(
    this.ref,
    this.component,
    this.label,
    Map<String, Object?> state,
    Iterable<String> actions,
    this.confirm, {
    this.placeholder,
    this.row,
    Iterable<AgentItem> items = const [],
    this.moreItems = 0,
    Iterable<String> sections = const [],
  }) : sections = List.unmodifiable(sections),
       items = List.unmodifiable(items),
       state = Map.unmodifiable(state),
       actions = List.unmodifiable(actions);
  final String ref, component;
  final String? label, confirm, placeholder, row;
  final Map<String, Object?> state;
  final List<String> actions, sections;

  /// A label qualified by the named sections containing the control.
  String? get qualifiedLabel => _qualifiedLabel(label, sections);
  final List<AgentItem> items;
  final int moreItems;
}

String? _qualifiedLabel(String? label, List<String> sections) =>
    label == null || sections.isEmpty
    ? label
    : [...sections, label].join(' > ');

final _wordSeparators = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
String _foldAgentText(String text) =>
    foldText(text.replaceAll('ß', 'ss').replaceAll('ẞ', 'ss'));
String _agentWords(String folded) =>
    ' $folded '.replaceAll(_wordSeparators, ' ');

enum AgentStatus {
  completed,
  unavailable,
  ambiguous,
  confirmationRequired,
  refused,
  confirmationTimedOut,

  /// A step's value is not of the kind its option takes. Nothing changed.
  invalidArgument,

  /// The control is behind an open modal popup. Nothing changed.
  covered,
}

class AgentResult {
  const AgentResult(this.status, this.completed, {this.message});
  final AgentStatus status;
  final int completed;

  /// What went wrong, for a step whose value its option doesn't take.
  final String? message;
}

/// Reads a `set<Key>` step's value as the kind its option takes: text with a
/// number in it for a number option. Returns the arguments to use, or a
/// message when the value isn't of that kind.
(List<Object?>?, String?) _typedArguments(String component, AgentStep step) {
  final action = step.action, args = step.arguments;
  if (!action.startsWith('set') || action.length < 4 || args.length != 1)
    return (args, null);
  final key = action[3].toLowerCase() + action.substring(4);
  final kind = primitiveSchemas[component]?.options[key]?.kind;
  final value = args.single;
  String quoted(Object? value) => value is String ? '"$value"' : '$value';
  switch (kind) {
    case 'boolean' when value is! bool:
      return (null, '$action takes true or false, not ${quoted(value)}');
    // Dart callers may pass a check state value itself.
    case 'checked'
        when value is! bool && value is! Enum && value != 'indeterminate':
      return (
        null,
        '$action takes true, false or "indeterminate", not ${quoted(value)}',
      );
    case 'number' when value is String:
      final number = num.tryParse(value.trim());
      if (number == null)
        return (null, '$action takes a number, not ${quoted(value)}');
      return ([number], null);
    // Null clears an optional number, like a rating's.
    case 'number' when value != null && value is! num:
      return (null, '$action takes a number, not ${quoted(value)}');
  }
  return (args, null);
}

/// A live position comparable with others of the same type in the same tree.
abstract interface class ObservationPosition
    implements Comparable<ObservationPosition> {
  Object get tree;
}

/// Lets a renderer supply the current position of a mounted binding.
mixin ObservationPlacement {
  ObservationPosition? Function()? resolvePosition;
  ObservationPosition? currentPosition() => resolvePosition?.call();

  List<String> Function()? surroundingSections;
  List<String> currentSections() => surroundingSections?.call() ?? const [];

  String? Function()? surroundingRow;
  String? currentRow() => surroundingRow?.call();

  bool Function()? surroundingSecret;
  bool isInSecretScope() => surroundingSecret?.call() == true;

  bool Function()? surroundingHidden;
  bool isInHiddenScope() => surroundingHidden?.call() == true;
}

class ObservationRegistry {
  ObservationRegistry({this.confirmationTimeout = const Duration(minutes: 5)});

  final Duration? confirmationTimeout;
  int _sequence = 0;
  final _listeners = <void Function(ObservedChange, bool)>{};
  final _entries = <String, ObservedControl>{};
  final _paths = <String, Set<AgentRevealPath>>{};

  void Function() registerRevealPath(AgentRevealPath path) {
    final paths = _paths.putIfAbsent(path.target, () => {});
    if (!paths.add(path))
      throw StateError('Reveal path is already registered.');
    return () {
      if (!paths.remove(path)) return;
      if (paths.isEmpty) _paths.remove(path.target);
    };
  }

  /// The names of declared destinations that are currently unmounted.
  List<String> revealTargets({String query = ''}) {
    final search = foldText(query);
    return List.unmodifiable([
      for (final target in _paths.keys)
        if (_canReveal(target) && foldText(target).contains(search)) target,
    ]);
  }

  bool _canReveal(String ref) =>
      !_entries.containsKey(ref) &&
      !_entries.values.any((c) => c._matchesLabel(ref));

  List<ObservedControl> get controls {
    final ordered = _entries.values.toList();
    // Only reorder entries that share a rendered tree. Headless entries and
    // controls from other trees retain their registration slots.
    final groups =
        <(Type, Object), List<({int index, ObservationPosition position})>>{};
    for (final (index, control) in ordered.indexed) {
      final position = control._resolvePosition?.call();
      if (position != null) {
        final group = groups.putIfAbsent((
          position.runtimeType,
          position.tree,
        ), () => []);
        group.add((index: index, position: position));
      }
    }
    for (final group in groups.values) {
      if (group.length < 2) continue;
      final sorted = group.toList()
        ..sort((a, b) {
          final order = a.position.compareTo(b.position);
          return order == 0 ? a.index.compareTo(b.index) : order;
        });
      final controls = [for (final item in sorted) ordered[item.index]];
      for (final (i, item) in group.indexed) {
        ordered[item.index] = controls[i];
      }
    }
    return List.unmodifiable(ordered);
  }

  ObservedControl? lookup(String ref) => _entries[ref];

  ObservedControl attach(
    String component, {
    String? label,
    String? Function()? resolveLabel,
    String? Function()? resolvePlaceholder,
    String? Function()? resolveRow,
    ObservationPosition? Function()? resolvePosition,
    List<String> Function()? resolveSections,
    bool secret = false,
    bool Function()? resolveSecret,
    bool Function()? canReplaceSecretSelection,
    bool offLimits = false,
    bool Function()? hidden,
    String? confirm,
    Map<String, Object?> Function()? read,
    Map<String, AgentMethod> Function()? actions,
    Iterable<AgentItem> Function()? items,
    Iterable<AgentItem>? Function()? renderedItems,
    int? dataPreviewLimit,
    bool Function(String key, Object? expected, Object? value)? restore,
    bool Function()? inert,
  }) {
    if (dataPreviewLimit != null && dataPreviewLimit < 0)
      throw RangeError.value(dataPreviewLimit, 'dataPreviewLimit');
    final ref = 'c${++_sequence}';
    final control = ObservedControl._(
      this,
      ref,
      component,
      label,
      resolveLabel,
      resolvePlaceholder,
      resolveRow,
      resolvePosition,
      resolveSections,
      secret || component == 'password-input' || component == 'otp-input',
      resolveSecret,
      canReplaceSecretSelection,
      restore,
      offLimits,
      hidden,
      confirm,
      read,
      actions,
      items,
      renderedItems,
      dataPreviewLimit,
    ).._inert = inert;
    _entries[ref] = control;
    return control;
  }

  List<AgentComponent> snapshot({
    String query = '',
    String? component,
    int itemLimit = 20,
  }) => _find(
    text: query,
    component: component,
    itemLimit: itemLimit,
    matchItems: false,
  );

  /// Finds mounted controls and, within a control, pages through matching options.
  /// A scoped query returns up to 50 items by default, after skipping [from] matches.
  List<AgentComponent> query({
    String text = '',
    String? component,
    String? within,
    int? from,
    int? itemLimit,
  }) => _find(
    text: text,
    component: component,
    within: within,
    from: from,
    itemLimit: itemLimit,
    matchItems: true,
  );

  List<AgentComponent> _find({
    required String text,
    required bool matchItems,
    String? component,
    String? within,
    int? from,
    int? itemLimit,
  }) {
    if (itemLimit != null && itemLimit < 0)
      throw RangeError.value(itemLimit, 'itemLimit');
    if (from != null && (within == null || within.trim().isEmpty || from < 0)) {
      throw ArgumentError.value(
        from,
        'from',
        'Requires a named control and a nonnegative offset.',
      );
    }
    final term = _foldAgentText(text);
    final results = <AgentComponent>[];
    final withinExact =
        within != null &&
        controls.any(
          (c) => !c.hidden && c._matchesLabel(within, exactOnly: true),
        );
    for (final control in controls) {
      if (control.hidden || component != null && component != control.component)
        continue;
      if (within != null &&
          within != control.ref &&
          !control._matchesLabel(within, exactOnly: withinExact))
        continue;
      // A name matches on whole words, so "save" misses "Saved replies".
      final named =
          within != null ||
          term.isEmpty ||
          _agentWords(
            _foldAgentText(
              '${control._qualifiedControlLabel ?? ''} ${control.row ?? ''} ${control.component} ${control.ref}',
            ),
          ).contains(_agentWords(term));
      if (!named && !matchItems) continue;
      final searchOptions = within != null || !named;
      final page = control._itemPage(
        itemLimit: itemLimit ?? (searchOptions ? 50 : null),
        from: from ?? 0,
        itemQuery: searchOptions ? term : '',
        useData: searchOptions,
      );
      if (named || page.items.isNotEmpty || page.more > 0)
        results.add(control._snapshot(page: page));
    }
    return List.unmodifiable(results);
  }

  /// Executes in order and reports how many steps ran before a refusal.
  /// Resolution and availability are checked again after an asynchronous decision.
  ///
  /// Calls run one at a time, in the order they were made. While a step waits
  /// on [allow], like a confirm the person must answer, another call can't
  /// run, so an agent can't answer that confirm itself.
  Future<AgentResult> act(
    Iterable<AgentStep> steps, {
    FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow,
  }) {
    final list = steps.toList();
    final previous = _running;
    // With nothing running, the first step starts at once.
    final next = previous == null
        ? _act(list, allow: allow)
        : previous.then((_) => _act(list, allow: allow));
    late final Future<void> done;
    done = next.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(_running, done)) _running = null;
    });
    _running = done;
    return next;
  }

  Future<void>? _running;

  Future<AgentResult> _act(
    List<AgentStep> steps, {
    FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow,
  }) async {
    var completed = 0;
    for (final step in steps) {
      if (_paths[step.ref] case final paths? when _canReveal(step.ref)) {
        final reveal = paths.singleOrNull;
        if (reveal == null)
          return AgentResult(AgentStatus.ambiguous, completed);
        for (final disclosure in reveal.steps) {
          if (!paths.contains(reveal))
            return AgentResult(AgentStatus.unavailable, completed);
          final status = await _perform(
            disclosure,
            allow: allow,
            before: (_) => paths.contains(reveal),
          );
          if (status != AgentStatus.completed)
            return AgentResult(status, completed);
          await reveal.settled?.call();
        }
        if (!paths.contains(reveal))
          return AgentResult(AgentStatus.unavailable, completed);
      }
      _stepMessage = null;
      final status = await _perform(step, allow: allow);
      if (status != AgentStatus.completed)
        return AgentResult(status, completed, message: _stepMessage);
      completed++;
    }
    return AgentResult(AgentStatus.completed, completed);
  }

  List<ObservedControl> _candidates(String ref, [String? action]) {
    final direct = _entries[ref];
    if (direct != null) return direct.hidden ? [] : [direct];
    final near = [
      for (final control in _entries.values)
        if (!control.hidden && control._matchesLabel(ref)) control,
    ];
    if (near.length < 2 || action == null || action == 'expect') return near;
    // Of the ones a name reaches, like a group and the boxes in it, the one
    // that takes the action. An exact label alone never beats the others.
    final able = [
      for (final control in near)
        if (control._methods.containsKey(action)) control,
    ];
    return able.isEmpty ? near : able;
  }

  String? _stepMessage;

  Future<AgentStatus> _perform(
    AgentStep step, {
    FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow,
    bool Function(ObservedControl)? before,
  }) async {
    final candidates = _candidates(step.ref, step.action);
    if (candidates.isEmpty) return AgentStatus.unavailable;
    if (candidates.length != 1) return AgentStatus.ambiguous;
    final control = candidates.single;
    final expectation = step.action == 'expect';
    if (expectation) return control._expect(step.arguments);
    if (!control._methods.containsKey(step.action))
      return AgentStatus.unavailable;
    if (control._inert?.call() == true) {
      _stepMessage =
          '${control.label ?? control.component} (${control.ref}) is behind '
          'what is open. Finish that or close it first.';
      return AgentStatus.covered;
    }
    final (typed, problem) = _typedArguments(control.component, step);
    if (typed == null) {
      _stepMessage = problem;
      return AgentStatus.invalidArgument;
    }
    if (!identical(typed, step.arguments))
      step = AgentStep(step.ref, step.action, typed);
    if (control.component == 'command' &&
        step.action == 'run' &&
        control._items != null) {
      final run = control._commandRun(step);
      if (run == null) return AgentStatus.refused;
      step = run;
    }
    if (control.confirm != null && allow == null)
      return AgentStatus.confirmationRequired;
    if (allow != null) {
      final decision = allow(control._snapshot(), step);
      if (decision is Future<bool>) {
        final timeout = confirmationTimeout;
        try {
          if (!await (timeout == null ? decision : decision.timeout(timeout)))
            return AgentStatus.refused;
        } on TimeoutException {
          return AgentStatus.confirmationTimedOut;
        }
      } else if (!decision) {
        return AgentStatus.refused;
      }
      final live = _candidates(step.ref, step.action);
      if (live.length > 1) return AgentStatus.ambiguous;
      if (!identical(live.singleOrNull, control))
        return AgentStatus.unavailable;
    }
    final method = control._mounted ? control._methods[step.action] : null;
    if (method == null) return AgentStatus.unavailable;
    if (before?.call(control) == false) return AgentStatus.refused;
    final accepted = await withChangeSource(
      ChangeSource.agent,
      () => method(step.arguments),
    );
    return accepted ? AgentStatus.completed : AgentStatus.refused;
  }

  void Function() observe(
    void Function(ObservedChange) listener, {
    bool live = false,
    bool Function(ObservedChange)? within,
  }) {
    void hear(ObservedChange change, bool liveOnly) {
      if (liveOnly == live && (within?.call(change) ?? true)) listener(change);
    }

    _listeners.add(hear);
    return () => _listeners.remove(hear);
  }

  void _emit(ObservedChange change, bool live) {
    for (final listener in _listeners.toList()) {
      if (_listeners.contains(listener)) listener(change, live);
    }
  }
}

class ObservedControl {
  ObservedControl._(
    this._registry,
    this.ref,
    this.component,
    this._label,
    this._resolveLabel,
    this._resolvePlaceholder,
    this._resolveRow,
    this._resolvePosition,
    this._resolveSections,
    this._secret,
    this._resolveSecret,
    this._canReplaceSecretSelection,
    this._restore,
    this.offLimits,
    this._hidden,
    this.confirm,
    this._read,
    this._actions,
    this._items,
    this._renderedItems,
    this._dataPreviewLimit,
  );
  final ObservationRegistry _registry;
  final String ref, component;

  /// Whether an open modal popup covers the control, so a step can't reach it.
  bool Function()? _inert;
  final String? _label;
  final String? Function()? _resolveLabel, _resolvePlaceholder, _resolveRow;
  final ObservationPosition? Function()? _resolvePosition;
  final List<String> Function()? _resolveSections;
  List<String> get _sections => _resolveSections?.call() ?? const [];
  String? get _qualifiedControlLabel => _qualifiedLabel(label, _sections);

  String? get row {
    final resolve = _resolveRow;
    return resolve == null || secret ? null : resolve();
  }

  bool _matchesLabel(String target, {bool exactOnly = false}) {
    final name = label;
    if (name == target) return true;
    final needle = _foldAgentText(target);
    if (target.contains(' > ')) {
      final qualified = _qualifiedLabel(name, _sections);
      return qualified != null && _foldAgentText(qualified) == needle;
    }
    if (name != null && _foldAgentText(name) == needle) return true;
    if (exactOnly) return false;
    // Whole words of the label or row name it, so "name" finds "Display name"
    // but not "Username".
    final words = _agentWords(needle);
    return words.trim().isNotEmpty &&
        _agentWords(
          _foldAgentText('${name ?? ''} ${row ?? ''}'),
        ).contains(words);
  }

  String? get label {
    final resolveLabel = _resolveLabel;
    return resolveLabel == null ? _label : resolveLabel();
  }

  final bool _secret, offLimits;
  final bool Function()? _resolveSecret, _canReplaceSecretSelection;
  bool get secret => _secret || _resolveSecret?.call() == true;
  final bool Function()? _hidden;
  bool get hidden => offLimits || _hidden?.call() == true;
  final String? confirm;
  final Map<String, Object?> Function()? _read;
  final Map<String, AgentMethod> Function()? _actions;
  final Iterable<AgentItem> Function()? _items;
  final Iterable<AgentItem>? Function()? _renderedItems;
  final int? _dataPreviewLimit;
  Map<String, AgentMethod> get _methods {
    if (hidden) return const {};
    if (!secret) return _actions?.call() ?? const {};
    final guard = _canReplaceSecretSelection;
    if (guard == null ||
        (component != 'checkbox-group' && component != 'toggle-group')) {
      return const {};
    }
    final replace = _actions?.call()['setValue'];
    if (replace == null) return const {};
    return {'setValue': (args) => guard() ? replace(args) : false};
  }

  // Resolve the command before asking the app to approve it. A moving highlight
  // or a renamed item must never redirect an approved run.
  AgentStep? _commandRun(AgentStep step) {
    if (step.arguments.length > 1) return null;
    final input = step.arguments.firstOrNull;
    final target = input ?? _read?.call()['value'];
    if (target is! String) return null;
    final items = _items?.call() ?? const <AgentItem>[];
    final match = AgentItem.resolve(items, target);
    if (match == null ||
        match.disabled ||
        input == null && match.value != target) {
      return null;
    }
    return AgentStep(step.ref, step.action, [match.value]);
  }

  ({List<AgentItem> items, int more}) _itemPage({
    int? itemLimit,
    String itemQuery = '',
    int from = 0,
    bool useData = false,
  }) {
    if (secret) return (items: <AgentItem>[], more: 0);
    final rendered = useData ? null : _renderedItems?.call();
    final preview = !useData && rendered == null ? _dataPreviewLimit : null;
    final limit = preview != null && (itemLimit == null || preview < itemLimit)
        ? preview
        : itemLimit;
    final page = <AgentItem>[];
    var more = 0, skipped = 0;
    for (final item in rendered ?? _items?.call() ?? const <AgentItem>[]) {
      if (itemQuery.isNotEmpty &&
          !_foldAgentText(item.label).contains(itemQuery) &&
          !_foldAgentText(item.value).contains(itemQuery))
        continue;
      if (skipped < from) {
        skipped++;
      } else if (limit == null || page.length < limit) {
        page.add(item);
      } else {
        more++;
      }
    }
    final total = page.length + more;
    if (preview != null && total > preview)
      return (items: <AgentItem>[], more: total);
    return (items: page, more: more);
  }

  AgentComponent _snapshot({({List<AgentItem> items, int more})? page}) {
    final visible = page ?? _itemPage();
    final state = secret
        ? const {'value': '[redacted]'}
        : _read?.call() ?? const <String, Object?>{};
    final value = state['value'];
    final placeholder = !secret && (value == null || value == '')
        ? _resolvePlaceholder?.call()
        : null;
    return AgentComponent(
      ref,
      component,
      label,
      state,
      _methods.keys,
      confirm,
      placeholder: placeholder == null || placeholder.isEmpty
          ? null
          : placeholder,
      sections: _sections,
      row: row,
      items: visible.items,
      moreItems: visible.more,
    );
  }

  AgentStatus _expect(List<Object?> arguments) {
    if (secret) return AgentStatus.unavailable;
    if (arguments case [final String key, final expected]) {
      final state = _read?.call();
      if (state == null || !state.containsKey(key))
        return AgentStatus.unavailable;
      final value = state[key];
      if (sameObservedValue(value, expected)) return AgentStatus.completed;
      if (key == 'value' && expected is String) {
        // A single choice held as a one-entry list reads as that entry.
        final single = value is List && value.length == 1
            ? value.single
            : value;
        if (single == expected) return AgentStatus.completed;
        final items = _items?.call() ?? const [];
        if (items.any(
          (item) =>
              item.value == single &&
              foldText(item.label) == foldText(expected),
        ))
          return AgentStatus.completed;
      }
      return AgentStatus.refused;
    }
    return AgentStatus.unavailable;
  }

  final bool Function(String, Object?, Object?)? _restore;
  final _started = <String, Object?>{};
  bool _mounted = true;

  /// Emit intermediate edits with step=true and settle them with commit.
  void change(
    String key,
    Object? previous,
    Object? value,
    String reason, {
    bool step = false,
  }) {
    if (!_mounted || previous == value) return;
    final from = secret ? '[redacted]' : previous;
    final to = secret ? '[redacted]' : value;
    if (step) _started.putIfAbsent(key, () => from);
    final event = _event(key, from, to, reason);
    _registry._emit(event, true);
    if (!step && _mounted) {
      final first = _started.containsKey(key) ? _started.remove(key) : from;
      _registry._emit(_event(key, first, to, reason), false);
    }
  }

  void commit(String key, Object? value, String reason) {
    if (!_mounted || !_started.containsKey(key)) return;
    final first = _started.remove(key);
    _registry._emit(
      _event(key, first, secret ? '[redacted]' : value, reason),
      false,
    );
  }

  ObservedChange _event(
    String key,
    Object? previous,
    Object? value,
    String reason,
  ) => ObservedChange(
    ref: ref,
    component: component,
    label: label,
    key: key,
    previous: secret ? '[redacted]' : previous,
    value: secret ? '[redacted]' : value,
    reason: reason,
    source: currentChangeSource,
    redacted: secret,
  );
  void detach() {
    _mounted = false;
    _started.clear();
    _registry._entries.remove(ref);
  }
}

/// Records changes in one registry. Restoration uses the control's normal
/// setter, including its veto and controlled-state rules.
class SdkHistory with ControllerNotifications {
  SdkHistory(
    this.registry, {
    Set<String> keys = const {'value', 'checked', 'pressed'},
    bool coalesce = true,
    bool Function(ObservedChange)? within,
  }) {
    _stop = registry.observe(
      (event) {
        if (_restoring == (event.ref, event.key) &&
            event.source == ChangeSource.agent)
          return;
        if (_position < _entries.length)
          _entries.removeRange(_position, _entries.length);
        final previous = _entries.lastOrNull;
        if (coalesce &&
            previous != null &&
            !previous.reverted &&
            previous.redacted == event.redacted &&
            previous.ref == event.ref &&
            previous.key == event.key &&
            previous.source == event.source &&
            previous.reason == event.reason &&
            event.source != ChangeSource.programmatic &&
            !const {
              'item-press',
              'press',
              'imperative',
              'change',
            }.contains(event.reason)) {
          _entries[_entries.length - 1] = previous._copy(event.value);
        } else {
          _entries.add(event);
        }
        _position = _entries.length;
        notifyListeners();
      },
      within: (e) => keys.contains(e.key) && (within?.call(e) ?? true),
      live: !coalesce,
    );
  }
  final ObservationRegistry registry;
  final _entries = <ObservedChange>[];
  late final void Function() _stop;
  int _position = 0;
  bool _disposed = false;
  (String, String)? _restoring;
  int get position => _position;
  List<ObservedChange> get entries => List.unmodifiable(_entries);

  /// Stops at the first missing, redacted, changed or vetoed value.
  /// The cursor reflects exactly the successful steps.
  bool seek(int target) {
    if (target < 0 || target > _entries.length)
      throw RangeError.range(target, 0, _entries.length);
    if (_disposed || _restoring != null) return false;
    while (_position != target) {
      final undo = target < _position;
      final change = _entries[undo ? _position - 1 : _position];
      final next = _position + (undo ? -1 : 1);
      if (!change.reverted &&
          !_restore(
            change,
            _valueAt(change, _position),
            _valueAt(change, next),
          ))
        return false;
      _position = next;
      notifyListeners();
    }
    return true;
  }

  Object? _valueAt(ObservedChange key, int position, {ChangeSource? omit}) {
    for (var i = position - 1; i >= 0; i--) {
      final entry = _entries[i];
      if (entry.ref == key.ref &&
          entry.key == key.key &&
          !entry.reverted &&
          entry.source != omit)
        return entry.value;
    }
    return _entries
        .firstWhere((e) => e.ref == key.ref && e.key == key.key)
        .previous;
  }

  bool _restore(ObservedChange change, Object? expected, Object? next) {
    final control = registry.lookup(change.ref);
    if (change.redacted ||
        control == null ||
        control.secret ||
        control.hidden ||
        control._restore == null)
      return false;
    final before = _position;
    _restoring = (change.ref, change.key);
    try {
      return withChangeSource(
            ChangeSource.agent,
            () => control._restore(change.key, expected, next),
          ) &&
          before == _position &&
          !_disposed;
    } finally {
      _restoring = null;
    }
  }

  /// Removes this source's contribution per control and key. Other sources'
  /// later values survive. Refused or unavailable keys stay applied.
  List<ObservedChange> undoSource(ChangeSource source) {
    final keys = <(String, String), ObservedChange>{};
    for (final event in _entries.take(_position)) {
      if (!event.reverted && event.source == source)
        keys[(event.ref, event.key)] = event;
    }
    if (_disposed || _restoring != null) return List.unmodifiable(keys.values);
    final failed = <ObservedChange>[];
    for (final change in keys.values) {
      if (!_restore(
        change,
        _valueAt(change, _position),
        _valueAt(change, _position, omit: source),
      )) {
        failed.add(change);
        continue;
      }
      for (var i = 0; i < _position; i++) {
        final e = _entries[i];
        if (e.source == source &&
            e.ref == change.ref &&
            e.key == change.key &&
            !e.reverted)
          _entries[i] = e.asReverted();
      }
    }
    if (keys.length > failed.length) notifyListeners();
    return List.unmodifiable(failed);
  }

  void dispose() {
    _disposed = true;
    _stop();
  }
}

/// Exposes a renderer's native activation through the scoped agent registry.
class ButtonObservationBinding with ObservationPlacement {
  (ObservationRegistry, String?, bool, String?)? _identity;
  ObservedControl? _entry;
  late bool Function() _available;
  late FutureOr<bool> Function() _press;
  late Map<String, Object?> Function() _read;
  String? Function()? _resolveLabel, _resolveRow;
  List<String> Function()? _resolveSections;
  bool Function()? _hidden;

  void bind(
    ObservationRegistry? registry, {
    required String? label,
    String? Function()? resolveLabel,
    String? Function()? resolveRow,
    List<String> Function()? resolveSections,
    bool Function()? hidden,
    required bool Function() available,
    required FutureOr<bool> Function() press,
    required Map<String, Object?> Function() read,
    bool offLimits = false,
    String? confirm,
  }) {
    _available = available;
    _press = press;
    _read = read;
    _resolveLabel = resolveLabel;
    _resolveRow = resolveRow;
    _resolveSections = resolveSections;
    _hidden = hidden;
    if (registry == null ||
        (resolveLabel == null && (label == null || label.isEmpty))) {
      dispose();
      return;
    }
    final identity = (registry, label, offLimits, confirm);
    if (_identity == identity) return;
    dispose();
    _identity = identity;
    _entry = registry.attach(
      'button',
      label: label,
      resolveLabel: () {
        final resolveLabel = _resolveLabel;
        return resolveLabel == null ? label : resolveLabel();
      },
      resolvePosition: currentPosition,
      resolveRow: () => (_resolveRow ?? currentRow)(),
      resolveSections: () => _resolveSections?.call() ?? currentSections(),
      hidden: () => isInHiddenScope() || _hidden?.call() == true,
      resolveSecret: isInSecretScope,
      offLimits: offLimits,
      confirm: confirm,
      read: () => _read(),
      actions: () => _available()
          ? {'press': (arguments) => arguments.isEmpty ? _press() : false}
          : {},
    );
  }

  void dispose() {
    _entry?.detach();
    _entry = null;
    _identity = null;
  }
}

/// Exposes the mounted renderer's value through its ordinary controller.
/// List-valued getters may allocate a fresh immutable copy on every read.
class ValueObservationBinding<T> with ObservationPlacement {
  (
    ObservationRegistry,
    ControllerNotifications,
    String,
    String,
    String?,
    String?,
    bool,
    int?,
  )?
  _identity;
  ObservedControl? _entry;
  Map<String, AgentMethod> Function()? _extraActions;
  late T Function() _read;
  Object? Function(Object?)? _normalizeValue;
  Iterable<AgentItem> Function()? _items;
  Iterable<AgentItem>? Function()? _renderedItems;
  String? Function()? _resolveLabel, _resolvePlaceholder, _resolveRow;
  List<String> Function()? _resolveSections;
  late bool Function(T) _write;
  late bool Function() _locked;
  bool Function()? _resolveSecret, _canReplaceSecretSelection;
  late T _previous;

  void bind(
    ObservationRegistry? registry,
    ControllerNotifications controller, {
    required String component,
    required String key,
    String? action,
    required T Function() read,
    required bool Function(T) write,
    required bool Function() locked,
    bool Function()? resolveSecret,
    bool Function()? canReplaceSecretSelection,
    Object? Function(Object?)? normalizeValue,
    String? label,
    String? Function()? resolveLabel,
    String? Function()? resolvePlaceholder,
    String? Function()? resolveRow,
    List<String> Function()? resolveSections,
    Map<String, AgentMethod> Function()? extraActions,
    Iterable<AgentItem> Function()? items,
    Iterable<AgentItem>? Function()? renderedItems,
    int? dataPreviewLimit,
  }) {
    _renderedItems = renderedItems;
    _extraActions = extraActions;
    _items = items;
    _resolveLabel = resolveLabel;
    _resolvePlaceholder = resolvePlaceholder;
    _resolveRow = resolveRow;
    _resolveSections = resolveSections;
    _read = read;
    _normalizeValue = normalizeValue;
    _write = write;
    _locked = locked;
    _resolveSecret = resolveSecret;
    _canReplaceSecretSelection = canReplaceSecretSelection;
    if (registry == null) {
      dispose();
      return;
    }
    final identity = (
      registry,
      controller,
      component,
      key,
      label,
      action,
      canReplaceSecretSelection != null,
      dataPreviewLimit,
    );
    if (identity == _identity) return;
    dispose();
    _identity = identity;
    _previous = read();
    bool set(Object? value, {bool restoring = false}) {
      if (_locked()) return false;
      if (_normalizeValue case final normalize?) {
        try {
          final normalized = normalize(value);
          // History holds committed values. A label that now identifies another
          // choice must never substitute for the recorded value during undo.
          if (restoring && !sameObservedValue(value, normalized)) return false;
          value = normalized;
        } on FormatException {
          return false;
        }
      }
      // JSON arrays arrive with a dynamic element type. Validate all elements
      // before invoking a setter so malformed input cannot partially mutate it.
      if (value is String && value is! T && _read() is List<String>) {
        value = [value];
      }
      if (value is List && value is! T) {
        final current = _read();
        if (current is List<String> && value.every((v) => v is String)) {
          value = List<String>.from(value);
        } else if (current is List<double> &&
            value.every((v) => v is num && v.isFinite)) {
          value = <double>[for (final n in value) (n as num).toDouble()];
        }
      }
      if (value is! T) return false;
      try {
        return sameObservedValue(_read(), value) ||
            _write(value) && sameObservedValue(_read(), value);
      } on ArgumentError {
        return false;
      }
    }

    _entry = registry.attach(
      component,
      label: label,
      resolveLabel: () {
        final resolve = _resolveLabel;
        return resolve == null ? label : resolve();
      },
      resolveSections: () => _resolveSections?.call() ?? currentSections(),
      resolvePlaceholder: () => _resolvePlaceholder?.call(),
      resolvePosition: currentPosition,
      resolveRow: () => (_resolveRow ?? currentRow)(),
      resolveSecret: () => isInSecretScope() || _resolveSecret?.call() == true,
      hidden: isInHiddenScope,
      canReplaceSecretSelection: canReplaceSecretSelection == null
          ? null
          : () => _canReplaceSecretSelection?.call() == true,
      read: () => {key: _read()},
      items: () => _items?.call() ?? const [],
      renderedItems: () => _renderedItems?.call(),
      dataPreviewLimit: dataPreviewLimit,
      actions: () => _locked()
          ? {}
          : {
              if (action != null)
                action: (args) => args.length == 1 && set(args.first),
              ...?_extraActions?.call(),
            },
      restore: (field, expected, value) =>
          field == key &&
          sameObservedValue(_read(), expected) &&
          set(value, restoring: true),
    );
    controller.addListener(_changed);
  }

  void _changed() {
    final value = _read(), before = _previous;
    if (sameObservedValue(value, before)) return;
    _previous = value;
    _entry?.change(_identity!.$4, before, value, 'change');
  }

  void dispose() {
    _identity?.$2.removeListener(_changed);
    _identity = null;
    _entry?.detach();
    _entry = null;
  }
}

/// Describes a recorded edit without reading a value from its live control.
String describeEntry(ObservedChange change) {
  String show(Object? value) {
    if (value is List)
      return value.isEmpty ? 'none' : value.map(show).join(', ');
    if (value is Map)
      return '{${value.entries.map((e) => '${e.key}: ${show(e.value)}').join(', ')}}';
    if (value is double && value.isFinite && value.abs() < 1e14) {
      final rounded = (value * 100).round() / 100;
      return rounded == rounded.truncateToDouble()
          ? rounded.toStringAsFixed(0)
          : rounded.toString();
    }
    return value.toString();
  }

  final author = change.source == ChangeSource.agent ? 'Agent' : 'You';
  final value = change.redacted ? '[redacted]' : show(change.value);
  return '$author set ${change.label ?? change.component} to $value';
}

/// A reversible preview of one value on a mounted control.
class StagedChange {
  const StagedChange(this.ref, this.value, {this.key = 'value'});

  final String ref, key;
  final Object? value;
}

class AppliedStageChange {
  const AppliedStageChange._(this.ref, this.key, this.previous, this.value);
  final String ref, key;
  final Object? previous, value;
}

class StagedChanges {
  StagedChanges._(Iterable<AppliedStageChange> applied, this._restore)
    : applied = List.unmodifiable(applied);

  final List<AppliedStageChange> applied;
  final Future<bool> Function(AppliedStageChange) _restore;
  bool _reverted = false;

  /// Restores successful steps in reverse order. A removed or vetoing control
  /// is returned to the caller as a failed restoration.
  Future<List<AppliedStageChange>> revert() async {
    if (_reverted) return const [];
    _reverted = true;
    final failed = <AppliedStageChange>[];
    for (final change in applied.reversed) {
      if (!await _restore(change)) failed.add(change);
    }
    return List.unmodifiable(failed);
  }
}

String _setter(String key) => 'set${key[0].toUpperCase()}${key.substring(1)}';

/// Previews values using the same actions and confirmation as a normal edit.
Future<StagedChanges> stageChanges(
  ObservationRegistry registry,
  Iterable<StagedChange> changes, {
  FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow,
}) async {
  final applied = <AppliedStageChange>[];
  for (final change in changes) {
    final key = change.key;
    if (key.isEmpty) continue;
    final control = registry._candidates(change.ref).singleOrNull;
    if (control == null || control.secret) continue;
    final step = AgentStep(control.ref, _setter(key), [change.value]);
    Object? previous;
    final status = await registry._perform(
      step,
      allow: allow,
      before: (current) {
        if (current.secret) return false;
        final state = current._read?.call();
        if (state == null || !state.containsKey(key)) return false;
        previous = state[key];
        return true;
      },
    );
    if (status != AgentStatus.completed) continue;
    final state = control._mounted && !control.secret
        ? control._read?.call()
        : null;
    if (state == null || !state.containsKey(key)) continue;
    applied.add(AppliedStageChange._(control.ref, key, previous, state[key]));
  }
  return StagedChanges._(applied, (change) async {
    final key = change.key;
    return await registry._perform(
          AgentStep(change.ref, _setter(key), [change.previous]),
          allow: allow,
          before: (control) {
            if (control.secret) return false;
            final state = control._read?.call();
            return state != null &&
                state.containsKey(key) &&
                sameObservedValue(state[key], change.value);
          },
        ) ==
        AgentStatus.completed;
  });
}
