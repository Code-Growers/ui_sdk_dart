import 'observed_value.dart';
import 'dart:async';
import 'change_source.dart';
export 'change_source.dart'
    show
        ChangeSource,
        currentChangeSource,
        withChangeSource,
        withSource,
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
  }) : _madeOn = null;
  const ObservedChange._(
    this.ref,
    this.component,
    this.label,
    this.key,
    this.previous,
    this.value,
    this.reason,
    this.source,
    this._madeOn, {
    required this.redacted,
    this.reverted = false,
  });
  final String ref, component, key, reason;
  final String? label;
  final Object? previous, value;
  final ChangeSource source;
  final bool redacted, reverted;

  /// What it was made on, which its [ref] alone doesn't say: a name can pass to
  /// another control. Null when the control only turned to another record.
  final _Subject? _madeOn;
  ObservedChange asReverted() => _copy(value, reverted: true);
  ObservedChange _copy(Object? next, {bool reverted = false}) =>
      ObservedChange._(
        ref,
        component,
        label,
        key,
        previous,
        next,
        reason,
        source,
        _madeOn,
        redacted: redacted,
        reverted: reverted,
      );

  /// Whether [other] changed the same value of the same control.
  bool _alike(ObservedChange other) =>
      key == other.key && _madeOn!.same(other._madeOn!);
}

/// A control as a change knows it: by what holds its value, like its
/// controller, or by its name in the record the app says it shows.
class _Subject {
  const _Subject(this.component, this.ref, this.holder, this.record);
  final String component, ref;
  final Object holder;
  final Object? record;

  bool same(_Subject other) =>
      component == other.component &&
      record == other.record &&
      (identical(holder, other.holder) || record != null && ref == other.ref);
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
    if (target.trim().isEmpty || this.steps.isEmpty) {
      throw ArgumentError(
        'A reveal path needs a target and at least one step.',
      );
    }
  }

  final String target;
  final List<AgentStep> steps;

  /// Waits for the renderer to mount newly visible controls after each step.
  final FutureOr<void> Function()? settled;
}

/// Maximum number of data-only choices shown inline in the upstream page snapshot.
const agentDataPreviewLimit = 10;

class AgentItem {
  const AgentItem(
    this.value,
    this.label, {
    this.disabled = false,
    this.confirm,
    this.suggestion = false,
  });
  final String value, label;
  final bool disabled;

  /// What a person must approve before an agent picks this item, like a tab
  /// inside `data-agent-confirm`. An agent never opens it to look behind it.
  final String? confirm;

  /// Whether it's a suggestion its list shows only for an empty query, like a
  /// combobox's `emptyItems`. One the open list doesn't show can't be chosen,
  /// since a person couldn't, and its marks can't be read.
  final bool suggestion;

  AgentItem _withConfirm(String? confirm) => AgentItem(
    value,
    label,
    disabled: disabled,
    confirm: confirm,
    suggestion: suggestion,
  );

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

/// A button inside a component, like an open popover's Remove or a dialog's
/// Delete, which a `press` step names by its text.
class AgentButton {
  const AgentButton(
    this.text, {
    this.press,
    this.disabled = false,
    this.confirm,
    this.key,
  });
  final String text;

  /// Tells it from another button with the same text, like its element or the
  /// toast it's in. A press that waited for a person only presses the button
  /// they approved.
  final Object? key;

  /// What clicking it does.
  final FutureOr<void> Function()? press;

  /// A disabled or `aria-disabled` button, which a press refuses.
  final bool disabled;

  /// What a person must approve before an agent presses it, like a button
  /// inside `data-agent-confirm`.
  final String? confirm;
}

/// A piece of text a component shows, like a paragraph of an open popover.
/// [secret] text, like what a private field or region inside it says, is
/// never read to an agent.
class AgentText {
  const AgentText(this.text, {this.secret = false});
  final String text;
  final bool secret;
}

/// A change a step made, as the component's change callback saw it.
class AgentChange {
  const AgentChange(this.component, this.label, this.key, this.value);
  final String component;
  final String? label;
  final String key;
  final Object? value;
}

/// What one step of an `act` did.
class AgentStepReport {
  AgentStepReport(
    this.step,
    this.ref, {
    this.result,
    this.warning,
    Iterable<AgentChange> changes = const [],
    Iterable<String> gone = const [],
  }) : changes = List.unmodifiable(changes),
       gone = List.unmodifiable(gone);
  final int step;

  /// The component the step acted on.
  final String ref;

  /// What it says it did, like `Pressed "Remove".`, when there's more to it
  /// than its changes.
  final Object? result;

  /// An ambiguity resolved by preferring an item's exact value.
  final String? warning;
  final List<AgentChange> changes;

  /// The components that left the page with it, by ref and name, ten at
  /// most and then how many more.
  final List<String> gone;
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
    this.offPage = false,
    Iterable<String> closed = const [],
    this.note,
    this.more = 0,
    this.use,
    Iterable<String> text = const [],
    Iterable<String> buttons = const [],
  }) : sections = List.unmodifiable(sections),
       items = List.unmodifiable(items),
       state = Map.unmodifiable(state),
       actions = List.unmodifiable(actions),
       closed = List.unmodifiable(closed),
       text = List.unmodifiable(text),
       buttons = List.unmodifiable(buttons);

  /// The tool that finds what a "more" entry left out: "query".
  final String? use;

  /// Text it shows, like an open popover's own text beside its buttons.
  final List<String> text;

  /// The buttons inside it a press names, like an open popover's.
  final List<String> buttons;
  final String ref, component;
  final String? label, confirm, placeholder, row;
  final Map<String, Object?> state;
  final List<String> actions, sections;

  /// A label qualified by the named sections containing the control.
  String? get qualifiedLabel => _qualifiedLabel(label, sections);
  final List<AgentItem> items;
  final int moreItems;

  /// True for a component read behind a closed place, which isn't on the
  /// page now. [sections] then says where it is.
  final bool offPage;

  /// The last entry of a snapshot on a page with closed places, whose ref and
  /// component are "closed": the names of those places.
  final List<String> closed;

  /// What the "closed" entry tells an agent.
  final String? note;

  /// The last entry of a listing cut short, whose ref and component are
  /// "more": how many were left out.
  final int more;

  bool get _listable =>
      label?.trim().isNotEmpty == true ||
      state.isNotEmpty ||
      actions.isNotEmpty ||
      confirm != null ||
      placeholder != null ||
      items.isNotEmpty ||
      moreItems > 0 ||
      text.isNotEmpty ||
      buttons.isNotEmpty;

  AgentComponent _offPage(List<String> sections) => AgentComponent(
    ref,
    component,
    label,
    state,
    actions,
    confirm,
    placeholder: placeholder,
    row: row,
    items: items,
    moreItems: moreItems,
    sections: sections,
    offPage: true,
  );

  AgentComponent _withNote(String note) => AgentComponent(
    ref,
    component,
    label,
    state,
    actions,
    confirm,
    placeholder: placeholder,
    row: row,
    items: items,
    moreItems: moreItems,
    sections: sections,
    note: note,
    text: text,
    buttons: buttons,
  );

  AgentComponent _withConfirm(String? confirm) => AgentComponent(
    ref,
    component,
    label,
    state,
    actions,
    confirm,
    placeholder: placeholder,
    row: row,
    items: items,
    moreItems: moreItems,
    sections: sections,
    text: text,
    buttons: buttons,
  );
}

/// A closed place a component holds, which an agent can open to look behind:
/// another tab, a closed accordion section, another page or a closed
/// collapsible.
class AgentPlace {
  const AgentPlace(
    this.value, {
    this.label,
    this.swaps = false,
    this.paged = false,
    this.confirm,
  });

  /// What the component's [AgentPlaces.open] takes, like a tab's value.
  final Object? value;

  /// The place's name. Null names it after its component, like a collapsible.
  final String? label;

  /// Whether opening it closes the place the page shows now, like another
  /// tab or page. Places that don't swap are looked behind first.
  final bool swaps;

  /// Whether it's another page of a list, which holds more of the same.
  final bool paged;

  /// What a person must approve before it opens. An agent never opens it to
  /// look; a step that names it needs a person.
  final String? confirm;
}

/// How an agent opens a component's closed places, reads what they hold and
/// puts the component back, without a DOM. A component returns null while it
/// is disabled.
class AgentPlaces {
  AgentPlaces({
    required this.action,
    required Iterable<AgentPlace> closed,
    required this.read,
    required this.open,
    required this.restore,
  }) : closed = List.unmodifiable(closed);

  /// The places a component shows one or some of at a time: a tab list's
  /// other tabs or an accordion's closed sections. [read] returns the
  /// selected value, or the list of open values.
  factory AgentPlaces.choices({
    String action = 'setValue',
    required Iterable<AgentItem> items,
    required Object? Function() read,
    required bool Function(String value) open,
    required bool Function(Object? saved) restore,
  }) {
    final now = read();
    final held = now is Iterable ? now.toSet() : {now};
    return AgentPlaces(
      action: action,
      closed: [
        for (final item in items)
          if (!item.disabled && !held.contains(item.value))
            AgentPlace(
              item.value,
              label: item.label,
              swaps: now is! Iterable,
              confirm: item.confirm,
            ),
      ],
      read: read,
      open: (value) => value is String && open(value),
      restore: restore,
    );
  }

  /// A collapsible's one place, while it's closed.
  factory AgentPlaces.disclosure({
    required bool Function() isOpen,
    required bool Function(bool open) setOpen,
  }) => AgentPlaces(
    action: 'setOpen',
    closed: [if (!isOpen()) const AgentPlace(true)],
    read: isOpen,
    open: (_) => setOpen(true),
    restore: (saved) => saved is bool && setOpen(saved),
  );

  /// A pagination's other pages.
  factory AgentPlaces.pages({
    required int page,
    required int pageCount,
    required int Function() read,
    required bool Function(int page) setPage,
  }) => AgentPlaces(
    action: 'setPage',
    closed: [
      for (var at = 1; at <= pageCount; at++)
        if (at != page)
          AgentPlace(at, label: 'page $at', swaps: true, paged: true),
    ],
    read: read,
    open: (value) => value is int && setPage(value),
    restore: (saved) => saved is int && setPage(saved),
  );

  /// The action an agent's `allow` sees for a look, like setValue or setPage.
  final String action;
  final List<AgentPlace> closed;

  /// What is open now, to put back after a look.
  final Object? Function() read;
  final bool Function(Object? value) open;
  final bool Function(Object? saved) restore;
}

/// What a query that read behind closed places found, or why it couldn't.
class AgentQueryResult {
  AgentQueryResult(Iterable<AgentComponent> components, {this.error})
    : components = List.unmodifiable(components);
  final List<AgentComponent> components;
  final String? error;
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

  /// The call's `cancel` completed: a step waiting on `allow` stopped, or the
  /// call never ran. Later steps didn't run.
  cancelled,
}

class AgentResult {
  const AgentResult(
    this.status,
    this.completed, {
    this.message,
    this.appeared = const [],
    this.gone = const [],
    this.steps = const [],
    this.values = const {},
  });
  final AgentStatus status;
  final int completed;

  /// Whether every step ran.
  bool get ok => status == AgentStatus.completed;

  /// What each step that ran did, like the changes it made.
  final List<AgentStepReport> steps;

  /// Each field's value after the call, by `"<ref> <label>"`, on the page or
  /// remembered, so an agent checks its work without a snapshot. A long page
  /// keeps the fields the steps touched or changed, then others up to 100,
  /// and says how many more under "more".
  final Map<String, Object?> values;

  /// What went wrong, like a name the page doesn't have, with what it has.
  final String? message;

  /// What came onto the page with a closed place a step opened to reach its
  /// component, like the other fields on the tab it selected.
  final List<AgentComponent> appeared;

  /// What left the page then, with the state it had.
  final List<AgentComponent> gone;
}

/// Reads a `set<Key>` step's value as the kind its option takes: text with a
/// number in it for a number option. Returns the arguments to use, or a
/// message when the value isn't of that kind.
(List<Object?>?, String?) _typedArguments(String component, AgentStep step) {
  final action = step.action, args = step.arguments;
  if (!action.startsWith('set') || action.length < 4 || args.length != 1) {
    return (args, null);
  }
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
      if (number == null) {
        return (null, '$action takes a number, not ${quoted(value)}');
      }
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

/// The items whose marks a page could read, with those marks, and the values
/// of the ones it couldn't. A step on an unread one needs a person.
typedef AgentItemMarks = ({Iterable<AgentItem> items, Set<String> unread});

/// Lets a renderer supply the current position of a mounted binding.
mixin ObservationPlacement {
  ObservationPosition? Function()? resolvePosition;
  ObservationPosition? currentPosition() => resolvePosition?.call();

  List<String> Function()? surroundingSections;
  List<String> currentSections() => surroundingSections?.call() ?? const [];

  String? Function()? surroundingRow;
  String? currentRow() => surroundingRow?.call();

  /// Identifies the row around a control, like its element, so two controls
  /// on one row count as one row of a closed place.
  Object? Function()? surroundingRowKey;
  Object? currentRowKey() => surroundingRowKey?.call();

  bool Function()? surroundingSecret;
  bool isInSecretScope() => surroundingSecret?.call() == true;

  /// What a person must approve before an agent acts on anything in the region
  /// around the component, like `data-agent-confirm`. Read for every step.
  String? Function()? surroundingConfirm;

  bool Function()? surroundingHidden;
  bool isInHiddenScope() => surroundingHidden?.call() == true;

  /// Whether the region around the component is marked off limits for agents,
  /// like `data-agent-hidden`. One that only doesn't show now isn't: what it
  /// held is remembered when it leaves the page.
  bool Function()? surroundingOffLimits;
  bool isInOffLimitsScope() => surroundingOffLimits?.call() == true;

  /// Whether the renderer still has the component on the page. Once it hasn't,
  /// its own marks can't be read any more.
  bool Function()? isPlaced;

  /// How private the component's last control was while it held its value, so
  /// the next one it attaches knows.
  ({bool secret, bool offLimits})? _held;

  /// Whether an open modal covers the component, like the page behind a
  /// modal dialog, so it takes nothing from a person or an agent.
  bool Function()? surroundingInert;

  /// Whether a modal popup opened and doesn't cover the page yet, so
  /// [surroundingInert] can't tell. A step waits until it does.
  bool Function()? surroundingOpening;

  /// Whether a disabled region around the component keeps a person from using
  /// it, like a disabled field set. It then takes nothing from an agent
  /// either. A popup goes by its trigger instead.
  bool Function()? surroundingDisabled;

  /// Identifies the record the component shows, like a user's id. An undo
  /// restores a change only while its control shows the same one.
  Object? Function()? surroundingRecord;

  /// The buttons rendered inside the component, like an open popover's Remove,
  /// a toolbar's or a collapsible's trigger. A press names one by its text.
  Iterable<AgentButton> Function()? renderedButtons;

  /// The text the component shows, like an open popover's paragraphs.
  Iterable<AgentText> Function()? renderedText;

  /// The items the component's page renders now, with the marks on them,
  /// like an option inside `data-agent-confirm`, or null when it renders
  /// none of its own.
  Iterable<AgentItem>? Function()? renderedItemMarks;

  /// Reads the marks in the markup of the items a step changes, by value,
  /// before a person is asked about it. The page may render none of them
  /// now, like the options of a closed list or the rows of a collapsed branch.
  Future<AgentItemMarks> Function(Set<String> values)? readItemMarks;

  /// Whether reading those marks shows items the page doesn't, like by opening
  /// a closed list for a moment. A mark that is already known is then asked
  /// about first.
  bool Function(Set<String> values)? readingShowsItems;

  /// Completes once its owner handed over what just changed. Null, or a null
  /// future, when nothing is due.
  Future<void>? Function()? rendered;

  /// What the component's error parts say, like a field's.
  Iterable<String> Function()? renderedErrors;

  /// Identifies the button the component is, like a Button's element, so a
  /// popup that this button opens counts as one button with it.
  Object? Function()? ownButton;

  /// Identifies the one trigger that opens the component, like a dialog's.
  Object? Function()? trigger;
}

class ObservationRegistry {
  ObservationRegistry({
    this.confirmationTimeout = const Duration(minutes: 5),
    this.settle,
    this.placePatience = const Duration(seconds: 1),
  });

  final Duration? confirmationTimeout;

  /// Waits for the renderer to show what a look behind a closed place opened
  /// or put back. When null, a microtask: a renderer that builds later, like
  /// Jaspr or Flutter, should pass one that waits for its next frame.
  final FutureOr<void> Function()? settle;

  /// How long a look waits for a place that a parent opens a moment later,
  /// like controlled tabs, before it counts as refused.
  final Duration placePatience;
  int _sequence = 0;
  final _listeners = <void Function(ObservedChange, bool)>{};
  final _entries = <String, ObservedControl>{};
  final _paths = <String, Set<AgentRevealPath>>{};

  /// Refs of components that left, by what named them, for the same
  /// components when they come back, like a tab's fields. Components that
  /// leave together, with none attached between them, like twins with one
  /// label, queue in the order they left. The most recent [_retiredLimit].
  final _retired = <Object, ({int at, List<String> refs})>{};
  static const _retiredLimit = 500;

  /// What the components that left the page showed, the most recent 50.
  final _left = <String, ({AgentComponent component, int? listed})>{};

  /// The refs an `act` call has had on the page, which its values may list.
  Set<ObservedControl>? _shownInCall;

  void Function() registerRevealPath(AgentRevealPath path) {
    final paths = _paths.putIfAbsent(path.target, () => {});
    if (!paths.add(path)) {
      throw StateError('Reveal path is already registered.');
    }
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
    // A component that came back takes its old ref, not its old place.
    final ordered = _entries.values.toList()
      ..sort((a, b) => a._order.compareTo(b._order));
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

    /// Whether the control is off limits now, by a mark that can come and go.
    /// Unlike a [hidden] one, nothing it showed is kept.
    bool Function()? resolveOffLimits,
    bool Function()? hidden,
    String? confirm,
    Map<String, Object?> Function()? read,
    Map<String, AgentMethod> Function()? actions,
    Iterable<AgentItem> Function()? items,
    Iterable<AgentItem>? Function()? renderedItems,
    int? dataPreviewLimit,
    bool Function(String key, Object? expected, Object? value)? restore,
    bool Function()? inert,
    AgentPlaces? Function()? places,
    Object? Function()? resolveRowKey,
    ObservationPlacement? placement,
    Iterable<AgentButton> Function()? buttons,
    Iterable<AgentText> Function()? text,
    Iterable<String> Function()? errors,
    Object? Function()? ownButton,
    Object? Function()? trigger,
    void Function()? commit,
    Map<String, Object? Function()> Function()? reads,
    AgentRefusalReason? explainRefusal,

    /// More that every step on the control needs approved, like the mark of
    /// the group it belongs to. Read for every step.
    String? Function()? resolveConfirm,

    /// What a step needs approved for what else it changes, like the other
    /// members of a group.
    AgentStepConfirms? stepConfirms,

    /// The items a step changes beside those it names, by value.
    AgentStepItems? stepItems,

    /// Whether the control refuses what a step names, before anyone is asked.
    bool Function(AgentStep step)? refuses,

    /// Why the control takes nothing from an agent now, like "its trigger is
    /// disabled", or null while it does. An open popup still takes steps.
    String? Function()? unavailable,

    /// Whether the control is disabled or read-only now, so [actions] has none.
    bool Function()? locked,

    /// Why an agent can't take a step that the app's own call still can, like
    /// closing a dialog that a person can't dismiss. Null lets the step.
    AgentRefusalReason? limits,

    /// Whether the component takes the step now. A closed menu isn't opened
    /// for one it would refuse, like one that names no entry.
    bool Function(AgentStep step)? takes,

    /// What holds the control's value, like its controller. A change is undone
    /// only on the control it was made on: one with the same holder, or with
    /// the same name in the same record.
    Object? Function()? resolveHolder,

    /// Identifies the record the control shows, like a user's id. Without it,
    /// the one of [placement] counts.
    Object? Function()? resolveRecord,
  }) {
    if (dataPreviewLimit != null && dataPreviewLimit < 0) {
      throw RangeError.value(dataPreviewLimit, 'dataPreviewLimit');
    }
    final ref = 'c${++_sequence}';
    final control =
        ObservedControl._(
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
            renderedItems ?? () => placement?.renderedItemMarks?.call(),
            dataPreviewLimit,
          )
          .._inert =
              (inert ?? () => placement?.surroundingInert?.call() == true)
          .._placement = placement
          .._resolveOffLimits =
              (resolveOffLimits ??
              () => placement?.isInOffLimitsScope() == true)
          .._places = places
          .._resolveRowKey = resolveRowKey
          .._order = _sequence
          .._buttons = (buttons ?? () => placement?.renderedButtons?.call())
          .._text = (text ?? () => placement?.renderedText?.call())
          .._errors = (errors ?? () => placement?.renderedErrors?.call())
          .._ownButton = (ownButton ?? () => placement?.ownButton?.call())
          .._trigger = (trigger ?? () => placement?.trigger?.call())
          .._commit = commit
          .._readers = reads
          .._refusalReason = explainRefusal
          .._surroundingConfirm = (() => placement?.surroundingConfirm?.call())
          .._readItemMarks = (() => placement?.readItemMarks)
          .._resolveConfirm = resolveConfirm
          .._stepConfirms = stepConfirms
          .._stepItems = stepItems
          .._unavailable = unavailable
          .._locked = locked
          .._limits = limits
          .._takes = takes
          .._resolveHolder = resolveHolder
          .._resolveRecord =
              (resolveRecord ?? () => placement?.surroundingRecord?.call())
          .._refuses = refuses;
    if (placement?._held case final held?) control._held = held;
    control
      ..noteHeld()
      ..noteRecord();
    // A renderer has the marks around it once it's on the page.
    scheduleMicrotask(() {
      if (!control._mounted) return;
      control
        ..noteHeld()
        ..noteRecord();
    });
    _entries[ref] = control;
    return control;
  }

  /// The most components one snapshot lists before a "more" entry.
  static const _limit = 100;

  /// The components on the page now, in page order. Each one keeps what names
  /// it, and the first time it shows takes back the ref it had before it left
  /// the page, when one with the same name, row and sections did.
  List<ObservedControl> _scan() => _inPass(_scanPage);

  static Object? _pass;

  /// Identifies the pass over the page in progress, or null between passes.
  /// Nothing on the page changes during one, so a renderer can keep what it
  /// read for one component for the others.
  static Object? get pass => _pass;

  static T _inPass<T>(T Function() read) {
    if (_pass != null) return read();
    _pass = Object();
    try {
      return read();
    } finally {
      _pass = null;
    }
  }

  List<ObservedControl> _scanPage() {
    final found = <ObservedControl>[];
    for (final control in controls) {
      if (!control.hidden) {
        found.add(control);
      } else {
        control.noteHeld();
        if (control._isOffLimits) control._forget();
      }
    }
    for (final (index, control) in found.indexed) {
      _remember(control);
      control._listed = index;
      _shownInCall?.add(control);
    }
    return found;
  }

  void _remember(ObservedControl control) {
    final label = control.label, row = control.row;
    final sections = control._sections;
    final secret = control.secret;
    control
      .._seenLabel = label
      .._seenRow = row
      .._seenSections = sections
      .._seenSecret = secret
      .._held = (secret: secret, offLimits: false)
      .._shown = true
      // A private value isn't read, and isn't kept once it leaves.
      .._seen = secret ? null : control._read?.call();
    control.noteRecord();
    _left.remove(control.ref);
    final first = control._key == null;
    final key = control._key = (
      '${control.component}|$label|$row|${sections.join('>')}',
      control._record,
    );
    if (!first) return;
    final queue = _retired[key];
    if (queue == null) return;
    final ref = queue.refs.removeAt(0);
    if (queue.refs.isEmpty) _retired.remove(key);
    _left.remove(ref);
    if (_entries.containsKey(ref)) return;
    _entries.remove(control.ref);
    control._ref = ref;
    _entries[ref] = control;
  }

  /// Keeps the ref of a component that leaves, and what it showed, unless an
  /// agent may not see that any more.
  void _retire(ObservedControl control) {
    final key = control._key;
    if (key == null ||
        !control._shown ||
        control._seenSecret ||
        control.offLimits) {
      return;
    }
    final queued = _retired[key];
    if (queued != null && queued.at == _sequence) {
      queued.refs.add(control.ref);
    } else {
      // Removed first, so the name moves to the newest end.
      _retired.remove(key);
      _retired[key] = (at: _sequence, refs: [control.ref]);
      if (_retired.length > _retiredLimit) _retired.remove(_retired.keys.first);
    }
    // Values and checks are worth keeping. A closed menu's `open: false` isn't.
    final seen = control._seen;
    if (seen == null || control._leavesPrivate) return;
    final state = {
      for (final MapEntry(:key, :value) in seen.entries)
        if (key != 'open' && (key == 'value' || value != '')) key: value,
    };
    if (state.isEmpty) return;
    _left.remove(control.ref);
    _left[control.ref] = (
      component: AgentComponent(
        control.ref,
        control.component,
        control._seenLabel,
        state,
        const [],
        null,
        row: control._seenRow,
        sections: control._seenSections,
        offPage: true,
      ),
      listed: control._listed,
    );
    if (_left.length > 50) _left.remove(_left.keys.first);
  }

  /// The components that left the page, in the order they were listed.
  List<AgentComponent> _leftPage() {
    int number(String ref) => int.tryParse(ref.substring(1)) ?? 0;
    final left = _left.values.toList()
      ..sort((a, b) {
        final at = (a.listed ?? 1 << 30).compareTo(b.listed ?? 1 << 30);
        return at != 0
            ? at
            : number(a.component.ref).compareTo(number(b.component.ref));
      });
    return [for (final entry in left) entry.component];
  }

  static AgentComponent _moreOf(int more) => AgentComponent(
    'more',
    'more',
    null,
    const {},
    const [],
    null,
    more: more,
    use: 'query',
  );

  /// A full snapshot, with no [query] or [component], ends with a "closed"
  /// entry naming the closed tabs and sections when the page has some.
  List<AgentComponent> snapshot({
    String query = '',
    String? component,
    int itemLimit = 20,
  }) => _inPass(() => _snapshotPage(query, component, itemLimit));

  List<AgentComponent> _snapshotPage(
    String query,
    String? component,
    int itemLimit,
  ) {
    final found = _find(
      text: query,
      component: component,
      itemLimit: itemLimit,
      matchItems: false,
    );
    if (query.isNotEmpty || component != null) return found;
    // Closed, a tooltip on a listed component's trigger is left out.
    final listed = [for (final component in found) ?_entries[component.ref]];
    bool echoesTrigger(AgentComponent component) {
      final control = _entries[component.ref];
      return control != null &&
          control._read?.call()['open'] != true &&
          _tooltipOnTrigger(control, listed);
    }

    final closed = [
      for (final place in _placesOf())
        if (!place.place.paged) place.label,
    ];
    // What left the page follows, with the state it had. A long page stops
    // at 100, keeping what's open, since it's in front of the person.
    var all = [...found.where((c) => !echoesTrigger(c)), ..._leftPage()];
    if (all.length > _limit) {
      final open = {
        for (final component in all)
          if (component.state['open'] == true) component,
      };
      final kept = {
        ...open,
        ...all.where((c) => !open.contains(c)).take(_limit - open.length),
      };
      all = [...all.where(kept.contains), _moreOf(all.length - kept.length)];
    }
    if (closed.isEmpty) return List.unmodifiable(all);
    return List.unmodifiable([
      ...all,
      AgentComponent(
        'closed',
        'closed',
        null,
        const {},
        const [],
        null,
        closed: closed,
        note:
            'act finds a component in these by its label and opens the tab or '
            'section itself, so one act can hold every step. queryClosed lists '
            'what they hold.',
      ),
    ]);
  }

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
    bool left = true,
  }) {
    if (itemLimit != null && itemLimit < 0) {
      throw RangeError.value(itemLimit, 'itemLimit');
    }
    if (from != null && (within == null || within.trim().isEmpty || from < 0)) {
      throw ArgumentError.value(
        from,
        'from',
        'Requires a named control and a nonnegative offset.',
      );
    }
    final term = _foldAgentText(text);
    final results = <AgentComponent>[];
    final shown = _scan();
    final withinExact =
        within != null &&
        shown.any((c) => c._matchesLabel(within, exactOnly: true));
    for (final control in shown) {
      if (component != null && component != control.component) continue;
      if (within != null &&
          within != control.ref &&
          !control._matchesLabel(within, exactOnly: withinExact)) {
        continue;
      }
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
      if (named || page.items.isNotEmpty || page.more > 0) {
        var found = control._snapshot(page: page);
        // A query changes nothing, so a list whose items show only while it's
        // open says how a step reaches them instead.
        if (within != null && found.items.isEmpty && found.moreItems == 0) {
          final methods = control._methods;
          final mode =
              found.state['mode'] ?? control._readers?.call()['mode']?.call();
          if (mode == 'range') {
            found = found._withNote(
              "act's setValue takes [start, end], like "
              '["2030-03-12", "2030-03-14"].',
            );
          } else if (found.state['open'] == false &&
              methods.containsKey('setOpen') &&
              methods.containsKey('setValue')) {
            found = found._withNote(
              "Its items show while it's open. act's setValue takes an item's "
              'label and opens ${control.ref} to find it.',
            );
          }
        }
        if (found._listable) results.add(found);
      }
    }
    // What left the page, by its name or kind too.
    if (within == null &&
        (term.isNotEmpty || component != null) &&
        !matchItems) {
      return List.unmodifiable(results);
    }
    if (left && within == null && (term.isNotEmpty || component != null)) {
      for (final gone in _leftPage()) {
        if (component != null && gone.component != component) continue;
        if (term.isNotEmpty &&
            !_agentWords(
              _foldAgentText('${gone.label ?? ''} ${gone.row ?? ''}'),
            ).contains(_agentWords(term))) {
          continue;
        }
        results.add(gone);
      }
    }
    return List.unmodifiable(results);
  }

  /// Executes in order and reports how many steps ran before a refusal. The
  /// steps before a failed one stay applied, with no rollback.
  /// Resolution and availability are checked again after an asynchronous decision.
  ///
  /// Calls run one at a time, in the order they were made. While a step waits
  /// on [allow], like a confirm the person must answer, another call can't
  /// run, so an agent can't answer that confirm itself.
  ///
  /// A step whose component isn't on the page looks behind closed places, like
  /// other tabs and closed sections, asking [allow] before each look, and
  /// opens the one place that holds it. A completed [cancel] stops looking.
  ///
  /// When [cancel] completes, a step waiting on [allow] fails as
  /// [AgentStatus.cancelled] and later steps don't run; a call still waiting
  /// for its turn settles at once and never runs, and one whose [cancel]
  /// already completed runs no step.
  Future<AgentResult> act(
    Iterable<AgentStep> steps, {
    FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow,
    Future<void>? cancel,
  }) {
    final list = steps.toList();
    if (cancel == null) return _serial(() => _act(list, allow: allow));
    // Heard at once, so a step that ends its own call is the last to run.
    final stop = Completer<void>.sync();
    final settled = Completer<AgentResult>();
    var started = false;
    void cancelled() {
      if (stop.isCompleted) return;
      stop.complete();
      if (!started && !settled.isCompleted) {
        settled.complete(_cancelledCall(list));
      }
    }

    cancel.then<void>((_) => cancelled(), onError: (Object _) => cancelled());
    _serial(() async {
      // A cancel that had already completed reaches [cancelled] first.
      await null;
      if (stop.isCompleted) return _cancelledCall(list);
      started = true;
      return _act(list, allow: allow, cancel: stop.future);
    }).then(
      (result) {
        if (!settled.isCompleted) settled.complete(result);
      },
      onError: (Object error, StackTrace stack) {
        if (!settled.isCompleted) settled.completeError(error, stack);
      },
    );
    return settled.future;
  }

  static AgentResult _cancelledCall(List<AgentStep> steps) => AgentResult(
    AgentStatus.cancelled,
    0,
    message: steps.isEmpty
        ? null
        : '${steps.first.action} on ${steps.first.ref} was cancelled.',
  );

  /// The running [act], whose cancel a step waiting on `allow` races.
  _Look? _call;

  /// Like [query], and reads what closed places hold too: each closed tab,
  /// section, page and collapsible opens in turn, asking [allow] first, and
  /// the page goes back after. What they hold comes after what is on the page,
  /// with `offPage` and its sections. A listing with no [text] or [component]
  /// shows three rows of each closed place and ends with a "more" entry
  /// counting the rest.
  Future<AgentQueryResult> queryClosed({
    String text = '',
    String? component,
    FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow,
    Future<void>? cancel,
  }) => _serial(
    () => _queryClosed(text, component, _Look(allow, cancel)..noted = []),
  );

  /// Work that isn't an agent's call but changes what one can, like a
  /// restore or a staged preview, waits for its turn too. What starts while a
  /// step's action runs, like the undo of a button an agent pressed, can be
  /// what the action waits for, so it starts at once, and the steps and calls
  /// after it wait for it. So does what an `allow` callback starts, or a
  /// revert of what it staged, [from] that callback's turn.
  Future<T> _inTurn<T>(Future<T> Function() run, {Object? from}) {
    from ??= Zone.current[this];
    if (_actions > 0 || from != null && identical(from, _current)) {
      final next = run();
      late final Future<void> begun;
      begun =
          Future.wait([
            ?_begun,
            next.then<void>((_) {}, onError: (Object _) {}),
          ]).whenComplete(() {
            if (identical(_begun, begun)) _begun = null;
          });
      _begun = begun;
      return next;
    }
    return _serial(() {
      // What the last call left behind isn't this one's.
      _call = null;
      _looked.clear();
      _itemMarks.clear();
      return run();
    });
  }

  /// The call whose turn it is, or that ran last.
  Object? _current;

  /// Runs an `allow` callback, marking what it starts as part of this turn.
  T _asking<T>(T Function() ask) => runZoned(ask, zoneValues: {this: _current});

  /// How many actions of steps run now.
  int _actions = 0;

  /// The work they started that hasn't ended.
  Future<void>? _begun;

  /// Waits for that work, or until its cancel ends the [call]. Whether the call
  /// goes on.
  Future<bool> _othersDone(_Look call) async {
    while (_begun != null && !call.cancelled) {
      await Future.any([_begun!, ?call.cancel]);
    }
    return !call.cancelled;
  }

  Future<T> _asStep<T>(FutureOr<T> Function() run) async {
    _actions++;
    try {
      return await run();
    } finally {
      _actions--;
    }
  }

  Future<T> _serial<T>(Future<T> Function() run) {
    Future<T> begin() {
      _current = Object();
      return run();
    }

    final previous = _running;
    // With nothing running, the first step starts at once.
    final next = previous == null && _begun == null
        ? begin()
        : Future.value(previous).then((_) async {
            while (_begun != null) {
              await _begun;
            }
            return begin();
          });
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
    Future<void>? cancel,
  }) async {
    // What an `allow` callback starts runs inside another call.
    final outer = _call;
    final look = _call = _Look(allow, cancel);
    try {
      return await _run(steps, look, allow: allow);
    } finally {
      _call = outer;
    }
  }

  Future<AgentResult> _run(
    List<AgentStep> steps,
    _Look look, {
    FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow,
  }) async {
    // A step without a ref or an action fails before any step runs.
    for (final (index, step) in steps.indexed) {
      if (step.ref.trim().isEmpty) {
        return AgentResult(
          AgentStatus.invalidArgument,
          0,
          message:
              "steps[$index] needs a ref: a component's ref from snapshot, "
              'or its label. No step ran.',
        );
      }
      if (step.action.trim().isEmpty) {
        return AgentResult(
          AgentStatus.invalidArgument,
          0,
          message:
              'steps[$index], on "${step.ref}", needs an action, like '
              '"press". No step ran.',
        );
      }
    }
    var completed = 0;
    final appeared = <AgentComponent>[], gone = <AgentComponent>[];
    final reports = <AgentStepReport>[];
    final touched = <String>{};
    _shownInCall = {};
    final start = _capture();
    AgentResult result(AgentStatus status, [String? message]) {
      if (message != null && status != AgentStatus.completed) {
        final rest = steps.length - completed - 1;
        message =
            '$message${completed > 0 ? ' The steps before this one stay done.' : ''}'
            '${rest > 0 && status != AgentStatus.confirmationTimedOut && status != AgentStatus.cancelled ? ' Send it again with the ${rest == 1 ? 'step' : '$rest steps'} after it, ${rest + 1} steps in one call.' : ''}';
      }
      final values = _values(start, touched);
      _shownInCall = null;
      return AgentResult(
        status,
        completed,
        message: message,
        appeared: appeared,
        gone: gone,
        steps: List.unmodifiable(reports),
        values: Map.unmodifiable(values),
      );
    }

    for (var step in steps) {
      AgentResult cancelled() => result(
        AgentStatus.cancelled,
        '${step.action} on ${step.ref} was cancelled.',
      );
      if (look.cancelled) return cancelled();
      // An undo that the step before started can wait for a person.
      if (_begun != null && !await _othersDone(look)) return cancelled();
      var declared = false;
      if (_paths[step.ref] case final paths? when _canReveal(step.ref)) {
        declared = true;
        final reveal = paths.singleOrNull;
        if (reveal == null) return result(AgentStatus.ambiguous);
        for (final disclosure in reveal.steps) {
          if (!paths.contains(reveal)) return result(AgentStatus.unavailable);
          final status = await _perform(
            disclosure,
            allow: allow,
            before: (_) => paths.contains(reveal),
          );
          if (status != AgentStatus.completed) return result(status);
          await reveal.settled?.call();
          if (_begun != null && !await _othersDone(look)) return cancelled();
        }
        if (!paths.contains(reveal)) return result(AgentStatus.unavailable);
      }
      _stepMessage = null;
      _stepWarning = null;
      _stepResult = null;
      _stepRef = null;
      _stepWas = null;
      _guessed = false;
      _looked.clear();
      _itemMarks.clear();
      // A click is a press.
      if (step.action == 'click') {
        step = AgentStep(step.ref, 'press', step.arguments);
      }
      // A press that names a button and no component presses it in the one
      // component that holds it, like the popup that is open.
      if (step.action == 'press' &&
          step.arguments.isEmpty &&
          _candidates(step.ref, 'press').isEmpty) {
        if (_holding(step.ref) case final holder?) {
          step = AgentStep(holder.ref, 'press', [step.ref]);
        }
      }
      step = _itemStep(step);
      final prior = _capture();
      Map<String, AgentComponent>? before;
      if (!declared && _candidates(step.ref, step.action).isEmpty) {
        final AgentStatus? missing;
        try {
          (missing, before) = await _reveal(step, look);
        } on _LookStopped catch (stop) {
          return result(stop.status, stop.message);
        }
        if (missing != null) {
          final outline = _guessed ? await _outline(look) : '';
          return result(missing, '${_stepMessage ?? ''}$outline');
        }
      }
      final status = await _perform(step, allow: allow);
      if (before != null) {
        final now = _visible();
        appeared.addAll([
          for (final control in now.values)
            if (!before.containsKey(control.ref)) control._snapshot(),
        ]);
        gone.addAll([
          for (final entry in before.entries)
            if (!now.containsKey(entry.key)) entry.value,
        ]);
      }
      final ref = _stepRef;
      if (status != AgentStatus.completed) {
        final outline = _guessed ? await _outline(look) : '';
        final message = [_stepMessage, _stepWarning].nonNulls.join(" ");
        return result(
          status,
          message.isEmpty && outline.isEmpty ? null : '$message$outline',
        );
      }
      if (ref != null) {
        touched.add(ref);
        final (:changes, gone: left) = _since(prior);
        reports.add(
          AgentStepReport(
            completed,
            ref,
            result: _stepResult,
            warning: _stepWarning,
            changes: changes,
            gone: left,
          ),
        );
      }
      completed++;
    }
    return result(AgentStatus.completed);
  }

  /// Every component's state, shown or not, and which ones are on the page,
  /// with what names them, before a step.
  _Capture _capture() {
    final shown = {for (final control in _scan()) control.ref};
    return (
      shown: shown,
      // A private component's state is read only by a step on it.
      states: {
        for (final control in _entries.values)
          if (!control.secret)
            if (control._read?.call() case final state?) control.ref: state,
      },
      names: {
        for (final control in _entries.values)
          if (shown.contains(control.ref))
            control.ref: (
              component: control.component,
              label: control.label,
              row: control.row,
            ),
      },
    );
  }

  /// What a step changed since [before], and the components that left the
  /// page with it.
  ({List<AgentChange> changes, List<String> gone}) _since(_Capture before) {
    final changes = <AgentChange>[];
    final after = _scan();
    for (final control in after) {
      final was =
          before.states[control.ref] ??
          (control.ref == _stepRef ? _stepWas : null);
      if (was == null) continue;
      final state = control._read?.call() ?? const {};
      for (final MapEntry(:key, :value) in state.entries) {
        // Whether a private value changed says whether a step guessed it.
        if (control._withholds(key)) continue;
        if (!sameObservedValue(was[key], value)) {
          changes.add(
            AgentChange(control.component, control.label, key, value),
          );
        }
      }
      final name = before.names[control.ref];
      if (name != null && name.row != control.row) {
        changes.add(
          AgentChange(control.component, control.label, 'row', control.row),
        );
      }
    }
    final now = {for (final control in after) control.ref};
    final left = [
      for (final ref in before.shown)
        if (!now.contains(ref)) ref,
    ];
    return (changes: changes, gone: _named(before, left));
  }

  /// Refs that left, with their names while they're few.
  static List<String> _named(_Capture before, List<String> refs) =>
      refs.length > 10
      ? [...refs.take(10), 'and ${refs.length - 10} more']
      : [
          for (final ref in refs)
            if (before.names[ref] case final name?)
              [
                ref,
                [
                  if (name.label case final label? when label.isNotEmpty) label,
                  if (name.row case final row? when row.isNotEmpty) _brief(row),
                ].join(', '),
              ].where((part) => part.isNotEmpty).join(' ')
            else
              ref,
        ];

  static String _brief(String row) =>
      row.length > 80 ? row.substring(0, 80) : row;

  /// Each field's value after a call: on the page, remembered, or one this
  /// call had on the page that its framework hasn't let go of yet. A long page
  /// keeps the fields the steps touched or changed, then others, up to 100,
  /// and how many more there were.
  Map<String, Object?> _values(_Capture before, Set<String> touched) {
    final fields =
        <
          ({
            String ref,
            String label,
            String? section,
            Object? value,
            bool first,
          })
        >[];
    String? fieldKey(Iterable<String> keys) => keys.contains('checked')
        ? 'checked'
        : keys.contains('value')
        ? 'value'
        : null;
    final listed = <String>{};
    for (final control in _scan()) {
      if (control.secret) {
        listed.add(control.ref);
        fields.add((
          ref: control.ref,
          label: control.label ?? control.component,
          section: control._sections.lastOrNull,
          value: '[redacted]',
          first: touched.contains(control.ref),
        ));
        continue;
      }
      final state = control._read?.call() ?? const {};
      final key = fieldKey(state.keys);
      if (key == null || state['open'] == true) continue;
      final was = before.states[control.ref];
      listed.add(control.ref);
      fields.add((
        ref: control.ref,
        label: control.label ?? control.component,
        section: control._sections.lastOrNull,
        value: control._redact(state[key], key),
        first:
            touched.contains(control.ref) ||
            was == null ||
            !sameObservedValue(was[key], state[key]),
      ));
    }
    for (final left in _leftPage()) {
      final key = fieldKey(left.state.keys);
      if (key == null || !listed.add(left.ref)) continue;
      fields.add((
        ref: left.ref,
        label: left.label ?? left.component,
        section: left.sections.lastOrNull,
        value: left.state[key],
        first: touched.contains(left.ref),
      ));
    }
    // Only one this call had on the page: a field hidden all along was never
    // the agent's to read.
    for (final control in _shownInCall ?? const <ObservedControl>{}) {
      if (!control._mounted ||
          control._isOffLimits ||
          control.secret ||
          listed.contains(control.ref)) {
        continue;
      }
      final state = control._read?.call() ?? const {};
      final key = fieldKey(state.keys);
      if (key == null) continue;
      listed.add(control.ref);
      fields.add((
        ref: control.ref,
        label: control.label ?? control.component,
        section: control._sections.lastOrNull,
        value: control._redact(state[key], key),
        first: touched.contains(control.ref),
      ));
    }
    final kept = {
      for (final (index, field) in fields.indexed)
        if (field.first) index,
    };
    for (var index = 0; index < fields.length; index++) {
      if (kept.length >= _limit) break;
      kept.add(index);
    }
    final out = <String, Object?>{};
    for (final (index, field) in fields.indexed) {
      if (!kept.contains(index)) continue;
      // Two fields with one label say where each is.
      final alike = fields.indexed.any(
        (other) => other.$1 != index && other.$2.label == field.label,
      );
      final name = alike && field.section != null
          ? '${field.section} > ${field.label}'
          : field.label;
      out['${field.ref} $name'] = field.value;
    }
    if (fields.length > kept.length) out['more'] = fields.length - kept.length;
    return out;
  }

  /// Visible controls by ref, in page order.
  Map<String, ObservedControl> _visible() => {
    for (final control in _scan()) control.ref: control,
  };

  /// A step that names a tab or a section and gives no value means that one,
  /// like `AgentStep('Email', 'open')`, and so does a press with its label on
  /// the tabs or sections, like `AgentStep('accordion', 'press', ['Slack'])`.
  AgentStep _itemStep(AgentStep step) {
    if (step.action == 'expect') return step;
    final candidates = _candidates(step.ref, step.action);
    ObservedControl? holder;
    String? label;
    // Whether a private component has an item by that name is never said.
    if (candidates.length == 1 &&
        candidates.single._places != null &&
        !candidates.single.secret) {
      if (step.arguments case [final String text] when step.action == 'press') {
        holder = candidates.single;
        label = text;
      }
    } else if (candidates.isEmpty && step.arguments.isEmpty) {
      final needle = _foldAgentText(step.ref);
      final holders = [
        for (final control in controls)
          if (!control.hidden &&
              !control.secret &&
              control._places != null &&
              (control._items?.call() ?? const <AgentItem>[])
                      .where((item) => _foldAgentText(item.label) == needle)
                      .length ==
                  1)
            control,
      ];
      if (holders.length == 1) {
        holder = holders.single;
        label = step.ref;
      }
    }
    if (holder == null || label == null) return step;
    final needle = _foldAgentText(label);
    final named = [
      for (final item in holder._items?.call() ?? const <AgentItem>[])
        if (_foldAgentText(item.label) == needle) item,
    ];
    if (named.length != 1) return step;
    final methods = holder._methods;
    final action = step.action == 'press' || !methods.containsKey(step.action)
        ? (holder._read?.call()['value'] is List && methods.containsKey('open')
              ? 'open'
              : 'setValue')
        : step.action;
    return AgentStep(holder.ref, action, [named.single.value]);
  }

  /// A name with its place before it, like "Email > Deploy failures".
  static ({String name, String place})? _scope(String ref) {
    if (!ref.contains('>')) return null;
    final names = ref.split('>').map((name) => name.trim()).toList();
    final name = names.removeLast();
    final place = names.join(' > ');
    if (name.isEmpty || _agentWords(_foldAgentText(place)).trim().isEmpty) {
      return null;
    }
    return (name: name, place: place);
  }

  /// Looks behind closed places for a step's component and opens the one
  /// place that holds it. Returns why it can't, or what the page showed
  /// before it opened the place.
  Future<(AgentStatus?, Map<String, AgentComponent>?)> _reveal(
    AgentStep step,
    _Look look,
  ) async {
    final scope = _scope(step.ref);
    final name = scope?.name ?? step.ref;
    // The hint is worked out before any look changes the page.
    final missing = _missingMessage(step.ref, hint: false);
    final hinted = _missingMessage(step.ref, hint: true);
    look.partial = false;
    bool shows() =>
        _candidates(
          step.ref,
          step.action,
        ).where((control) => control._inert?.call() != true).length ==
        1;
    (AgentStatus, Map<String, AgentComponent>?) cancelled() {
      _stepMessage = '${step.action} on ${step.ref} was cancelled.';
      return (AgentStatus.cancelled, null);
    }

    final ways = await _behind(look, shows);
    if (look.cancelled) return cancelled();
    if (ways.length > 1) {
      String named(List<_Place> way) =>
          way.map((place) => place.label).join(' > ');
      _stepMessage =
          '"$name" is in ${ways.length} closed sections: '
          '${ways.map(named).join(', ')}. Put the one you mean first, like '
          '"${ways.first.last.label} > $name".';
      return (AgentStatus.ambiguous, null);
    }
    if (ways.isEmpty) {
      _guessed = true;
      _stepMessage = scope != null
          ? 'No "$name" in a section or tab named like "${scope.place}".'
          : look.partial
          ? hinted
          : missing;
      return (AgentStatus.unavailable, null);
    }
    final before = {
      for (final control in _visible().values) control.ref: control._snapshot(),
    };
    for (final place in ways.single) {
      final back = await _enter(place, look);
      if (look.cancelled) return cancelled();
      if (back == null) return (AgentStatus.unavailable, before);
    }
    return (null, before);
  }

  String _missingMessage(String ref, {required bool hint}) {
    final visible = _visible().values;
    final labels = <String>{
      for (final control in visible)
        if (control.label case final label? when label.isNotEmpty) label,
    }.take(_mostNamed);
    // What an open modal covers can't be reached until it closes.
    final over = visible.any((control) => control._inert?.call() == true)
        ? _above()
        : null;
    final buttons = [
      for (final button in over?._listedButtons ?? const <AgentButton>[])
        button.text,
    ];
    final cover = over == null
        ? ''
        : ' ${over.label ?? over.component} (${over.ref}) is open over the '
              'rest of the page'
              '${buttons.isEmpty ? '' : ', with the buttons ${buttons.join(', ')}'}'
              ': finish it or close it before a step on what it covers.';
    final none =
        'No component "$ref" on the page. Its labels: '
        '${labels.isEmpty ? 'none' : labels.join(', ')}.';
    if (!hint) return '$none$cover';
    // What it might be behind, like a closed accordion section or another
    // tab, which a step can open first.
    final closed = [
      for (final control in visible)
        if (!control.secret &&
            control._places != null &&
            control._items != null)
          if (_shutItems(control) case final shut when shut.isNotEmpty)
            '${control.label ?? control.component} (${control.ref}): '
                '${shut.join(', ')}',
    ];
    return closed.isEmpty
        ? '$none$cover'
        : '$none It may be behind one of these, which a step can open first: '
              '${closed.join('; ')}.$cover';
  }

  List<String> _shutItems(ObservedControl control) {
    final value = control._read?.call()['value'];
    final open = value is Iterable ? value.toSet() : {value};
    return [
      for (final item in control._items!())
        if (!open.contains(item.value)) item.label,
    ];
  }

  /// The closed places on the page, of holders not in [known].
  List<_Place> _placesOf([Set<String>? known]) => [
    for (final control in controls)
      if (control._opensPlaces &&
          control._inert?.call() != true &&
          known?.contains(control.ref) != true)
        if (control._places!() case final places?)
          for (final place in places.closed)
            _Place(control, place, places.action, control.label),
  ];

  /// The holder of [place] now: the one it was read from, or the one that
  /// took its place when opening another place mounted it again.
  ObservedControl? _holderOf(_Place place) {
    final holder = place.holder;
    if (identical(_entries[holder.ref], holder)) {
      return holder._opensPlaces ? holder : null;
    }
    final same = [
      for (final control in _entries.values)
        if (control._opensPlaces &&
            control.component == holder.component &&
            control.label == place.holderLabel &&
            (control._places!()?.closed.any(
                  (other) => sameObservedValue(other.value, place.place.value),
                ) ??
                false))
          control,
    ];
    return same.singleOrNull;
  }

  /// Opens a place once `allow` lets it, and returns how it goes back.
  String? _looking;

  T _withLook<T>(String ref, T Function() run) {
    final outer = _looking;
    _looking = ref;
    try {
      return run();
    } finally {
      _looking = outer;
    }
  }

  bool _isLooking(String ref) => _looking == ref;

  Future<Future<void> Function()?> _enter(
    _Place place,
    _Look look, {
    bool peeking = false,
  }) async {
    final value = place.place.value;
    AgentPlace? closed(ObservedControl holder) => holder._places
        ?.call()
        ?.closed
        .where((other) => sameObservedValue(other.value, value))
        .firstOrNull;
    // Looking opens nothing a person must approve: a step of its own asks them.
    // Nor one that closes a marked place.
    bool marked(ObservedControl holder) =>
        closed(holder)?.confirm != null ||
        holder
            ._marksFor(AgentStep(holder.ref, place.action, [value]))
            .isNotEmpty;
    var holder = _holderOf(place);
    if (holder == null || closed(holder) == null || marked(holder)) return null;
    if (look.allow case final allow?) {
      final step = AgentStep(holder.ref, place.action, [value]);
      final asked = holder;
      final decision = _asking(() => allow(asked._snapshot(), step));
      final bool allowed;
      if (decision is Future<bool>) {
        final timeout = confirmationTimeout;
        try {
          final answer = timeout == null ? decision : decision.timeout(timeout);
          allowed = await switch (look.cancel) {
            null => answer,
            final stop => Future.any([
              answer,
              stop.then<bool>((_) => throw const _Cancelled()),
            ]),
          };
        } on _Cancelled {
          throw _LookStopped(
            AgentStatus.cancelled,
            '${step.action} on ${step.ref} was cancelled.',
          );
        } on TimeoutException {
          throw _LookStopped(
            AgentStatus.confirmationTimedOut,
            'No answer to ${step.action} on ${step.ref} in '
            '${timeout!.inMilliseconds < 1000 ? '${timeout.inMilliseconds} ms' : '${(timeout.inMilliseconds / 1000).round()} seconds'}'
            ", so it didn't run. The page asks before an agent's step and "
            "nobody answered: tell the person what you could and couldn't do "
            'before trying again.',
          );
        }
      } else {
        allowed = decision;
      }
      // The page can change while `allow` waits on a person.
      if (!allowed || look.cancelled) return null;
      holder = _holderOf(place);
      if (holder == null || closed(holder) == null || marked(holder)) {
        return null;
      }
    }
    final places = holder._places?.call();
    if (places == null || look.cancelled) return null;
    final saved = places.read();
    final ref = holder.ref;
    bool shut() => sameObservedValue(places.read(), saved);
    if (peeking) {
      _withLook(
        ref,
        () => withChangeSource(ChangeSource.agent, () => places.open(value)),
      );
    } else {
      withChangeSource(ChangeSource.agent, () => places.open(value));
    }
    // A parent that holds the change, like controlled tabs, gets a moment.
    await _settle(look, shut);
    if (shut()) return null;
    return () async {
      _withLook(
        ref,
        () => withChangeSource(ChangeSource.agent, () => places.restore(saved)),
      );
      // The same wait going back, or the next place would go back to this one.
      await _settle(look, () => !shut());
    };
  }

  Future<void> _settle(_Look look, bool Function() waiting) async {
    await (settle ?? _turn)();
    final end = DateTime.now().add(placePatience);
    while (waiting() && !look.cancelled && DateTime.now().isBefore(end)) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
  }

  // A microtask, which fake-async widget tests run without pumping a timer.
  static Future<void> _turn() => Future<void>.value();

  /// The most closed places one look opens.
  static const _reach = 24;

  /// Every way to what [shows] finds through closed places, and the places
  /// each brings, like the accordion on a tab. Tabs only when no section has
  /// it: leaving a tab can unmount what a person typed there.
  Future<List<List<_Place>>> _behind(
    _Look look,
    bool Function() shows, {
    Set<String>? known,
    _Tries? left,
    List<String> trail = const [],
  }) async {
    left ??= _Tries(_reach);
    final ways = <List<_Place>>[];
    final before = _visible().keys.toSet();
    final closed = _placesOf(known);
    final paging = <String, int>{};
    for (final swaps in [false, true]) {
      for (final place in closed.where((place) => place.place.swaps == swaps)) {
        if (left.pages case final most? when place.place.paged) {
          final read = paging[place.holder.ref] ?? 0;
          if (read >= most) {
            look.unread++;
            continue;
          }
          paging[place.holder.ref] = read + 1;
        }
        if (left.count-- <= 0 || look.cancelled) {
          look.partial = true;
          break;
        }
        final back = await _enter(place, look, peeking: true);
        if (back == null) {
          look.partial = true;
          continue;
        }
        // A look that stops part way, like an `allow` that throws, goes back too.
        try {
          final path = [...trail, place.label];
          final key = path.join(' > ');
          // What a closed place still holds as it leaves is inert, not this one's.
          final brought = [
            for (final control in _visible().values)
              if (!before.contains(control.ref) &&
                  control._inert?.call() != true)
                control,
          ];
          // An empty place may still be loading what it holds.
          if (brought.isEmpty) look.partial = true;
          look.held[key] = [
            for (final control in brought)
              if (control.label case final label?) label,
          ];
          if (place.place.paged) look.paged.add(key);
          look.noted?.addAll([
            for (final control in brought)
              (
                component: control._snapshot()._offPage(
                  control._sections.isEmpty ? path : control._sections,
                ),
                row: control.secret
                    ? null
                    : control._resolveRowKey?.call() ?? control.row,
              ),
          ]);
          if (shows()) {
            ways.add([place]);
          } else if (known == null) {
            final inner = await _behind(
              look,
              shows,
              known: before,
              left: left,
              trail: path,
            );
            ways.addAll([
              for (final way in inner) [place, ...way],
            ]);
          }
        } finally {
          await back();
        }
      }
      if (ways.isNotEmpty) break;
    }
    if (known == null && ways.isEmpty) look.surveyed = true;
    return ways;
  }

  /// What the closed places a call looked behind hold, for a step that
  /// guessed a name wrong: the steps after it guessed too.
  Future<String> _outline(_Look look) async {
    if (!look.surveyed) {
      // A look nobody answers leaves the outline at what it had read. It lists
      // two pages of a list, so it reads no more of them, like from a server.
      try {
        await _behind(look, () => false, left: _Tries(_reach, pages: 2));
      } on _LookStopped {
        // What was read stays.
      }
    }
    // A list's later pages hold more of what its first ones show.
    final pages = [
      for (final place in look.held.keys)
        if (look.paged.contains(place)) place,
    ];
    final lines = [
      for (final MapEntry(key: place, value: labels) in look.held.entries)
        if (labels.isNotEmpty && pages.indexOf(place) < 2)
          '$place: ${labels.take(8).join(', ')}'
              '${labels.length > 8 ? ' and ${labels.length - 8} more' : ''}',
    ];
    final more = pages.length + look.unread - 2;
    return lines.isEmpty
        ? ''
        : ' Behind what is closed: ${lines.join('. ')}.'
              '${more > 0 ? ' $more more pages hold more of the same.' : ''}';
  }

  /// The rows of each closed place a listing of the whole page shows.
  static const _sampled = 3;

  Future<AgentQueryResult> _queryClosed(
    String text,
    String? component,
    _Look look,
  ) async {
    try {
      await _behind(look, () => false);
    } on _LookStopped catch (stop) {
      // A look nobody answers is an answer too.
      return AgentQueryResult(
        const [],
        error: "${stop.message} What is closed wasn't read.",
      );
    }
    final found = [
      ..._find(text: text, component: component, matchItems: true, left: false),
    ];
    final words = _agentWords(_foldAgentText(text));
    bool named(AgentComponent found) =>
        text.isEmpty ||
        words.trim().isNotEmpty &&
            _agentWords(
              _foldAgentText('${found.label ?? ''} ${found.row ?? ''}'),
            ).contains(words);
    // A listing of the whole page shows a closed place's first rows, enough
    // to see what its list holds: text finds the rest.
    final rows = <String, Set<Object>>{};
    final left = <Object>{};
    final sample = text.isEmpty && component == null;
    for (final noted in look.noted!) {
      final behind = noted.component;
      if (component != null && behind.component != component ||
          !named(behind)) {
        continue;
      }
      if (noted.row case final row? when sample) {
        final seen = rows.putIfAbsent(behind.sections.join(' > '), () => {});
        if (!seen.contains(row) && seen.length == _sampled) {
          left.add(row);
          continue;
        }
        seen.add(row);
      }
      found.add(behind);
    }
    // Then what earlier calls saw leave the page, which these looks didn't read.
    final read = {for (final noted in look.noted!) noted.component.ref};
    for (final gone in _leftPage()) {
      if (read.contains(gone.ref) ||
          component != null && gone.component != component ||
          !named(gone)) {
        continue;
      }
      found.add(gone);
    }
    return AgentQueryResult([
      ...found,
      if (left.isNotEmpty)
        AgentComponent(
          'more',
          'more',
          null,
          const {},
          const [],
          null,
          more: left.length,
        ),
    ]);
  }

  /// The components a step's ref names: by ref, else by label or row words,
  /// else by kind. Of several, the one that takes the action, an open popup
  /// among labels that match alike, a Button over the popup it opens, a label
  /// over the components beside it on its row, or the one whose button a
  /// press's text names. Labels are page text, so an exact one alone never
  /// beats another component whose label or row holds the same words.
  /// Whether [control] is a tooltip on the trigger of another of [found],
  /// like a Button or a popover's trigger, which says what that one's label
  /// or description already says.
  static bool _tooltipOnTrigger(
    ObservedControl control,
    Iterable<ObservedControl> found,
  ) {
    if (control.component != 'tooltip') return false;
    final trigger = control._trigger?.call();
    if (trigger == null || trigger == control._ownButtonKey) return false;
    return found.any(
      (other) =>
          !identical(other, control) &&
          (other._ownButtonKey == trigger || other._trigger?.call() == trigger),
    );
  }

  List<ObservedControl> _candidates(
    String ref, [
    String? action,
    String? text,
  ]) {
    final direct = _entries[ref];
    if (direct != null) return direct.hidden ? [] : [direct];
    final shown = [
      for (final control in controls)
        if (!control.hidden) control,
    ];
    final kind = _foldAgentText(ref);
    final tiers = [
      [
        for (final control in shown)
          if (control._matchesLabel(ref)) control,
      ],
      // A name no label has can name a kind, like "accordion".
      [
        for (final control in shown)
          if (kind.isNotEmpty &&
              (control.component == kind ||
                  control.component.endsWith('-$kind')))
            control,
      ],
    ];
    for (final matched in tiers) {
      if (matched.isEmpty) continue;
      // What an open modal covers is out of a person's reach, so a name means
      // what is in reach when anything is, like Delete in a confirm dialog.
      final reached = [
        for (final control in matched)
          if (control._inert?.call() != true) control,
      ];
      final fits = reached.isEmpty ? matched : reached;
      // A tooltip, open or closed, doesn't make its trigger's label ambiguous,
      // unless it's the only one there that takes the action, like setOpen.
      final kept = [
        for (final control in fits)
          if (!_tooltipOnTrigger(control, fits)) control,
      ];
      bool takes(List<ObservedControl> list) =>
          action == null ||
          action == 'expect' ||
          list.any((control) => _actionsOf(control).contains(action));
      final near = kept.isNotEmpty && (takes(kept) || !takes(fits))
          ? kept
          : fits;
      if (near.length < 2 || action == null || action == 'expect') return near;
      // Of the ones that share a field, like a textarea and its trigger
      // menu, the one that takes the action.
      final able = [
        for (final control in near)
          if (_actionsOf(control).contains(action)) control,
      ];
      final meant = able.isEmpty ? near : able;
      if (meant.length == 1) return meant;
      final needle = _foldAgentText(ref);
      final exact = [
        for (final control in meant)
          if (control.label case final label?
              when _foldAgentText(label) == needle)
            control,
      ];
      final open = [
        for (final control in meant)
          if (control._read?.call()['open'] == true) control,
      ];
      if (open.length == 1 && (exact.isEmpty || exact.length == meant.length)) {
        return open;
      }
      // A Button and the popups it opens are one button on the page, and so
      // are a Button and the open popups it's in, like Delete in a confirm
      // dialog.
      final own = [
        for (final control in meant)
          if (control._ownButtonKey != null) control,
      ];
      if (action == 'press' && own.length == 1) {
        final button = own.single, key = button._ownButtonKey;
        final popups = [
          for (final control in meant)
            if (!identical(control, button)) control,
        ];
        final name = _foldAgentText(button.label ?? '');
        final isOwn = text == null || name == _foldAgentText(text);
        if (popups.every((popup) => popup._trigger?.call() == key)) {
          if (isOwn) return [button];
          if (popups.length == 1) return popups;
        }
        if (isOwn &&
            popups.every(
              (popup) =>
                  popup._read?.call()['open'] == true &&
                  (popup._listedButtons ?? const <AgentButton>[]).any(
                    (listed) => _foldAgentText(listed.text) == name,
                  ),
            )) {
          return [button];
        }
      }
      // A label beats the components beside it on its row.
      if (exact.length == 1) {
        final labelled = exact.single;
        final row = labelled._resolveRowKey?.call();
        if (row != null &&
            meant.every(
              (other) =>
                  identical(other, labelled) ||
                  other._resolveRowKey?.call() == row,
            )) {
          return [labelled];
        }
      }
      // A press with a row's name and a button's text is on that button.
      if (action == 'press' && text != null) {
        final words = _agentWords(_foldAgentText(text));
        final pressed = [
          for (final control in meant)
            if (control._ownButtonKey != null &&
                _agentWords(
                  _foldAgentText(control.label ?? ''),
                ).contains(words))
              control,
        ];
        if (pressed.length == 1) return pressed;
      }
      return meant;
    }
    return const [];
  }

  /// A component with what names it: `c3 Admin (Jane Doe)`, and where it is.
  static String _placed(ObservedControl control) {
    final named = [
      control.ref,
      if (control.label case final label? when label.isNotEmpty) label,
      if (control.row case final row? when row.isNotEmpty) '(${_brief(row)})',
    ].join(' ');
    final section = control._sections.lastOrNull;
    return section == null ? named : '$named (in $section)';
  }

  /// The most components or labels a message names, since each is page text.
  static const _mostNamed = 30;

  String _namesMany(String ref, List<ObservedControl> near) {
    final section = near
        .map((control) => control._sections.lastOrNull)
        .whereType<String>()
        .firstOrNull;
    final more = near.length - _mostNamed;
    return '"$ref" names ${near.length} components: '
        '${near.take(_mostNamed).map(_placed).join(', ')}'
        '${more > 0 ? ', and $more more' : ''}. Use a ref'
        '${section == null ? '' : ', or put its section first, like "$section > $ref"'}'
        '. A page tells them apart with a word in one label the other lacks, '
        "like a verb or the row's name.";
  }

  /// The one component whose button a press names when the name is no
  /// component's, like "Apply" in the popup that is open.
  ObservedControl? _holding(String text) {
    final needle = _foldAgentText(text);
    final holders = [
      for (final control in _scan())
        if (control._inert?.call() != true &&
            (control._listedButtons ?? const <AgentButton>[]).any(
              (button) => _foldAgentText(button.text) == needle,
            ))
          control,
    ];
    return holders.length == 1 ? holders.single : null;
  }

  /// The open component in front of the rest of the page, like a modal.
  ObservedControl? _above() => _scan()
      .where(
        (control) =>
            control._read?.call()['open'] == true &&
            control._inert?.call() != true,
      )
      .lastOrNull;

  /// The actions an agent sees on a component: its own, and press where it
  /// holds buttons, like an open popover, or opens to show them.
  List<String> _actionsOf(ObservedControl control) {
    final methods = control._methods;
    final actions = [...methods.keys];
    final buttons = control._currentButtons;
    if (buttons != null &&
        !actions.contains('press') &&
        !control.hidden &&
        control._blocked == null &&
        (control._listedButtons?.isNotEmpty == true ||
            methods.containsKey('setOpen') &&
                !methods.containsKey('setValue'))) {
      actions.add('press');
    }
    return actions;
  }

  String? _stepMessage, _stepWarning;

  /// What the step that ran says it did, like `Pressed "Remove".`.
  Object? _stepResult;

  /// The component the step acted on, and its state before the step ran.
  String? _stepRef;
  Map<String, Object?>? _stepWas;

  /// The items a closed list showed while a step opened it, by component.
  final _looked = <ObservedControl, List<AgentItem>>{};

  /// The marks read for the items the step that runs changes.
  final _itemMarks = <ObservedControl, AgentItemMarks>{};

  /// Reads the marks in the markup of the items [step] changes. Whether there
  /// were any to read.
  Future<bool> _readMarks(ObservedControl control, AgentStep step) async {
    final read = control._readItemMarks?.call();
    final values = read == null ? const <String>{} : control._changed(step);
    if (values.isEmpty) return false;
    _itemMarks[control] = await read!(values);
    return true;
  }

  bool get _cancelledNow => _call?.cancelled == true;

  /// Ends a step whose call was cancelled before it ran.
  AgentStatus _cancelStep(ObservedControl control, AgentStep step) {
    _stepMessage = '${step.action} on ${control.ref} was cancelled.';
    return AgentStatus.cancelled;
  }

  /// Whether reading the marks [step] needs shows its items before anyone was
  /// asked about the ones that are known.
  bool _asksFirst(ObservedControl control, AgentStep step) =>
      control._placement?.readingShowsItems?.call(control._changed(step)) ==
          true &&
      control._marksFor(step).isNotEmpty;

  /// Refuses a step that only the app's own call can take, and says why.
  AgentStatus? _refuseLimited(ObservedControl control, AgentStep step) {
    final why = control._limit(step);
    if (why == null) return null;
    _stepMessage = why;
    return AgentStatus.refused;
  }

  /// The mounted control [subject] names, under any ref, or null. Another
  /// control that took its ref isn't it.
  ObservedControl? _controlOf(_Subject? subject) {
    if (subject == null) return null;
    ObservedControl? find() {
      final named = _entries[subject.ref];
      if (named != null && named._subject.same(subject)) return named;
      return _entries.values
          .where((control) => control._subject.same(subject))
          .firstOrNull;
    }

    final found = find();
    if (found != null) return found;
    // One that came back takes its ref once the page is read.
    _scan();
    return find();
  }

  /// Refuses a step on what a person can't use now, and says why.
  AgentStatus _refuseUnavailable(ObservedControl control, String why) {
    _stepMessage =
        "${control.label ?? control.component} (${control.ref}) can't be used "
        'now: $why.';
    // A closed menu still lists its entries, so a step on it is refused.
    return control.component == 'menu'
        ? AgentStatus.refused
        : AgentStatus.unavailable;
  }

  /// Whether an agent's own step could set [key] of [control] to [value] now.
  bool _takesChange(ObservedControl control, String key, Object? value) =>
      control._mounted &&
      control._inert?.call() != true &&
      control._locked?.call() != true &&
      control._blocked == null &&
      control._limit(AgentStep(control.ref, _setter(key), [value])) == null &&
      // One that never takes a step can still offer its undo.
      (control._actions == null || control._methods.isNotEmpty) &&
      (control.component == 'autocomplete' ||
          _disabledChoice(control, key, value) == null);

  /// The disabled item among [values] that [control] doesn't hold under [key]
  /// yet, which a person can't choose.
  AgentItem? _disabledChoice(
    ObservedControl control,
    String key,
    Object? values,
  ) {
    final chosen = _chosenOf(values);
    if (chosen.isEmpty) return null;
    final held = _chosenOf(
      (control._read?.call() ?? const {})[key] ??
          control._readers?.call()[key]?.call(),
    );
    final marked = [for (final entry in _markedItems(control)) entry.item];
    for (final value in chosen) {
      final item = marked.where((item) => item.value == value).firstOrNull;
      if (item != null && item.disabled && !held.contains(value)) return item;
    }
    return null;
  }

  /// Whether the step that failed named something the page doesn't have.
  bool _guessed = false;

  /// Asks [allow] about a step once for its arguments and [marks]. Returns
  /// why it can't run, with its message, or null once it may.
  FutureOr<AgentStatus?> _ask(
    ObservedControl control,
    AgentStep step,
    List<String> marks,
    String what,
    FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow,
    _Approved approved,
  ) {
    if (_cancelledNow) return _cancelStep(control, step);
    if (approved.covers(step, marks)) return null;
    final confirm = _joined(marks);
    if (confirm != null && allow == null) {
      _stepMessage =
          'Needs a person: "$confirm". Ask them to $what themselves.';
      return AgentStatus.confirmationRequired;
    }
    AgentStatus? answer(bool allowed) {
      if (!allowed) {
        _stepMessage = confirm != null
            ? 'The person said no to "$confirm".'
            : 'The app refused ${step.action} on ${control.ref}.';
        return AgentStatus.refused;
      }
      approved.add(step, marks);
      return null;
    }

    if (allow == null) return answer(true);
    final decision = _asking(
      () => allow(control._snapshot()._withConfirm(confirm), step),
    );
    if (decision is! Future<bool>) return answer(decision);
    final timeout = confirmationTimeout;
    var waiting = timeout == null ? decision : decision.timeout(timeout);
    // The call's cancel ends a step waiting on a person.
    if (_call?.cancel case final stop?) {
      waiting = Future.any([
        waiting,
        stop.then<bool>((_) => throw const _Cancelled()),
      ]);
    }
    return waiting.then(
      answer,
      onError: (Object error) {
        if (error is _Cancelled) {
          _stepMessage = '${step.action} on ${control.ref} was cancelled.';
          return AgentStatus.cancelled;
        }
        if (error is! TimeoutException) throw error;
        _stepMessage =
            'No answer to ${step.action} on ${control.ref} in '
            '${_duration(timeout!)}'
            ", so it didn't run. The page asks before an agent's step and "
            "nobody answered: tell the person what you could and couldn't "
            'do before trying again.';
        return AgentStatus.confirmationTimedOut;
      },
    );
  }

  /// The items a step names, by value.
  List<AgentItem> _namedItems(ObservedControl control, AgentStep step) {
    if (control.secret || !_takesItems(step.action)) return const [];
    final named = {
      for (final argument in step.arguments) ..._chosenOf(argument),
    };
    if (named.isEmpty) return const [];
    return [
      for (final (:item, :marks) in _markedItems(control, read: false))
        if (named.contains(item.value)) item._withConfirm(_joined(marks)),
    ];
  }

  /// Whether [action] takes a component's items, and not text a person types.
  static bool _takesItems(String action) => const {
    'setValue',
    'setSelected',
    'setChecked',
    'setExpanded',
    'select',
    'choose',
    'open',
    'close',
    'toggle',
    'expand',
    'collapse',
    'reveal',
    'press',
    'run',
  }.contains(action);

  /// The step with the value of each item it names by its label, so a person
  /// or an app's `allow` decides on the item that is then taken. Text that
  /// names no item stays as it is. Null when a label names several items.
  AgentStep? _byValue(ObservedControl control, AgentStep step) {
    if (control.secret ||
        !_takesItems(step.action) ||
        // Its value is text, which a person can type too.
        control.component == 'autocomplete' ||
        // Their values are numbers.
        const {
          'slider',
          'number-input',
          'rating',
        }.contains(control.component)) {
      return step;
    }
    final named = [
      for (final argument in step.arguments)
        if (argument is String)
          argument
        else if (argument is Iterable)
          ...argument.whereType<String>(),
    ];
    if (named.isEmpty) return step;
    final data = [...?control._items?.call()];
    if (data.isEmpty) return step;
    final values = <String, String>{};
    final folded = {for (final name in named) name: _foldAgentText(name)};
    final folds = folded.values.toSet()..remove('');
    final known = <String>{};
    final alike = <String, List<AgentItem>>{};
    for (final item in data) {
      known.add(item.value);
      // A menu's disabled entry doesn't make an enabled one's name unclear.
      if (control.component == 'menu' && item.disabled) continue;
      final fold = _foldAgentText(item.label);
      if (folds.contains(fold)) (alike[fold] ??= []).add(item);
    }
    for (final MapEntry(key: name, value: fold) in folded.entries) {
      if (known.contains(name)) continue;
      var matches = alike[fold] ?? const <AgentItem>[];
      if (control.component == 'menu') {
        final exact = matches.where((item) => item.label == name).toList();
        if (exact.isNotEmpty) matches = exact;
      }
      if (matches.length > 1) {
        _stepMessage =
            '"$name" names ${matches.length} items in '
            '${control.label ?? control.component} (${control.ref}). Use the '
            'value of one: ${matches.take(_mostNamed).map((item) => item.value).join(', ')}.';
        return null;
      }
      if (matches.isEmpty) continue;
      // A value two items share names neither, so the label stays.
      final value = matches.single.value;
      if (data.where((item) => item.value == value).length > 1) continue;
      values[name] = value;
    }
    // The component refuses some labels itself, like one that is also the name
    // of an item it doesn't offer now.
    if (values.isEmpty || control._refuses?.call(step) == true) return step;
    return AgentStep(step.ref, step.action, [
      for (final argument in step.arguments)
        if (argument is String)
          values[argument] ?? argument
        else if (argument is Iterable)
          [for (final value in argument) values[value] ?? value]
        else
          argument,
    ]);
  }

  /// What names a control and the items a step on it names, which has to be
  /// the same once a person approved the step.
  ({Object control, String items, bool secret}) _target(
    ObservedControl control,
    AgentStep step,
  ) => (
    control: control._identity,
    secret: control.secret,
    items: _shown([
      for (final item in _namedItems(control, step)) [item.value, item.label],
      // A step that names nothing, like a stepper's `next`, is for the items
      // it would change now.
      if (step.arguments.isEmpty) ...?control._stepItems?.call(step),
    ]),
  );

  /// Why an approved step can't run any more, with its message, or null. The
  /// page can change while [allow] waits on a person.
  Future<AgentStatus?> _changedSince(
    ObservedControl control,
    AgentStep step,
    ({Object control, String items, bool secret}) target,
  ) async {
    bool covered() => control._mounted && control._inert?.call() == true;
    // The dialog that asked can take a moment to leave the page.
    if (covered()) await _settle(_Look(null, null), covered);
    return _changedNow(control, step, target);
  }

  AgentStatus? _changedNow(
    ObservedControl control,
    AgentStep step,
    ({Object control, String items, bool secret}) target, {
    String during = 'waited for an answer',
    bool renamed = true,
  }) {
    final name = '${control.label ?? control.component} (${control.ref})';
    if (!control._mounted || control.hidden) return AgentStatus.unavailable;
    if (control._blocked case final why?) {
      return _refuseUnavailable(control, why);
    }
    if (control._inert?.call() == true) {
      final over = _above();
      _stepMessage =
          '$name is behind '
          '${over == null ? 'what is open' : '${over.label ?? over.component} (${over.ref}), which is open'}'
          '. Finish that or close it first.';
      return AgentStatus.covered;
    }
    if (renamed && control._identity != target.control) {
      _stepMessage =
          '$name changed while ${step.action} $during, so it '
          "didn't run. Read the page again.";
      // One that turned private shows no name, so it can't be told apart.
      return control.secret && !target.secret
          ? AgentStatus.refused
          : AgentStatus.unavailable;
    }
    final now = _byValue(control, step);
    if (now == null ||
        !sameObservedValue(now.arguments, step.arguments) ||
        _target(control, step).items != target.items) {
      _stepMessage =
          'The items of $name changed while ${step.action} $during, so it '
          "didn't run. Read the page again.";
      return AgentStatus.refused;
    }
    return null;
  }

  /// The most times one step asks, as its marks change while it waits.
  static const _asks = 5;

  /// Asks [allow] about a step until it approved all of the [marks] that the
  /// step meets then. Returns why it can't run, or null once it may. [still]
  /// says why it can't for another reason, after each answer.
  FutureOr<AgentStatus?> _approve(
    ObservedControl control,
    AgentStep step,
    List<String> Function() marks,
    String what,
    FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow,
    _Approved approved, {
    AgentStatus? Function()? still,
  }) {
    if (allow == null) {
      return _ask(control, step, marks(), what, allow, approved);
    }
    return () async {
      final target = _target(control, step);
      for (var asks = 0; asks < _asks; asks++) {
        final refused = await _ask(
          control,
          step,
          marks(),
          what,
          allow,
          approved,
        );
        if (refused != null) return refused;
        if (_cancelledNow) return _cancelStep(control, step);
        if (control._readsMarks) await _readMarks(control, step);
        final changed =
            await _changedSince(control, step, target) ?? still?.call();
        if (_cancelledNow) return _cancelStep(control, step);
        if (changed != null) return changed;
        // What was marked meanwhile wasn't approved.
        if (approved.covers(step, marks())) return null;
      }
      _stepMessage =
          'What ${step.action} on ${control.ref} needs approved keeps '
          "changing, so it didn't run.";
      return AgentStatus.refused;
    }();
  }

  static List<String> _distinct(Iterable<String?> marks) =>
      List.unmodifiable({...marks.nonNulls});

  static String? _joined(Iterable<String> marks) =>
      marks.isEmpty ? null : marks.join('; ');

  static String _duration(Duration timeout) => timeout.inMilliseconds < 1000
      ? '${timeout.inMilliseconds} ms'
      : '${(timeout.inMilliseconds / 1000).round()} seconds';

  /// A value as a step's message shows it, like JSON.
  static String _shown(Object? value) => switch (value) {
    null => 'null',
    String() => '"${value.replaceAll('"', r'\"')}"',
    double() when value.isFinite && value == value.truncateToDouble() =>
      value.toInt().toString(),
    num() || bool() => '$value',
    Enum() => '"${value.name}"',
    Iterable() => '[${value.map(_shown).join(',')}]',
    Map() =>
      '{${value.entries.map((e) => '${_shown('${e.key}')}:${_shown(e.value)}').join(',')}}',
    _ => _shown(value.toString()),
  };

  static bool _plain(Object? value) =>
      value is! Iterable && value is! Map ||
      value is Iterable &&
          value.every((item) => item is! Iterable && item is! Map);

  static bool _empty(Object? value) =>
      value == null || value == '' || value is Iterable && value.isEmpty;

  /// Whether what a component holds now is what a step asked for: a list for
  /// a list or its one item, and text regardless of case.
  /// Actions that put a component in a state, like an open or a pause. One
  /// that finds it there already did as asked.
  static final _reaches = RegExp(
    r'^(open|close|show|hide|play|pause|first|last|select|expand|collapse|clear|reset)([A-Z]|$)',
  );

  /// [value] to the decimals [other] has, when both are numbers.
  static Object? _toDecimalsOf(Object? value, Object? other) {
    if (value is! num || other is! num) return value;
    final decimals = other is double && other == other.truncateToDouble()
        ? 0
        : '$other'.split('.').elementAtOrNull(1)?.length ?? 0;
    return num.parse(value.toStringAsFixed(decimals));
  }

  static bool _sameValue(Object? now, Object? asked) {
    final held = now is List && asked is! List && now.length == 1
        ? now.single
        : now;
    if (_empty(held) && _empty(asked)) return true;
    if (held is Iterable || asked is Iterable || held is Map || asked is Map) {
      return sameObservedValue(held, asked);
    }
    if (held is num && asked is num) return held == asked;
    String text(Object? value) => switch (value) {
      Enum() => value.name,
      double() when value == value.truncateToDouble() =>
        value.toInt().toString(),
      _ => '$value',
    };
    return foldText(text(held).trim()) == foldText(text(asked).trim());
  }

  /// A list's items: its data, else what it renders. A step that `ask` lets
  /// opens a closed list a moment to read them, like a select whose options
  /// render only while it's open, or one whose chosen item's mark is on an
  /// option the page hasn't rendered.
  /// Whether reading a list's items for [chosen] opens it a moment.
  bool _wouldLook(ObservedControl control, List<String> chosen) {
    final data = [...?control._items?.call()];
    final rendered = [...?control._renderedItems?.call()];
    final items = data.isNotEmpty ? data : rendered;
    final unseen =
        control._rendersItems &&
        chosen.any(
          (value) =>
              data.any((item) => item.value == value) &&
              !rendered.any((item) => item.value == value),
        );
    return (items.isEmpty || unseen) &&
        control._methods.containsKey('setOpen') &&
        control._read?.call()['open'] == false;
  }

  Future<(List<AgentItem>, AgentStatus?)> _listItems(
    ObservedControl control,
    FutureOr<AgentStatus?> Function()? ask, [
    List<String> chosen = const [],
  ]) async {
    final data = [...?control._items?.call()];
    final renders = control._rendersItems;
    List<AgentItem> rendered() => [...?control._renderedItems?.call()];
    var items = data.isNotEmpty ? data : rendered();
    bool unseen() =>
        renders &&
        chosen.any(
          (value) =>
              data.any((item) => item.value == value) &&
              !rendered().any((item) => item.value == value),
        );
    final methods = control._methods;
    final open = methods['setOpen'];
    if ((items.isEmpty || unseen()) &&
        ask != null &&
        open != null &&
        control._read?.call()['open'] == false) {
      if (_looked[control] case final seen?) {
        return (data.isNotEmpty ? data : seen, null);
      }
      final refused = await ask();
      if (refused != null) return (const <AgentItem>[], refused);
      if (_cancelledNow) return (const <AgentItem>[], AgentStatus.cancelled);
      await withChangeSource(ChangeSource.agent, () => open([true]));
      bool opened() => control._read?.call()['open'] == true;
      // Items that load can take a while. Ones the data lists mount with the
      // list, and a list that didn't open shows none.
      final end = DateTime.now().add(
        data.isNotEmpty ? const Duration(milliseconds: 64) : placePatience,
      );
      var tries = 0;
      await (settle ?? _turn)();
      while ((rendered().isEmpty || unseen()) &&
          (tries < 4 || opened()) &&
          !_cancelledNow &&
          DateTime.now().isBefore(end)) {
        tries++;
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      final shown = rendered();
      _looked[control] = shown;
      items = data.isNotEmpty ? data : shown;
      if (control._mounted) {
        await withChangeSource(ChangeSource.agent, () => open([false]));
      }
      await (settle ?? _turn)();
    }
    return (items, null);
  }

  /// The items a component's data lists and its page shows, with the marks
  /// and disabled state both give them, and with [read] the marks read for
  /// the step too.
  List<({AgentItem item, Set<String> marks})> _markedItems(
    ObservedControl control, {
    bool read = true,
  }) {
    final byValue = <String, ({AgentItem item, Set<String> marks})>{};
    for (final item in [
      ...?control._items?.call(),
      ...?control._renderedItems?.call(),
      ...?_looked[control],
    ]) {
      final known = byValue[item.value];
      byValue[item.value] = known == null
          ? (item: item, marks: {?item.confirm})
          : (
              item: AgentItem(
                item.value,
                known.item.label.isNotEmpty ? known.item.label : item.label,
                disabled: known.item.disabled || item.disabled,
                suggestion: known.item.suggestion || item.suggestion,
              ),
              marks: {...known.marks, ?item.confirm},
            );
    }
    if (_itemMarks[control] case (:final items, :final unread)? when read) {
      void add(String value, String label, String? mark) {
        final known = byValue[value];
        byValue[value] = (
          item: known?.item ?? AgentItem(value, label),
          marks: {...?known?.marks, ?mark},
        );
      }

      for (final item in items) {
        add(item.value, item.label, item.confirm);
      }
      for (final value in unread) {
        final label = byValue[value]?.item.label ?? '';
        add(
          value,
          label,
          // Which items a private component has is never said.
          control.secret
              ? "Whether an item needs approval can't be read"
              : 'Whether "${label.isEmpty ? value : label}" needs approval '
                    "can't be read",
        );
      }
    }
    return [...byValue.values];
  }

  static List<String> _chosenOf(Object? value) => switch (value) {
    String() => [value],
    num() when value.isFinite => [_numberText(value)],
    Iterable() => [
      for (final item in value)
        if (item is String)
          item
        else if (item is num && item.isFinite)
          _numberText(item),
    ],
    _ => const [],
  };

  /// [reverting] puts back what the app staged, which the limits on an agent's
  /// steps don't stop.
  Future<AgentStatus> _perform(
    AgentStep step, {
    FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow,
    bool Function(ObservedControl)? before,
    bool reverting = false,
  }) async {
    final request = _Request();
    try {
      return await _performStep(
        step,
        request,
        allow: allow,
        before: before,
        reverting: reverting,
      );
    } finally {
      request.end();
    }
  }

  Future<AgentStatus> _performStep(
    AgentStep step,
    _Request request, {
    required FutureOr<bool> Function(AgentComponent control, AgentStep step)?
    allow,
    required bool Function(ObservedControl)? before,
    required bool reverting,
  }) async {
    final text = step.action == 'press'
        ? step.arguments.firstOrNull as String?
        : null;
    final candidates = _candidates(step.ref, step.action, text);
    if (candidates.isEmpty) return AgentStatus.unavailable;
    String covered(String what) {
      final over = _above();
      return '$what is behind '
          '${over == null ? 'what is open' : '${over.label ?? over.component} (${over.ref}), which is open'}'
          '. Finish that or close it first.';
    }

    if (candidates.length != 1) {
      // Several fit only what an open modal covers: what is open is in the
      // way, not which of them.
      if (step.action != 'expect' &&
          candidates.every((control) => control._inert?.call() == true)) {
        _stepMessage = covered('"${step.ref}"');
        return AgentStatus.covered;
      }
      _stepMessage = _namesMany(step.ref, candidates);
      return AgentStatus.ambiguous;
    }
    final control = candidates.single;
    _stepRef = control.ref;
    final name = '${control.label ?? control.component} (${control.ref})';
    if (step.action == 'expect') return control._expect(step.arguments, this);
    // A modal is open in its state a frame before it's drawn. Until then, what
    // it covers looks in reach.
    if (control._placement?.surroundingOpening case final opening?
        when opening()) {
      // Five seconds, a frame at a time.
      for (var i = 0; i < 300 && opening() && !_cancelledNow; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!control._mounted || control.hidden) return AgentStatus.unavailable;
      if (!_cancelledNow && opening()) {
        _stepMessage =
            "What is open is not on the page yet, so ${step.action} on $name "
            "didn't run. Send it again once it shows.";
        return AgentStatus.covered;
      }
    }
    // What an open modal covers is out of a person's reach.
    if (control._inert?.call() == true) {
      _stepMessage = covered(name);
      return AgentStatus.covered;
    }
    if (control._blocked case final why?) {
      return _refuseUnavailable(control, why);
    }
    // A press with nothing but text from a component's row may name something
    // beside it, like a link, so it presses nothing.
    if (step.action == 'press' &&
        step.arguments.isEmpty &&
        step.ref != control.ref) {
      final words = _agentWords(_foldAgentText(step.ref));
      bool holds(String? text) =>
          _agentWords(_foldAgentText(text ?? '')).contains(words);
      if (words.trim().isNotEmpty &&
          holds(control.row) &&
          !holds(control.label)) {
        _stepMessage =
            '"${step.ref}" is text on the row of ${_placed(control)}, not its '
            'name. To press it, use its ref, ${control.ref}.';
        return AgentStatus.refused;
      }
    }
    // Beside a row's name, a Button's own text presses it.
    if (text != null &&
        control.component == 'button' &&
        !control.secret &&
        control._currentButtons == null) {
      final words = _agentWords(_foldAgentText(text));
      if (words.trim().isNotEmpty &&
          _agentWords(_foldAgentText(control.label ?? '')).contains(words)) {
        step = AgentStep(step.ref, step.action);
      }
    }
    if (_cancelledNow) return _cancelStep(control, step);
    var action = step.action;
    // A value that names a button on a component with only buttons, like a
    // row's menu, is a press.
    final actions = _actionsOf(control);
    if (action == 'setValue' &&
        step.arguments.firstOrNull is String &&
        actions.contains('press') &&
        !control._methods.containsKey('setValue')) {
      action = 'press';
      step = AgentStep(step.ref, action, step.arguments);
    }
    final approved = _Approved();
    if (action == 'press' && control._currentButtons != null) {
      return _press(control, step, allow, approved, request);
    }
    if (!control._methods.containsKey(action)) {
      final buttons = control._currentButtons;
      final pressable = !actions.contains('press') || buttons == null
          ? ''
          : control._listedButtons?.isNotEmpty == true
          ? " press takes a button's text: ${control._listedButtons!.map((b) => b.text).join(', ')}."
          : ' press takes the text of a button inside it, and opens it first '
                'to find the button.';
      _stepMessage =
          '${control.component} ${control.ref} takes no $action now. It takes: '
          '${actions.isEmpty ? 'nothing' : actions.join(', ')}.$pressable'
          "${control._locked?.call() == true ? " It's disabled or read-only." : ''}";
      return AgentStatus.unavailable;
    }
    final (typed, problem) = _typedArguments(control.component, step);
    if (typed == null) {
      _stepMessage = problem;
      return AgentStatus.invalidArgument;
    }
    if (!identical(typed, step.arguments)) {
      step = AgentStep(step.ref, step.action, typed);
    }
    AgentStatus? limited() => reverting ? null : _refuseLimited(control, step);
    if (limited() case final refused?) return refused;
    final requestedItems = _chosenOf(step.arguments.firstOrNull);
    if (step.action == 'setValue' && step.arguments.isNotEmpty) {
      final first = step.arguments.first;
      final rest = step.arguments.skip(1);
      final held = (control._read?.call() ?? const {})['value'];
      String quoted(Object? value) => value is String ? '"$value"' : '$value';
      if (first is num &&
          (held is String || held is List<String>) &&
          const {'string', 'list'}.contains(
            primitiveSchemas[control.component]?.options['value']?.kind,
          )) {
        // A component whose values are text holds a number as its text.
        step = AgentStep(step.ref, step.action, [_numberText(first), ...rest]);
      } else if (first is String &&
          (held == null || held is num || held is List<num>) &&
          const {
            'slider',
            'number-input',
            'rating',
          }.contains(control.component)) {
        final items = control._items?.call() ?? const <AgentItem>[];
        final text = first.trim();
        final exact = items.where((item) => item.value == text).firstOrNull;
        final labels = items
            .where((item) => _foldAgentText(item.label) == _foldAgentText(text))
            .toList();
        // A numeric field can also take text that starts with a number.
        final number = exact != null
            ? num.tryParse(exact.value)
            : labels.length == 1
            ? num.tryParse(labels.single.value)
            : labels.isEmpty
            ? _leadingNumber(first)
            : null;
        if (number == null) {
          _stepMessage = '${control.component} ${control.ref} takes a number.';
          return AgentStatus.invalidArgument;
        }
        step = AgentStep(step.ref, step.action, [
          held is List ? [number] : number,
          ...rest,
        ]);
      }
      // One number, like a single slider's, takes no object, flag or list.
      if (const {
            'slider',
            'number-input',
            'rating',
          }.contains(control.component) &&
          !(held is List && held.length != 1) &&
          first != null &&
          first is! String) {
        final given = first is List ? first : [first];
        if (given.length != 1 ||
            given.single is! num ||
            !(given.single as num).isFinite) {
          _stepMessage = 'setValue on $name takes a number.';
          return AgentStatus.invalidArgument;
        }
      }
      final mode =
          (control._read?.call()['mode']) ??
          control._readers?.call()['mode']?.call();
      if (mode == 'range' &&
          first != null &&
          !(first is List && first.length == 2)) {
        _stepMessage =
            'setValue on $name takes [start, end], like '
            '["2030-03-12", "2030-03-14"].';
        return AgentStatus.invalidArgument;
      }
      if (control.component == 'file-input' && first is! List) {
        _stepMessage = 'setValue on $name takes files, not ${quoted(first)}.';
        return AgentStatus.invalidArgument;
      }
    }
    if (step.action == 'addFiles' &&
        control.component == 'file-input' &&
        step.arguments.firstOrNull is! List) {
      final first = step.arguments.firstOrNull;
      _stepMessage =
          'addFiles on $name takes files, not '
          '${first is String ? '"$first"' : '$first'}.';
      return AgentStatus.invalidArgument;
    }
    if (control.component == 'command' &&
        step.action == 'run' &&
        control._items != null) {
      final run = control._commandRun(step);
      if (run == null) return AgentStatus.refused;
      step = run;
    }
    // Who approves the step sees the value of each item it names, never a
    // label that the control reads as another item later.
    final named = _byValue(control, step);
    if (named == null) return AgentStatus.refused;
    step = named;
    // The items a step names, read from a list that renders them only while
    // it's open by opening it a moment, once `allow` lets the step.
    final state = control._read?.call() ?? const <String, Object?>{};
    // A closed one that can open may show its items only while it's open.
    final listy =
        control._rendersItems ||
        (control._items?.call().isNotEmpty ?? false) ||
        state['open'] == false && control._methods.containsKey('setOpen');
    final heldKey = switch (action) {
      'setChecked' => 'checked',
      'setSelected' => 'selected',
      _ => 'value',
    };
    if (listy &&
        action.startsWith('set') &&
        action.length > 3 &&
        step.arguments.length > 1 &&
        (state[action[3].toLowerCase() + action.substring(4)] is List ||
            action == 'setValue' && state['value'] is List)) {
      _stepMessage = '$action on $name takes one argument, a list of items.';
      return AgentStatus.invalidArgument;
    }
    final held = _chosenOf(state[heldKey]);
    final chosen = _chosenOf(step.arguments.firstOrNull);
    final unheld = [
      for (final value in chosen)
        if (!held.contains(value)) value,
    ];
    if (listy &&
        !control.secret &&
        const {'setValue', 'select'}.contains(action) &&
        chosen.isNotEmpty &&
        (_looked.containsKey(control) || _wouldLook(control, unheld))) {
      final target = _target(control, step);
      final known = _namedItems(control, step);
      final (items, refused) = await _listItems(control, () async {
        final refused = await _ask(
          control,
          step,
          control._marksFor(step),
          'make this change',
          allow,
          approved,
        );
        return refused ??
            (allow == null ? null : await _changedSince(control, step, target));
      }, unheld);
      if (_cancelledNow) return _cancelStep(control, step);
      if (refused != null) return refused;
      // The list can load for a while, so what was approved is checked again.
      if (allow != null) {
        final now = {
          for (final (:item, marks: _) in _markedItems(control))
            item.value: item.label,
        };
        if (control._identity != target.control ||
            known.any(
              (item) => (now[item.value] ?? item.label) != item.label,
            )) {
          _stepMessage =
              '$name changed while ${step.action} read its list, so it '
              "didn't run. Read the page again.";
          return AgentStatus.refused;
        }
      }
      // A label names an item the page rendered, whose value the step takes.
      final looked = _looked[control];
      if (looked != null && looked.isNotEmpty) {
        String valueOf(String asked) {
          if (items.any((item) => item.value == asked)) return asked;
          final named = [
            for (final item in looked)
              if (_foldAgentText(item.label) == _foldAgentText(asked)) item,
          ];
          return named.length == 1 ? named.single.value : asked;
        }

        final first = step.arguments.first;
        final mapped = switch (first) {
          String() => valueOf(first),
          Iterable() => [
            for (final value in first) value is String ? valueOf(value) : value,
          ],
          _ => first,
        };
        step = AgentStep(step.ref, step.action, [
          mapped,
          ...step.arguments.skip(1),
        ]);
      }
      // A suggestion for an empty query that the open list didn't show has no
      // element to read its marks from, and a person can't choose it.
      if (looked != null && looked.isNotEmpty) {
        final marked = _markedItems(control).map((entry) => entry.item);
        for (final value in _chosenOf(step.arguments.first)) {
          final item = marked.where((item) => item.value == value).firstOrNull;
          if (item != null &&
              item.suggestion &&
              !held.contains(value) &&
              !looked.any((shown) => shown.value == value)) {
            _stepMessage =
                '"${item.label}" isn\'t shown in $name now. Set the query '
                'that shows it, then choose it.';
            return AgentStatus.refused;
          }
        }
      }
    }
    if (listy &&
        !control.secret &&
        const {
          'setValue',
          'setSelected',
          'setChecked',
          'setExpanded',
          'select',
          'choose',
        }.contains(action)) {
      final marked = [for (final entry in _markedItems(control)) entry.item];
      final warnings = <String>[];
      for (final target in requestedItems) {
        final exact = marked.where((item) => item.value == target).firstOrNull;
        if (exact == null) continue;
        final folded = _foldAgentText(target);
        final other = marked
            .where(
              (item) =>
                  item.value != target && _foldAgentText(item.label) == folded,
            )
            .firstOrNull;
        if (other != null) {
          warnings.add(
            '"$target" is the value of "${exact.label}", which this step chose, '
            'and the label of the item with value ${other.value}.',
          );
        }
      }
      if (warnings.isNotEmpty) _stepWarning = warnings.join(' ');
    }
    // An item a person can't choose, like a disabled one, refuses the step.
    // On a private component its own action does, without a word on why.
    String? blocked() {
      if (control.secret) return null;
      // A suggestion the page doesn't render has no marks to read.
      if (control.component == 'trigger-menu' && action == 'choose') {
        final rendered = control._renderedItems?.call();
        if (rendered == null) return null;
        final item = switch (step.arguments) {
          [final String target] => AgentItem.resolve(
            control._items?.call() ?? const [],
            target,
          ),
          _ => null,
        };
        return item == null ||
                rendered.any((shown) => shown.value == item.value)
            ? null
            : '"${item.label}" isn\'t shown in $name now. Set the query that '
                  'shows it, then choose it.';
      }
      // An autocomplete's value is text, which a person can still type.
      if (!listy ||
          control.component == 'autocomplete' ||
          !const {
            'setValue',
            'setSelected',
            'setChecked',
            'select',
            'open',
            'toggle',
          }.contains(action) ||
          step.arguments.isEmpty) {
        return null;
      }
      final item = _disabledChoice(control, heldKey, step.arguments.first);
      return item == null ? null : '"${item.label}" in $name is disabled now.';
    }

    if (blocked() case final message?) {
      _stepMessage = message;
      return AgentStatus.refused;
    }
    final target = _target(control, step);
    if (control._readsMarks &&
        !_asksFirst(control, step) &&
        await _readMarks(control, step)) {
      if (_cancelledNow) return _cancelStep(control, step);
      if (await _changedSince(control, step, target) case final changed?) {
        return changed;
      }
      if (blocked() case final message?) {
        _stepMessage = message;
        return AgentStatus.refused;
      }
    }
    // Replacing or clearing a value asks about the items it takes out too,
    // so dropping a marked choice needs a person just as adding it does.
    final asking = _approve(
      control,
      step,
      () => control._marksFor(step),
      'make this change',
      allow,
      approved,
      still: () {
        final live = _candidates(step.ref, step.action);
        if (live.length > 1) return AgentStatus.ambiguous;
        if (!identical(live.singleOrNull, control)) {
          return AgentStatus.unavailable;
        }
        final message = blocked();
        if (message == null) return limited();
        _stepMessage = message;
        return AgentStatus.refused;
      },
    );
    final refused = asking is Future<AgentStatus?> ? await asking : asking;
    if (refused != null) return refused;
    if (_cancelledNow) return _cancelStep(control, step);
    if (control._blocked case final why? when control._mounted) {
      return _refuseUnavailable(control, why);
    }
    if (limited() case final refused?) return refused;
    // Opening a menu can change what it lists, like for its trigger's payload.
    if (control.component == 'menu' &&
        const {'press', 'select'}.contains(action) &&
        control._read?.call()['open'] == false &&
        control._takes?.call(step) != false) {
      final opening = _openMenu(control, step, target, approved);
      final refused = opening is Future<AgentStatus?> ? await opening : opening;
      if (refused != null) return refused;
    }
    final method = control._mounted ? control._methods[step.action] : null;
    if (method == null) return AgentStatus.unavailable;
    if (before?.call(control) == false) return AgentStatus.refused;
    final was = control._read?.call() ?? const <String, Object?>{};
    _stepWas = was;
    final goal = step.action.startsWith('set') && step.action.length > 3
        ? (
            key: step.action[3].toLowerCase() + step.action.substring(4),
            value: step.arguments.firstOrNull,
          )
        : step.action == 'clear'
        ? (key: 'value', value: null)
        : const {'open': true, 'close': false}.containsKey(step.action) &&
              step.arguments.isEmpty &&
              was['open'] is bool
        ? (key: 'open', value: step.action == 'open')
        : null;
    final setKey = goal?.key;
    // A set of what state holds in another form, like a cropper's zoom, reads
    // it with its reader, to the decimals asked: whole pixels make 1.5 1.498.
    final reader = setKey == null || was.containsKey(setKey)
        ? null
        : control._readers?.call()[setKey];
    Object? reading() => reader != null
        ? _toDecimalsOf(reader(), goal!.value)
        : control._read?.call()[setKey];
    final wasHeld = reader != null ? reading() : was[setKey];
    final watch = ChangeWatch();
    request.begin(control, setKey, goal?.value, watch);
    final accepted = await withChangeSource(
      ChangeSource.agent,
      () => watchChanges(watch, () => _asStep(() => method(step.arguments))),
    );
    bool same() {
      final now = control._read?.call() ?? const <String, Object?>{};
      return was.keys.every((key) => sameObservedValue(was[key], now[key]));
    }

    // The step commits where the value landed, even when it fails.
    void commitStep() {
      if (control._commit case final commit? when !same()) {
        withChangeSource(ChangeSource.agent, commit);
      }
    }

    bool stays() {
      if (!control._mounted || control.secret || setKey == null) return false;
      final now = control._read?.call() ?? const <String, Object?>{};
      if (!now.containsKey(setKey) || !_plain(goal!.value)) return false;
      if (!_empty(goal.value) && !_plain(now[setKey])) return false;
      return sameObservedValue(was[setKey], now[setKey]) &&
          !_sameValue(now[setKey], goal.value);
    }

    // A set already at its goal, like a clear of an empty field, did as
    // asked. So did an action that puts a component in a state it's already
    // in, like an open. Any other that changes nothing, like an increment at
    // the max or an app's own action, moved nothing. A list that refuses a
    // choice it holds, like one now hidden or private, still refuses it.
    final already =
        !control.secret &&
        (accepted || !listy) &&
        setKey != null &&
        (reader != null || was.containsKey(setKey)) &&
        sameObservedValue(wasHeld, reading()) &&
        _sameValue(reading(), goal!.value);
    final moves =
        !(setKey != null && was.containsKey(setKey)) &&
        !_reaches.hasMatch(step.action);
    // A parent can take a controlled value after work of its own, and a page
    // can turn a move down and make it itself a moment later, so each gets a
    // moment before it didn't take. One the app canceled didn't take now.
    var took = accepted;
    final waits =
        !accepted && watch.made > 0 && (moves || !watch.cancelled && stays());
    if (waits) {
      await _settle(_Look(null, null), moves ? same : stays);
      took = moves
          ? !same()
          : !stays() && _sameValue(control._read?.call()[setKey], goal!.value);
      // A late change renders after it takes, like a modal making the page
      // behind it inert, and the next step must find the page that way.
      if (took) await (settle ?? _turn)();
    }
    // A field asked for a change it then canceled or formatted, and it holds
    // the value up to case and surrounding spaces: the set took.
    if (!took &&
        setKey != null &&
        watch.made > 0 &&
        control._mounted &&
        !control.secret) {
      final now = control._read?.call() ?? const <String, Object?>{};
      final held = now[setKey], asked = goal!.value;
      if (held is String && asked is String && _sameValue(held, asked)) {
        took = true;
      }
    }
    commitStep();
    if (already && control._mounted) {
      final now = reading();
      final shown = setKey == 'open'
          ? (now == true ? 'open' : 'closed')
          : '${setKey == 'value' ? '' : '$setKey '}'
                '${_shown(control._redact(now, setKey))}';
      _stepResult = '$name is already $shown, so nothing changed.';
      return AgentStatus.completed;
    }
    if (!took) {
      control._explainRefusal(this, step);
      if (_stepMessage != null || control.secret) return AgentStatus.refused;
      final now = control._read?.call() ?? const <String, Object?>{};
      if (setKey != null && now.containsKey(setKey) && stays()) {
        final value = now[setKey];
        final plain =
            _plain(value) &&
            !(control.component == 'file-input' && value is List);
        _stepMessage =
            "${step.action} on $name didn't take"
            '${plain ? ': it is still ${_shown(control._redact(value, setKey))}' : ''}.';
      } else if (setKey != null &&
          control.component == 'file-input' &&
          sameObservedValue(was[setKey], now[setKey])) {
        _stepMessage = "${step.action} on $name didn't take.";
      } else if ((moves || watch.cancelled) && same()) {
        // A move, or a change the app canceled, like an accordion's open,
        // moved nothing.
        final key = was.keys.where((key) => key != 'open').firstOrNull;
        _stepMessage =
            '${step.action} on $name changed nothing'
            '${key == null ? '' : ': it is still ${_shown(control._redact(was[key], key))}'}.';
      }
      return AgentStatus.refused;
    }
    // A number the component moved, like a slider's to its nearest step,
    // isn't the one asked for.
    if (setKey == 'value' && !control.secret) {
      List<num>? numbers(Object? value) {
        final list = value is Iterable ? [...value] : [value];
        return list.isNotEmpty && list.every((item) => item is num)
            ? (list.cast<num>()..sort())
            : null;
      }

      final asked = numbers(goal!.value);
      final now = control._read?.call()[setKey];
      final landed = numbers(now);
      if (asked != null &&
          landed != null &&
          landed.length == asked.length &&
          [
            for (var i = 0; i < asked.length; i++)
              (landed[i] - asked[i]).abs() >
                  1e-9 * (asked[i].abs() > 1 ? asked[i].abs() : 1),
          ].any((off) => off)) {
        final stepSize = state['step'];
        final steps = stepSize is num
            ? 'it moves in steps of ${_shown(stepSize)}'
            : '';
        final shown = landed.length == 1 && goal.value is! List
            ? _shown(landed.single)
            : _shown(landed);
        _stepMessage =
            '${step.action} on $name took $shown, not ${_shown(goal.value)}'
            '${steps.isEmpty ? '' : ': $steps'}. It is $shown now.';
        return AgentStatus.refused;
      }
    }
    return AgentStatus.completed;
  }

  /// Opens a closed menu for [step] and checks that what it approved is still
  /// what the open menu offers. Otherwise it closes the menu again and says why
  /// the step can't run.
  FutureOr<AgentStatus?> _openMenu(
    ObservedControl control,
    AgentStep step,
    ({Object control, String items, bool secret}) target,
    _Approved approved,
  ) {
    bool isOpen() => control._read?.call()['open'] == true;
    final methods = control._methods, set = methods['setOpen'];
    final open = set == null ? methods['open'] : (_) => set([true]);
    final close = set == null ? methods['close'] : (_) => set([false]);
    if (open == null || close == null) return null;

    AgentStatus? check() {
      final AgentStatus? refused;
      if (_cancelledNow) {
        refused = _cancelStep(control, step);
      } else if (!isOpen()) {
        refused = AgentStatus.refused;
      } else {
        final changed = _changedNow(
          control,
          step,
          target,
          during: 'opened its menu',
          renamed: false,
        );
        final marks = control._marksFor(step);
        if (changed != null) {
          refused = changed;
        } else if (_namedItems(control, step).any((item) => item.disabled)) {
          _stepMessage = '"${step.arguments.first}" is disabled now.';
          refused = AgentStatus.refused;
        } else if (control._takes?.call(step) == false) {
          control._explainRefusal(this, step);
          refused = AgentStatus.refused;
        } else if (!approved.covers(step, marks) && marks.isNotEmpty) {
          _stepMessage =
              'What ${step.action} on ${control.ref} needs approved changed '
              "as its menu opened, so it didn't run. Read the page again.";
          refused = AgentStatus.refused;
        } else {
          refused = null;
        }
      }
      if (refused != null && control._mounted && isOpen()) {
        withChangeSource(ChangeSource.agent, () => close(const []));
      }
      return refused;
    }

    final watch = ChangeWatch();
    final FutureOr<bool> opening;
    _actions++;
    try {
      opening = withChangeSource(
        ChangeSource.agent,
        () => watchChanges(watch, () => open(const [])),
      );
    } finally {
      _actions--;
    }
    final rendered = isOpen() ? control._placement?.rendered?.call() : null;
    if (opening is bool &&
        isOpen() &&
        rendered == null &&
        settle == null &&
        !control._readsMarks) {
      return check();
    }
    return () async {
      await opening;
      // Its owner can open it a moment later, which a cancelled call waits for
      // too, to close it again.
      if (!isOpen() && watch.made > 0 && !watch.cancelled) {
        await _settle(_Look(null, null), () => !isOpen());
      }
      if (isOpen()) {
        await rendered?.timeout(placePatience, onTimeout: () {});
        await settle?.call();
        if (control._readsMarks) await _readMarks(control, step);
      }
      return check();
    }();
  }

  /// A press: the button a step's text names inside the component, or the
  /// component's own. A closed popup opens first, since its buttons aren't on
  /// the page yet, once `allow` lets the press, and a press that fails closes
  /// it again.
  Future<AgentStatus> _press(
    ObservedControl control,
    AgentStep step,
    FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow,
    _Approved approved,
    _Request request,
  ) async {
    final text = step.arguments.firstOrNull as String?;
    final methods = control._methods;
    final setOpen = methods['setOpen'];
    bool isOpen() => control._read?.call()['open'] == true;
    // Exact text first, then whole words, like "Delete" for "Delete
    // project", then a button whose words the text holds in order from its
    // first, like "Mark paid" for "Mark as paid". Two alike are refused.
    ({List<AgentButton> buttons, AgentButton? button})? match() {
      final buttons = [...?control._listedButtons];
      if (text == null) return (buttons: buttons, button: null);
      final needle = _foldAgentText(text);
      final words = _agentWords(needle);
      final asked = words.trim().split(' ');
      final exact = [
        for (final b in buttons)
          if (_foldAgentText(b.text) == needle) b,
      ];
      final near = [
        for (final b in buttons)
          if (words.trim().isNotEmpty &&
              _agentWords(_foldAgentText(b.text)).contains(words))
            b,
      ];
      final loose = [
        for (final b in buttons)
          if (_agentWords(_foldAgentText(b.text)).trim().split(' ') case [
            final first,
            ...final rest,
          ] when rest.isNotEmpty && first == asked.first)
            if (() {
              var at = 0;
              for (final word in rest) {
                at = asked.indexOf(word, at + 1);
                if (at <= 0) return false;
              }
              return true;
            }())
              b,
      ];
      final matches = exact.isNotEmpty
          ? exact
          : near.isNotEmpty
          ? near
          : loose;
      if (matches.length > 1) {
        _stepMessage =
            '"$text" names ${matches.length} buttons in ${control.ref}. Use '
            'the whole text of one.';
        return null;
      }
      return (buttons: buttons, button: matches.firstOrNull);
    }

    // A press with no text is on the component itself: its trigger opens it.
    if (text == null) {
      final presses = methods.containsKey('press');
      if (presses || setOpen != null && !isOpen()) {
        final asking = _approve(
          control,
          step,
          () => control._marksFor(step),
          'make this change',
          allow,
          approved,
        );
        final refused = asking is Future<AgentStatus?> ? await asking : asking;
        if (refused != null) return refused;
        if (_cancelledNow) return _cancelStep(control, step);
        final method = control._methods[presses ? 'press' : 'setOpen'];
        if (method == null) return AgentStatus.unavailable;
        final watch = ChangeWatch();
        if (!presses) request.begin(control, 'open', true, watch);
        final done = await withChangeSource(
          ChangeSource.agent,
          () => watchChanges(
            watch,
            () => _asStep(() => method(presses ? [] : [true])),
          ),
        );
        return (presses ? done : isOpen())
            ? AgentStatus.completed
            : AgentStatus.refused;
      }
      _stepMessage =
          '${control.component} ${control.ref} has nothing to press now.';
      return AgentStatus.unavailable;
    }
    var found = match();
    if (found == null) return AgentStatus.ambiguous;
    var opened = false;
    Future<void> close() async {
      if (setOpen == null) return;
      await withChangeSource(ChangeSource.agent, () => setOpen([false]));
      // A refusal returns once what the press opened has left, so the next
      // step finds the component by its own label again.
      await _settle(
        _Look(null, null),
        () => control._currentButtons?.isNotEmpty == true,
      );
    }

    if (found.button == null && setOpen != null && !isOpen()) {
      final asking = _approve(
        control,
        step,
        () => control._marksFor(step),
        'press "$text"',
        allow,
        approved,
      );
      final refused = asking is Future<AgentStatus?> ? await asking : asking;
      if (refused != null) return refused;
      if (_cancelledNow) return _cancelStep(control, step);
      opened = true;
      await withChangeSource(ChangeSource.agent, () => setOpen([true]));
      await (settle ?? _turn)();
      final end = DateTime.now().add(placePatience);
      while ((found = match()) != null &&
          found!.button == null &&
          !_cancelledNow &&
          DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (_cancelledNow) {
        await close();
        return _cancelStep(control, step);
      }
      if (found == null) {
        await close();
        return AgentStatus.ambiguous;
      }
      if (found.button == null) await close();
    }
    final button = found.button;
    if (button == null) {
      _guessed = true;
      _stepMessage =
          'No button "$text" in ${control.ref}. Buttons: '
          '${found.buttons.isEmpty ? 'none' : found.buttons.map((b) => b.text).join(', ')}.';
      return AgentStatus.unavailable;
    }
    if (button.disabled) {
      if (opened) await close();
      _stepMessage = '"${button.text}" in ${control.ref} is disabled now.';
      return AgentStatus.refused;
    }
    // Who approves the press sees the whole text of the button it presses.
    step = AgentStep(step.ref, step.action, [button.text]);
    var now = button;
    final asking = _approve(
      control,
      step,
      () => _distinct([now.confirm, ...control._marksFor(step)]),
      'press "${button.text}"',
      allow,
      approved,
      // The button can turn disabled while the person decides, and another
      // with its text can take its place.
      still: () {
        final same = [
          for (final other in control._listedButtons ?? const <AgentButton>[])
            if (other.text == button.text &&
                (button.key == null || other.key == button.key))
              other,
        ];
        if (same.length == 1 && !same.single.disabled) {
          now = same.single;
          return null;
        }
        _stepMessage = same.length > 1
            ? '"${button.text}" names ${same.length} buttons in '
                  '${control.ref} now.'
            : '"${button.text}" in ${control.ref} is disabled now.';
        return AgentStatus.refused;
      },
    );
    final refused = asking is Future<AgentStatus?> ? await asking : asking;
    if (refused != null) {
      if (opened) await close();
      return refused;
    }
    if (_cancelledNow) {
      if (opened) await close();
      return _cancelStep(control, step);
    }
    final pressed = 'Pressed "${now.text}"';
    await withChangeSource(
      ChangeSource.agent,
      () => _asStep(() => now.press?.call()),
    );
    await (settle ?? _turn)();
    final closed = control._read?.call()['open'] == false;
    _stepResult =
        '$pressed${opened ? ', after opening ${control.ref}' : ''}'
        '${closed ? '. ${control.ref} is closed now.' : '.'}';
    return AgentStatus.completed;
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

  /// Like [observe], for an agent: a change to a component inside
  /// `data-agent-hidden`, or to one that is hidden, which a snapshot leaves
  /// out, isn't reported, apart from it opening or closing.
  void Function() subscribe(void Function(ObservedChange) listener) =>
      observe((change) {
        final control = _entries[change.ref];
        if (control == null) return listener(change);
        if (control._isOffLimits) return;
        if (change.key == 'open' || !control.hidden) listener(change);
      });

  void _emit(ObservedChange change, bool live) {
    for (final listener in _listeners.toList()) {
      if (_listeners.contains(listener)) listener(change, live);
    }
  }
}

typedef _Capture = ({
  Set<String> shown,
  Map<String, Map<String, Object?>> states,
  Map<String, ({String component, String? label, String? row})> names,
});

/// One look's progress: what each closed place it opened holds, by path.
class _Look {
  _Look(this.allow, this.cancel) {
    cancel?.then<void>(
      (_) => cancelled = true,
      onError: (Object _) => cancelled = true,
    );
  }
  final FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow;
  final Future<void>? cancel;
  bool cancelled = false, surveyed = false, partial = false;
  final held = <String, List<String>>{};
  final paged = <String>{};

  /// Pages of a list a look left unread.
  int unread = 0;

  /// The components behind what's closed, kept while a query reads them.
  List<({AgentComponent component, Object? row})>? noted;
}

class _Tries {
  _Tries(this.count, {this.pages});
  int count;

  /// The most pages read of one list, or null for all of them.
  final int? pages;
}

class _Place {
  _Place(this.holder, this.place, this.action, this.holderLabel);
  final ObservedControl holder;
  final AgentPlace place;
  final String action;
  final String? holderLabel;
  String get label => place.label ?? holderLabel ?? holder.component;
}

/// What one step was approved for: its arguments, with what marked them.
class _Approved {
  final _marks = <String, Set<String>>{};
  static String _key(AgentStep step) =>
      ObservationRegistry._shown(step.arguments);

  void add(AgentStep step, Iterable<String> marks) =>
      (_marks[_key(step)] ??= {}).addAll(marks);

  /// Whether [step] was approved with every one of [marks].
  bool covers(AgentStep step, Iterable<String> marks) =>
      _marks[_key(step)]?.containsAll(marks) == true;
}

/// What a step's action asks its control for until the step ends. An owner that
/// holds the value can hand it over in a later frame, outside the step's zone.
class _Request {
  ObservedControl? _control;
  String? _key;
  Object? _value;
  late ChangeWatch _watch;

  void begin(
    ObservedControl control,
    String? key,
    Object? value,
    ChangeWatch watch,
  ) {
    _control = control;
    _key = key;
    _value = value;
    _watch = watch;
    control._request = this;
  }

  /// Whether a change of [key] to [value] is what the action asked for.
  bool made(String key, Object? value) {
    if (_watch.made == 0 || _watch.cancelled) return false;
    if (_key == null) return true;
    return key == _key &&
        [
          _value,
          ..._watch.requested,
        ].any((asked) => ObservationRegistry._sameValue(value, asked));
  }

  void end() {
    if (identical(_control?._request, this)) _control!._request = null;
  }
}

/// A number as an agent writes it: 94107, not 94107.0.
String _numberText(num value) =>
    value is double && value.isFinite && value == value.truncateToDouble()
    ? value.toInt().toString()
    : value.toString();

/// The number [text] starts with, like 90 in "90 days", or null when it has
/// none or goes on in grouped digits, like "1,499.5", which would read as the
/// first group.
num? _leadingNumber(String text) {
  final match = RegExp(
    r'^[-+]?(\d+\.?\d*|\.\d+)(e[-+]?\d+)?',
    caseSensitive: false,
  ).firstMatch(text.trim());
  if (match == null) return null;
  final rest = text.trim().substring(match.end);
  if (RegExp(r"^[\s,.']*\d").hasMatch(rest)) return null;
  return num.tryParse(match[0]!.replaceFirst(RegExp(r'\.$'), ''));
}

/// The call's cancel completed while a step waited on `allow`.
class _Cancelled implements Exception {
  const _Cancelled();
}

/// A look that can't go on, like one whose `allow` nobody answered.
class _LookStopped implements Exception {
  _LookStopped(this.status, this.message);
  final AgentStatus status;
  final String message;
}

/// A value and whether the control was private while it held it.
typedef _HeldValue = ({Object? from, bool secret, bool offLimits});

class ObservedControl {
  ObservedControl._(
    this._registry,
    this._ref,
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
    this._confirm,
    this._read,
    this._actions,
    this._items,
    this._renderedItems,
    this._dataPreviewLimit,
  );
  final ObservationRegistry _registry;
  final String component;

  /// Stable while the control stays on the page. A control that comes back
  /// with the name, row and sections one had when it left takes its ref.
  String get ref => _ref;
  String _ref;
  int _order = 0;

  /// What named it when it was last on the page, and what it showed then.
  Object? _key;
  String? _seenLabel, _seenRow;
  List<String> _seenSections = const [];
  bool _shown = false, _seenSecret = false;

  /// Whether it was private while it held the value it has, as far as anyone
  /// saw. The first change after that doesn't tell the value before it.
  ({bool secret, bool offLimits}) _held = (secret: false, offLimits: false);
  Map<String, Object?>? _seen;
  int? _listed;

  Iterable<AgentButton>? Function()? _buttons;
  Iterable<AgentText>? Function()? _text;
  Iterable<String>? Function()? _errors;
  Object? Function()? _ownButton, _trigger;
  Future<AgentItemMarks> Function(Set<String>)? Function()? _readItemMarks;
  void Function()? _commit;
  AgentRefusalReason? _refusalReason;

  /// Reads what its state holds in another form, by the key a set step names,
  /// like a cropper's `zoom`.
  Map<String, Object? Function()> Function()? _readers;

  /// Whether its page reads marks that the items it renders now lack.
  bool get _readsMarks => _readItemMarks?.call() != null;

  /// Whether it says which items its page renders now.
  bool get _rendersItems => _renderedItems?.call() != null;

  /// The buttons rendered inside it, or null when it has none to name. What
  /// the buttons of a private component say is never read.
  Iterable<AgentButton>? get _currentButtons =>
      secret ? null : _buttons?.call();

  /// Its buttons an agent sees: an open popup's, or ones always on the page
  /// for a component with no open state, like a toolbar's. None while it's
  /// closed, or while it's private.
  List<AgentButton>? get _listedButtons {
    final buttons = _currentButtons;
    if (buttons == null) return null;
    final open = _read?.call()['open'];
    return open == false ? const [] : [...buttons];
  }

  /// What identifies the button it is: a Button's own element.
  Object? get _ownButtonKey =>
      _ownButton?.call() ?? (component == 'button' ? this : null);

  /// A private component shows only whether it holds a value, never what. How
  /// it shows, like a password as text or a list open, isn't what it holds.
  Object? _redact(Object? value, [String key = 'value']) =>
      _withholds(key) && value != '' && value != null ? '[redacted]' : value;
  bool _withholds(String key) => secret && key != 'open' && key != 'visible';

  /// Whether an open modal popup covers the control, so a step can't reach it.
  bool Function()? _inert;

  /// The closed places the control holds, like other tabs.
  AgentPlaces? Function()? _places;

  /// Whether an agent can look behind them. A private one keeps the names of
  /// its places and which one is open, unless there's only its own to open.
  bool get _opensPlaces =>
      _places != null &&
      !hidden &&
      _blocked == null &&
      (!secret || _places!()?.action == 'setOpen');
  Object? Function()? _resolveRowKey;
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
      if (qualified != null && _foldAgentText(qualified) == needle) return true;
      // Every word of the place is in the sections around it, so "Email
      // notifications > Digest" means Digest in the Email section of a
      // Notifications tab.
      final scope = ObservationRegistry._scope(target);
      if (scope == null ||
          name == null ||
          _foldAgentText(name) != _foldAgentText(scope.name)) {
        return false;
      }
      final around = _agentWords(_foldAgentText(_sections.join(' ')));
      return _agentWords(
        _foldAgentText(scope.place),
      ).trim().split(' ').every((word) => around.contains(' $word '));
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
  bool get hidden => _isOffLimits || _hidden?.call() == true;
  bool Function()? _resolveOffLimits;
  bool get _isOffLimits => offLimits || _resolveOffLimits?.call() == true;
  ObservationPlacement? _placement;

  /// Whether nothing of it is kept as it leaves. Off the page its own marks
  /// can't be read any more, so those around it say.
  bool get _leavesPrivate =>
      _isOffLimits ||
      (_placement?.isPlaced?.call() == false
          ? _placement!.isInSecretScope()
          : secret);

  /// Drops what it showed, once an agent may not see it any more.
  void _forget() => _seen = null;
  final String? _confirm;
  String? Function()? _surroundingConfirm, _resolveConfirm;
  AgentStepConfirms? _stepConfirms;
  AgentStepItems? _stepItems;
  bool Function(AgentStep)? _refuses;
  String? Function()? _unavailable;
  AgentRefusalReason? _limits;
  bool Function(AgentStep step)? _takes;
  bool Function()? _locked;
  Object? Function()? _resolveHolder, _resolveRecord;

  /// What the agent's step that runs on it now asked for.
  _Request? _request;

  Object? get _record => _resolveRecord?.call();
  _Subject get _subject => _Subject(
    component,
    ref,
    _resolveHolder?.call() ?? _placement ?? this,
    _record,
  );

  /// What it was when it last held its value, to tell a change of the value
  /// from a turn to another record.
  _Subject? _valueOf;

  /// Notes the record it shows, once new options are in.
  void noteRecord() => _valueOf = _subject;

  /// Notes it once the build that runs now handed over the value too.
  void noteRecordSoon() {
    if (_valueOf?.same(_subject) != false) return;
    scheduleMicrotask(() {
      if (_mounted) noteRecord();
    });
  }

  /// Popups, whose content a person reaches while what opens them is disabled.
  static const _popups = {
    'dialog',
    'alert-dialog',
    'drawer',
    'popover',
    'tooltip',
    'hover-card',
    'menu',
  };

  /// Why it takes nothing from an agent now, since a person can't use it
  /// either, or null. Every step, look and restore of an agent's asks here.
  String? get _blocked {
    if (_popups.contains(component)) {
      // It opens from its trigger, wherever that is.
      return _read?.call()['open'] == true ? null : _unavailable?.call();
    }
    return _unavailable?.call() ??
        (_placement?.surroundingDisabled?.call() == true
            ? 'the field set around it is disabled'
            : null);
  }

  /// What a person must approve before any step on it: its own mark or the
  /// one on the region around it, and what its group adds.
  String? get confirm => ObservationRegistry._joined(
    ObservationRegistry._distinct([ownConfirm, _resolveConfirm?.call()]),
  );

  /// Its own mark, or the one on the region around it, without its group's.
  String? get ownConfirm => _confirm ?? _surroundingConfirm?.call();

  /// What names the control for a person who approves a step on it. A renderer
  /// can show another record in the same control.
  Object get _identity {
    final row = _resolveRowKey?.call();
    return (label, this.row, row, _sections.join('\n'));
  }

  final Map<String, Object?> Function()? _read;
  final Map<String, AgentMethod> Function()? _actions;
  final Iterable<AgentItem> Function()? _items;
  final Iterable<AgentItem>? Function()? _renderedItems;
  final int? _dataPreviewLimit;
  Map<String, AgentMethod> get _methods {
    if (hidden || _blocked != null) return const {};
    if (!secret) return _actions?.call() ?? const {};
    // How a private field shows, like a password as text or a list open,
    // isn't what it holds, so an agent can change that.
    final actions = _actions?.call() ?? const <String, AgentMethod>{};
    final shows = {
      for (final name in const ['setVisible', 'setOpen', 'open', 'close'])
        if (actions[name] case final method?) name: method,
    };
    final guard = _canReplaceSecretSelection;
    if (guard == null ||
        (component != 'checkbox-group' && component != 'toggle-group')) {
      return shows;
    }
    final replace = actions['setValue'];
    if (replace == null) return shows;
    return {...shows, 'setValue': (args) => guard() ? replace(args) : false};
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
          !_foldAgentText(item.value).contains(itemQuery)) {
        continue;
      }
      if (skipped < from) {
        skipped++;
      } else if (limit == null || page.length < limit) {
        page.add(item);
      } else {
        more++;
      }
    }
    final total = page.length + more;
    if (preview != null && total > preview) {
      return (items: <AgentItem>[], more: total);
    }
    return (items: page, more: more);
  }

  /// The most characters of an open popup's own text one entry carries.
  static const _reads = 1500;

  AgentComponent _snapshot({({List<AgentItem> items, int more})? page}) {
    final visible = page ?? _itemPage();
    final read = _read?.call() ?? const <String, Object?>{};
    final state = secret
        ? {
            // How it shows, like a password as text or a list open, stays.
            for (final key in const ['open', 'visible'])
              if (read.containsKey(key)) key: read[key],
            'value': '[redacted]',
          }
        : {...read};
    if (_errors?.call() case final errors? when errors.isNotEmpty) {
      state['errors'] = [
        for (final error in errors) secret ? '[redacted]' : error,
      ];
    }
    final value = state['value'];
    final placeholder = !secret && (value == null || value == '')
        ? _resolvePlaceholder?.call()
        : null;
    final methods = _methods;
    // What an open popup says beside its buttons, like a popover's notes.
    final text = <String>[];
    if (read['open'] == true && !secret && !methods.containsKey('setValue')) {
      final said = [
        for (final piece in _text?.call() ?? const <AgentText>[])
          if (!piece.secret) piece.text.trim().replaceAll(_spaces, ' '),
      ].where((piece) => piece.isNotEmpty).join(' ');
      if (said.isNotEmpty) {
        text.add(said.length > _reads ? '${said.substring(0, _reads)}…' : said);
      }
    }
    return AgentComponent(
      ref,
      component,
      label,
      state,
      _registry._actionsOf(this),
      confirm,
      placeholder: placeholder == null || placeholder.isEmpty
          ? null
          : placeholder,
      sections: _sections,
      row: row,
      items: visible.items,
      moreItems: visible.more,
      text: text,
      buttons: [for (final button in _listedButtons ?? const []) button.text],
    );
  }

  static final _spaces = RegExp(r'\s+');

  /// A check changes nothing: the component's value, that value's label or
  /// its row text is what the step says. `[key, value]` checks one key.
  AgentStatus _expect(List<Object?> arguments, ObservationRegistry registry) {
    final name = '${label ?? component} ($ref)';
    if (secret) {
      registry._stepMessage = "$name is private, so expect can't check it.";
      return AgentStatus.unavailable;
    }
    final state = _read?.call() ?? const <String, Object?>{};
    if (arguments case [
      final String key,
      final expected,
    ] when state.containsKey(key)) {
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
        )) {
          return AgentStatus.completed;
        }
      }
      registry._stepMessage =
          '$name is ${ObservationRegistry._shown(value)}, not '
          '${ObservationRegistry._shown(expected)}.';
      return AgentStatus.refused;
    }
    if (arguments.length != 1) {
      if (arguments case [final String _, _]) return AgentStatus.unavailable;
      return AgentStatus.unavailable;
    }
    final expected = arguments.single;
    final key = state.containsKey('checked')
        ? 'checked'
        : state.containsKey('value')
        ? 'value'
        : null;
    final held = key == null ? null : state[key];
    final shown = _items
        ?.call()
        .where((item) => item.value == held)
        .firstOrNull
        ?.label;
    final words = expected is String
        ? _agentWords(_foldAgentText(expected))
        : '';
    final onRow =
        words.trim().isNotEmpty &&
        _agentWords(
          _foldAgentText('${label ?? ''} ${row ?? ''}'),
        ).contains(words);
    final fits =
        key != null &&
        (ObservationRegistry._sameValue(held, expected) ||
            shown != null && ObservationRegistry._sameValue(shown, expected));
    if (fits || onRow) return AgentStatus.completed;
    final now = words.isNotEmpty && row != null
        ? row
        : key != null
        ? held
        : row;
    registry._stepMessage =
        '$name is ${ObservationRegistry._shown(now)}, not '
        '${ObservationRegistry._shown(expected)}.';
    return AgentStatus.refused;
  }

  /// The items a step takes out when it replaces or clears what the
  /// component holds.
  List<String> _heldBy(AgentStep step) {
    final action = step.action;
    final sets = action.startsWith('set') && action.length > 3;
    if (!sets && !action.startsWith('clear')) {
      // Another choice of a single one takes the last one's place.
      if (action != 'toggle' && action != 'open') return const [];
      final multiple =
          _read?.call()['multiple'] ?? _readers?.call()['multiple']?.call();
      if (multiple != false) return const [];
    }
    // A command's value is only its highlight, and a tree's checks say which
    // rows they change in its step items.
    if (component == 'command' ||
        component == 'tree' && action == 'setChecked') {
      return const [];
    }
    final key = sets ? action[3].toLowerCase() + action.substring(4) : 'value';
    final state = _read?.call() ?? const {};
    return ObservationRegistry._chosenOf(
      state.containsKey(key) ? state[key] : _readers?.call()[key]?.call(),
    );
  }

  /// What a person must approve for [step]: the control's own marks, those of
  /// the items it names or takes out, or of every item for a step like
  /// `selectAll`, in their list's order, and those of what else it changes.
  List<String> _marksFor(AgentStep step) => ObservationRegistry._distinct([
    ownConfirm,
    _resolveConfirm?.call(),
    ..._itemConfirms(step),
    ...?_stepConfirms?.call(step),
  ]);

  /// Whether [step] is on the component's items. Text a person types isn't
  /// one, even when it reads like one.
  bool _onItems(AgentStep step) =>
      (_items != null || _rendersItems) &&
      !const {'setQuery', 'search', 'insert', 'setOpen'}.contains(step.action);

  /// What [step] names, takes out or changes beside that.
  Set<String> _named(AgentStep step) => {
    for (final argument in step.arguments)
      ...ObservationRegistry._chosenOf(argument),
    ..._heldBy(step),
    ...?_stepItems?.call(step),
  };

  /// The values of the items whose marks [_itemConfirms] needs for [step].
  Set<String> _changed(AgentStep step) {
    if (!_onItems(step)) return const {};
    final items = [...?_items?.call(), ...?_renderedItems?.call()];
    if (secret ? step.action == 'setValue' : step.action.endsWith('All')) {
      return {for (final item in items) item.value};
    }
    if (secret) return const {};
    final named = _named(step);
    if (named.isEmpty) return const {};
    final folded = named.map(_foldAgentText).toSet();
    final labeled = {
      for (final item in items)
        if (item.label.isNotEmpty &&
            folded.contains(_foldAgentText(item.label)))
          item.value,
    };
    return {...named, ...labeled};
  }

  Iterable<String> _itemConfirms(AgentStep step) {
    final action = step.action;
    if (!_onItems(step)) return const [];
    final items = _registry._markedItems(this);
    if (secret) {
      // Which of its items a private group holds is never said, so replacing
      // its value asks about every marked one.
      return action == 'setValue'
          ? items.expand((entry) => entry.marks)
          : const [];
    }
    if (action.endsWith('All')) return items.expand((entry) => entry.marks);
    final named = _named(step);
    if (named.isEmpty) return const [];
    final folded = named.map(_foldAgentText).toSet();
    return [
      for (final (:item, :marks) in items)
        if (named.contains(item.value) ||
            item.label.isNotEmpty &&
                folded.contains(_foldAgentText(item.label)))
          ...marks,
    ];
  }

  /// Why only the app's own call can take [step] now, or null.
  String? _limit(AgentStep step) =>
      _limits?.call(step, '${label ?? component} ($ref)', secret);

  /// Says why a step its component refused failed, when the step named an
  /// item or file the component doesn't have or gave none to a list of places.
  void _explainRefusal(ObservationRegistry registry, AgentStep step) {
    final name = '${label ?? component} ($ref)';
    if (_refusalReason?.call(step, name, secret) case final reason?) {
      registry._stepMessage = reason;
      return;
    }
    if (step.action == 'setValue' && step.arguments.length == 1) {
      final asked = step.arguments.single;
      // A secret group answers the same whatever it holds, so replacing the
      // value of one with a disabled item is refused whether it's on or not.
      if (secret &&
          asked is List &&
          (component == 'checkbox-group' || component == 'toggle-group') &&
          _canReplaceSecretSelection?.call() == false) {
        registry._stepMessage =
            "$name has a disabled item, so its value can't be replaced. "
            'Change its items one at a time.';
        return;
      }
    }
    if (secret) return;
    // A step can't pass a file, so it names one by its value or name.
    if (step.action == 'removeFile') {
      if (step.arguments case [final String asked]) {
        final files = _read?.call()['value'];
        if (files is Iterable && !files.contains(asked)) {
          registry._stepMessage =
              'No file "$asked" in $name. Its files: '
              '${files.isEmpty ? 'none' : files.join(', ')}.';
          registry._guessed = true;
        }
      }
      return;
    }
    final rendered = _renderedItems?.call();
    final looked = registry._looked[this];
    final data = _items?.call().toList() ?? const <AgentItem>[];
    final choices = data.isNotEmpty ? data : rendered ?? looked;
    if (choices == null ||
        choices.isEmpty && rendered == null && looked == null) {
      return;
    }
    final labels = choices.isEmpty
        ? 'none'
        : '${choices.take(20).map((item) => item.label).join(', ')}'
              '${choices.length > 20 ? ', …' : ''}';
    if (step.action == 'setValue' ||
        step.action == 'setSelected' ||
        step.action == 'select' ||
        step.action == 'setChecked' ||
        step.action == 'setExpanded') {
      final asked = ObservationRegistry._chosenOf(step.arguments.firstOrNull);
      for (final value in asked) {
        final folded = _foldAgentText(value);
        if (choices.any(
          (item) => item.value == value || _foldAgentText(item.label) == folded,
        )) {
          continue;
        }
        registry._stepMessage =
            'No item "$value" in $name. Its items: $labels.';
        registry._guessed = true;
        return;
      }
      if (asked.isNotEmpty) return;
    }
    if (step.arguments case [final String asked]) {
      final folded = _foldAgentText(asked);
      if (choices.any(
        (item) => item.value == asked || _foldAgentText(item.label) == folded,
      )) {
        return;
      }
      registry._stepMessage = 'No item "$asked" in $name. Its items: $labels.';
      registry._guessed = true;
    } else if (step.arguments.isEmpty && _places != null) {
      registry._stepMessage =
          '${step.action} on $name takes one of its items: $labels.';
    }
  }

  final bool Function(String, Object?, Object?)? _restore;
  final _started = <String, _HeldValue>{};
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
    // A change while it's on the page is part of what it leaves with.
    noteHeld();
    final held = (
      from: previous,
      secret: secret || _held.secret,
      offLimits: _held.offLimits,
    );
    _held = _marksNow;
    final subject = _subject;
    final turned = _valueOf?.same(subject) == false;
    _valueOf = subject;
    if (turned) _started.clear();
    final madeOn = turned ? null : subject;
    if (secret || _isOffLimits) {
      _forget();
    } else if (_shown && _seen != null && !hidden) {
      _seen = {..._seen!, key: value};
    }
    if (step) _started.putIfAbsent(key, () => held);
    _registry._emit(_event(key, held, value, reason, madeOn), true);
    if (!step && _mounted) {
      final first = _started.remove(key) ?? held;
      _registry._emit(_event(key, first, value, reason, madeOn), false);
    }
  }

  void commit(String key, Object? value, String reason) {
    if (!_mounted || !_started.containsKey(key)) return;
    final first = _started.remove(key)!;
    _registry._emit(_event(key, first, value, reason, _subject), false);
  }

  ObservedChange _event(
    String key,
    _HeldValue previous,
    Object? value,
    String reason,
    _Subject? madeOn,
  ) {
    // While it's off limits, only the app hears its changes.
    final held = previous.secret || previous.offLimits && !_isOffLimits;
    final source = currentChangeSource;
    return ObservedChange._(
      ref,
      component,
      label,
      key,
      secret || held ? '[redacted]' : previous.from,
      secret ? '[redacted]' : value,
      reason,
      source == ChangeSource.programmatic && _request?.made(key, value) == true
          ? ChangeSource.agent
          : source,
      madeOn,
      redacted: secret || held,
    );
  }

  /// Notes whether the value it holds is private now, before new marks or
  /// options say otherwise.
  void noteHeld() {
    final now = _marksNow;
    _held = (
      secret: _held.secret || now.secret,
      offLimits: _held.offLimits || now.offLimits,
    );
  }

  /// The marks on it now. Off the page only its own can be read.
  ({bool secret, bool offLimits}) get _marksNow {
    final placed = _placement?.isPlaced?.call() != false;
    return (
      secret: placed ? secret : _secret,
      offLimits: placed ? _isOffLimits : offLimits,
    );
  }

  /// Removes it from the registry. With [private], because an agent may not
  /// see it any more, nothing it showed is kept.
  void detach({bool private = false}) {
    if (!_mounted) return;
    noteHeld();
    _placement?._held = _held;
    if (private) _forget();
    _mounted = false;
    _started.clear();
    if (identical(_registry._entries[ref], this)) {
      _registry._entries.remove(ref);
      _registry._retire(this);
    }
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
    this.allow,
  }) {
    _stop = registry.observe(
      (event) {
        // A control that turned to another record wasn't edited.
        if (event._madeOn == null || registry._isLooking(event.ref)) return;
        if (_restoring == (event.ref, event.key, event.source)) {
          return;
        }
        if (_position < _entries.length) {
          _entries.removeRange(_position, _entries.length);
        }
        final previous = _entries.lastOrNull;
        if (coalesce &&
            previous != null &&
            !previous.reverted &&
            previous.redacted == event.redacted &&
            previous._alike(event) &&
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

  /// Asks before each restore that [undoSourceAsync] and [seekAsync] make,
  /// like an agent's `allow` asks before its step. A person can keep working
  /// while it decides, and a restore their edit overtook fails. An agent's
  /// steps wait until it's done, so an agent can't answer it. A question that
  /// nobody answers in the registry's `confirmationTimeout` counts as a no,
  /// and ends the undo or seek.
  final FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow;
  final _entries = <ObservedChange>[];
  late final void Function() _stop;
  int _position = 0;
  bool _disposed = false, _asking = false;
  (String, String, ChangeSource)? _restoring;
  int get position => _position;
  List<ObservedChange> get entries => List.unmodifiable(_entries);

  /// Stops at the first missing, redacted, changed or vetoed value.
  /// The cursor reflects exactly the successful steps.
  bool seek(int target) {
    if (target < 0 || target > _entries.length) {
      throw RangeError.range(target, 0, _entries.length);
    }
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
          )) {
        return false;
      }
      _position = next;
      notifyListeners();
    }
    return true;
  }

  Object? _valueAt(ObservedChange key, int position, {ChangeSource? omit}) {
    for (var i = position - 1; i >= 0; i--) {
      final entry = _entries[i];
      if (entry._alike(key) && !entry.reverted && entry.source != omit) {
        return entry.value;
      }
    }
    return _entries.firstWhere((e) => e._alike(key)).previous;
  }

  bool _restore(
    ObservedChange change,
    Object? expected,
    Object? next, {
    ChangeSource? source,
  }) {
    final control = registry._controlOf(change._madeOn);
    if (change.redacted ||
        control == null ||
        control.secret ||
        control.hidden ||
        control._restore == null) {
      return false;
    }
    final before = _position;
    final caller = source ?? currentChangeSource;
    // An agent can't undo what it couldn't change now.
    if (caller == ChangeSource.agent &&
        !registry._takesChange(control, change.key, next)) {
      return false;
    }
    _restoring = (control.ref, change.key, caller);
    try {
      return withRestorationSource(
            caller,
            () => control._restore(change.key, expected, next),
          ) &&
          before == _position &&
          !_disposed;
    } finally {
      _restoring = null;
    }
  }

  /// The newest change of [source] to each value that isn't undone yet.
  List<ObservedChange> _newestOf(ChangeSource source) {
    final found = <ObservedChange>[];
    for (var i = _position - 1; i >= 0; i--) {
      final event = _entries[i];
      if (!event.reverted &&
          event.source == source &&
          !found.any(event._alike)) {
        found.add(event);
      }
    }
    return found;
  }

  /// Removes this source's contribution per control and key. Other sources'
  /// later values survive. Refused or unavailable keys stay applied, and so
  /// does a change whose control now shows another record.
  List<ObservedChange> undoSource(ChangeSource source) {
    final keys = _newestOf(source);
    if (_disposed || _restoring != null) return List.unmodifiable(keys);
    final failed = <ObservedChange>[];
    for (final change in keys) {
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
        if (e.source == source && e._alike(change) && !e.reverted) {
          _entries[i] = e.asReverted();
        }
      }
    }
    if (keys.length > failed.length) notifyListeners();
    return List.unmodifiable(failed);
  }

  /// Whether [allow] lets the restore of [change] to [value], or null when
  /// nobody answered in time.
  Future<bool?> _allowed(
    ObservedChange change,
    Object? value,
    ChangeSource caller,
  ) async {
    final ask = allow;
    if (ask == null) return true;
    final control = registry._controlOf(change._madeOn);
    if (control == null) return false;
    final step = AgentStep(control.ref, _setter(change.key), [value]);
    final approved = _Approved(), target = registry._target(control, step);
    final first = registry._asksFirst(control, step);
    if (control._readsMarks && !first) await registry._readMarks(control, step);
    var marks = control._marksFor(step);
    Future<bool?> answer() async {
      final snapshot = control._snapshot()._withConfirm(
        ObservationRegistry._joined(marks),
      );
      final decision = registry._asking(() => ask(snapshot, step));
      final timeout = registry.confirmationTimeout;
      return decision is Future<bool> && timeout != null
          ? await decision
                .then<bool?>((yes) => yes)
                .timeout(timeout, onTimeout: () => null)
          : await decision;
    }

    var allowed = await answer();
    if (allowed == true && first && !_disposed && control._mounted) {
      // What the list shows once it may open can be marked too.
      approved.add(step, marks);
      await registry._readMarks(control, step);
      marks = control._marksFor(step);
      if (!approved.covers(step, marks)) allowed = await answer();
    }
    if (allowed != true || _disposed) return allowed == null ? null : false;
    // The dialog that asked can take a moment to leave the page.
    bool covered() => control._mounted && control._inert?.call() == true;
    if (caller == ChangeSource.agent && covered()) {
      await registry._settle(_Look(null, null), covered);
    }
    approved.add(step, marks);
    if (control._readsMarks) await registry._readMarks(control, step);
    return !_disposed &&
        identical(registry._controlOf(change._madeOn), control) &&
        registry._target(control, step) == target &&
        approved.covers(step, control._marksFor(step));
  }

  /// [undoSource] that asks [allow] first, and returns the entries it
  /// couldn't restore. A person's edit to the same control while it asks
  /// wins, and its undo of that control fails; one to another control stays.
  Future<List<ObservedChange>> undoSourceAsync(ChangeSource source) =>
      allow == null
      ? Future.sync(() => undoSource(source))
      : registry._inTurn(() => _undoSourceAsync(source));

  Future<List<ObservedChange>> _undoSourceAsync(ChangeSource source) async {
    final keys = _newestOf(source);
    if (_disposed || _restoring != null || _asking) {
      return List.unmodifiable(keys);
    }
    final failed = <ObservedChange>[];
    final upTo = _position;
    final caller = currentChangeSource;
    var restored = false, answered = true;
    _asking = true;
    try {
      for (final change in keys) {
        final expected = _valueAt(change, _position);
        final next = _valueAt(change, _position, omit: source);
        final allowed = answered ? await _allowed(change, next, caller) : false;
        answered = answered && allowed != null;
        if (allowed != true ||
            !_restore(change, expected, next, source: caller)) {
          failed.add(change);
          continue;
        }
        restored = true;
        // Up to where it started: a person's edit since comes after.
        for (var i = 0; i < upTo && i < _entries.length; i++) {
          final e = _entries[i];
          if (e.source == source && e._alike(change) && !e.reverted) {
            _entries[i] = e.asReverted();
          }
        }
      }
    } finally {
      _asking = false;
    }
    if (restored) notifyListeners();
    return List.unmodifiable(failed);
  }

  /// [seek] that asks [allow] before each restore, and returns the entries
  /// it couldn't restore. It stops at the first one, and at a person's edit
  /// while it asks, which takes the cursor to the end.
  Future<List<ObservedChange>> seekAsync(int target) async {
    if (target < 0 || target > _entries.length) {
      throw RangeError.range(target, 0, _entries.length);
    }
    if (allow == null) {
      final from = _position;
      if (seek(target)) return const [];
      final at = _position;
      return [_entries[target < from ? at - 1 : at]];
    }
    return registry._inTurn(() => _seekAsync(target));
  }

  Future<List<ObservedChange>> _seekAsync(int target) async {
    // Steps that ran while it waited for its turn can shorten the history.
    if (target > _entries.length) return const [];
    if (_disposed || _restoring != null || _asking) return const [];
    final caller = currentChangeSource;
    _asking = true;
    try {
      while (_position != target) {
        final undo = target < _position;
        final at = _position, length = _entries.length;
        final change = _entries[undo ? at - 1 : at];
        final next = at + (undo ? -1 : 1);
        final expected = _valueAt(change, at), value = _valueAt(change, next);
        if (change.reverted) {
          _position = next;
          notifyListeners();
          continue;
        }
        if (await _allowed(change, value, caller) != true ||
            !_restore(change, expected, value, source: caller)) {
          return [change];
        }
        // A person's edit while it asked starts a new end: the restore
        // stays as a revert of its entry, and the seek ends there.
        if (_position != at || _entries.length != length) {
          final index = _entries.indexOf(change);
          if (index >= 0) _entries[index] = change.asReverted();
          notifyListeners();
          return const [];
        }
        _position = next;
        notifyListeners();
      }
      return const [];
    } finally {
      _asking = false;
    }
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
    _entry?.noteHeld();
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
    _dispose(private: offLimits);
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
      resolveRowKey: currentRowKey,
      resolveSections: () => _resolveSections?.call() ?? currentSections(),
      hidden: () => isInHiddenScope() || _hidden?.call() == true,
      resolveSecret: isInSecretScope,
      placement: this,
      offLimits: offLimits,
      confirm: confirm,
      read: () => _read(),
      actions: () => _available()
          ? {'press': (arguments) => arguments.isEmpty ? _press() : false}
          : {},
    );
  }

  void dispose() => _dispose();
  void _dispose({bool private = false}) {
    _entry?.detach(private: private);
    _entry = null;
    _identity = null;
  }
}

/// Why a component turned down a [step], said of the control called [name],
/// like a toggle group that keeps one toggle pressed. A [secret] control says
/// nothing of what it holds. Null leaves the reason to the registry.
typedef AgentRefusalReason =
    String? Function(AgentStep step, String name, bool secret);

/// What a person must approve for what else a step changes, like the member of
/// a group that it takes the place of.
typedef AgentStepConfirms = Iterable<String?> Function(AgentStep step);

/// The items a step changes beside those it names, by value, like a tree's
/// rows that check with their parent.
typedef AgentStepItems = Iterable<String> Function(AgentStep step);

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
    bool,
  )?
  _identity;
  ObservedControl? _entry;
  Map<String, AgentMethod> Function()? _extraActions;
  late T Function() _read;
  Object? Function(Object?)? _normalizeValue;
  Iterable<AgentItem> Function()? _items;
  Iterable<AgentItem>? Function()? _renderedItems;
  AgentPlaces? Function()? _places;
  Map<String, Object? Function()> Function()? _reads;
  String? Function()? _resolveLabel, _resolvePlaceholder, _resolveRow;
  List<String> Function()? _resolveSections;
  late bool Function(T) _write;
  late bool Function() _locked;
  String? Function()? _unavailable;
  bool Function()? _resolveSecret, _canReplaceSecretSelection;
  AgentRefusalReason? _explainRefusal, _limits;
  bool Function(AgentStep step)? _takes;
  AgentStepConfirms? _stepConfirms;
  AgentStepItems? _stepItems;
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
    AgentPlaces? Function()? places,

    /// Reads what [read] holds in another form, by the key a set step of
    /// [extraActions] names, like a cropper's `zoom`.
    Map<String, Object? Function()> Function()? reads,
    AgentRefusalReason? explainRefusal,
    AgentStepConfirms? stepConfirms,
    AgentStepItems? stepItems,
    String? Function()? unavailable,
    AgentRefusalReason? limits,
    bool Function(AgentStep step)? takes,
  }) {
    _entry?.noteHeld();
    _unavailable = unavailable;
    _limits = limits;
    _takes = takes;
    _stepConfirms = stepConfirms;
    _stepItems = stepItems;
    _explainRefusal = explainRefusal;
    _renderedItems = renderedItems;
    _reads = reads;
    _places = places;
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
      places != null,
    );
    if (identity == _identity) {
      _entry?.noteRecord();
      return;
    }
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
        // Whether a private value took it says what it held, so asking does.
        final asked = !restoring && _entry?.secret == true;
        if (sameObservedValue(_read(), value) ||
            _write(value) && (asked || sameObservedValue(_read(), value))) {
          return true;
        }
      } on ArgumentError {
        return false;
      }
      // A field that already holds the text, up to case and surrounding
      // spaces, took it, even when it canceled or formatted the write.
      final held = _read();
      return held is String &&
          value is String &&
          ObservationRegistry._sameValue(held, value);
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
      resolveRowKey: currentRowKey,
      places: places == null ? null : () => _places?.call(),
      placement: this,
      resolveSecret: () => isInSecretScope() || _resolveSecret?.call() == true,
      hidden: isInHiddenScope,
      canReplaceSecretSelection: canReplaceSecretSelection == null
          ? null
          : () => _canReplaceSecretSelection?.call() == true,
      explainRefusal: (step, name, secret) =>
          _explainRefusal?.call(step, name, secret),
      stepConfirms: (step) => _stepConfirms?.call(step) ?? const [],
      stepItems: (step) => _stepItems?.call(step) ?? const [],
      refuses: (step) {
        if (step.action != action || step.arguments.length != 1) return false;
        try {
          _normalizeValue?.call(step.arguments.single);
          return false;
        } on FormatException {
          return true;
        }
      },
      read: () => {key: _read()},
      reads: () => _reads?.call() ?? const {},
      items: () => _items?.call() ?? const [],
      renderedItems: () => _renderedItems?.call() ?? renderedItemMarks?.call(),
      dataPreviewLimit: dataPreviewLimit,
      unavailable: () => _unavailable?.call(),
      limits: (step, name, secret) => _limits?.call(step, name, secret),
      takes: (step) => _takes?.call(step) ?? true,
      resolveHolder: () => controller,
      locked: () => _locked(),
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
    if (value is List) {
      return value.isEmpty ? 'none' : value.map(show).join(', ');
    }
    if (value is Map) {
      return '{${value.entries.map((e) => '${e.key}: ${show(e.value)}').join(', ')}}';
    }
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
  const AppliedStageChange._(
    this.ref,
    this.key,
    this.previous,
    this.value,
    this._madeOn,
  );
  final String ref, key;

  /// What the control held before, and what it really holds after: a slider
  /// moves to its nearest step.
  final Object? previous, value;
  final _Subject _madeOn;
}

class StagedChanges {
  StagedChanges._(
    this._registry,
    Iterable<AppliedStageChange> applied,
    this._restore,
  ) : applied = List.unmodifiable(applied),
      _from = Zone.current[_registry];

  final ObservationRegistry _registry;

  /// The turn of the `allow` callback that staged this, if one did.
  final Object? _from;
  final List<AppliedStageChange> applied;
  final Future<bool> Function(AppliedStageChange) _restore;
  bool _reverted = false;

  /// Restores successful steps in reverse order. A removed or vetoing control
  /// is returned to the caller as a failed restoration.
  Future<List<AppliedStageChange>> revert() async {
    if (_reverted) return const [];
    _reverted = true;
    return _registry._inTurn(() async {
      final failed = <AppliedStageChange>[];
      for (final change in applied.reversed) {
        if (!await _restore(change)) failed.add(change);
      }
      return List.unmodifiable(failed);
    }, from: _from);
  }
}

String _setter(String key) => 'set${key[0].toUpperCase()}${key.substring(1)}';

/// Previews values using the same actions and confirmation as a normal edit.
/// Like [ObservationRegistry.act], it waits for its turn. Called from an
/// `allow` callback, like to preview what a person decides on, it runs at once.
/// Only a value the control holds can be previewed: a change that names a
/// button instead is left out, and nothing is pressed.
Future<StagedChanges> stageChanges(
  ObservationRegistry registry,
  Iterable<StagedChange> changes, {
  FutureOr<bool> Function(AgentComponent control, AgentStep step)? allow,
}) => registry._inTurn(() async {
  final applied = <AppliedStageChange>[];
  for (final change in changes) {
    final key = change.key;
    if (key.isEmpty) continue;
    final control = registry._candidates(change.ref).singleOrNull;
    if (control == null ||
        control.secret ||
        control._read?.call().containsKey(key) != true ||
        !control._methods.containsKey(_setter(key))) {
      continue;
    }
    final step = AgentStep(control.ref, _setter(key), [change.value]);
    _Subject? madeOn;
    Object? previous;
    final status = await registry._perform(
      step,
      allow: allow,
      before: (current) {
        if (current.secret) return false;
        final state = current._read?.call();
        if (state == null || !state.containsKey(key)) return false;
        previous = state[key];
        madeOn = current._subject;
        return true;
      },
    );
    final made = madeOn;
    if (made == null) continue;
    final state = control._mounted && !control.secret
        ? control._read?.call()
        : null;
    if (state == null || !state.containsKey(key)) continue;
    // A refused step can still have moved the value, like to a slider's step.
    if (status != AgentStatus.completed &&
        sameObservedValue(state[key], previous)) {
      continue;
    }
    applied.add(
      AppliedStageChange._(control.ref, key, previous, state[key], made),
    );
  }
  return StagedChanges._(registry, applied, (change) async {
    final key = change.key;
    final made = registry._controlOf(change._madeOn);
    if (made == null) return false;
    return await registry._perform(
          AgentStep(made.ref, _setter(key), [change.previous]),
          allow: allow,
          reverting: true,
          before: (control) {
            if (control.secret || !control._subject.same(change._madeOn)) {
              return false;
            }
            final state = control._read?.call();
            return state != null &&
                state.containsKey(key) &&
                sameObservedValue(state[key], change.value);
          },
        ) ==
        AgentStatus.completed;
  });
});
