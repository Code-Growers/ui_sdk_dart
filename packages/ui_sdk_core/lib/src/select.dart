import 'dart:async';
import 'dart:convert';
import 'hidden_options.dart';
import 'agent_string_list.dart';
import 'change_request.dart';
import 'async_options.dart';
import 'controller.dart';
import 'list_composition.dart';
import 'observation.dart';
import 'action.dart'
    show PopupOpenSignal, popupResultFuture, popupSessionResult;
import 'dialog.dart';
import 'text_match.dart';
import 'typeahead.dart';
import 'ranked_groups.dart';

class SelectOption {
  const SelectOption(
    this.value,
    this.label, {
    this.disabled = false,
    this.group,
    this.keywords = const [],
    this.confirm,
  });
  final String value, label;
  final String? group;
  final List<String> keywords;
  final bool disabled;

  /// What a person must approve before an agent chooses or drops this option, like "Gives full access".
  final String? confirm;

  /// Copies an option collection and checks that every value is nonempty and unique.
  static List<SelectOption> validatedList(Iterable<SelectOption> items) {
    final list = List<SelectOption>.unmodifiable(items);
    final keys = list.map((o) => o.value).toSet();
    if (keys.length != list.length || keys.contains('')) {
      throw ArgumentError('Expected unique, nonempty option values.');
    }
    return list;
  }

  AgentItem get agentItem =>
      AgentItem(value, label, disabled: disabled, confirm: confirm);
}

/// Projects domain objects to stable form values while preserving the original
/// objects for consumers of selection changes.
class SelectCollection<T> {
  factory SelectCollection(
    Iterable<T> items, {
    required String Function(T) itemToValue,
    required String Function(T) itemToLabel,
    bool Function(T)? isDisabled,
    String? Function(T)? itemToGroup,
    List<String> Function(T)? itemToKeywords,
    String? Function(T)? itemToConfirm,
  }) {
    final values = <String, T>{}, options = <SelectOption>[];
    for (final item in items) {
      final key = itemToValue(item);
      if (key.isEmpty || values.containsKey(key)) {
        throw ArgumentError.value(
          key,
          'itemToValue',
          'Expected a unique nonempty value',
        );
      }
      values[key] = item;
      options.add(
        SelectOption(
          key,
          itemToLabel(item),
          disabled: isDisabled?.call(item) ?? false,
          group: itemToGroup?.call(item),
          keywords: itemToKeywords?.call(item) ?? const [],
          confirm: itemToConfirm?.call(item),
        ),
      );
    }
    return SelectCollection._(
      Map.unmodifiable(values),
      List.unmodifiable(options),
    );
  }
  SelectCollection._(this.byValue, this.options);
  final Map<String, T> byValue;
  final List<SelectOption> options;
}

typedef OptionGroup = ({String? label, List<SelectOption> options});

/// Consecutive groups retain the collection's navigation and submission order.
Iterable<OptionGroup> optionGroups(Iterable<SelectOption> options) sync* {
  String? label;
  var members = <SelectOption>[];
  for (final option in options) {
    if (option.group != label && members.isNotEmpty) {
      yield (label: label, options: members);
      members = <SelectOption>[];
    }
    label = option.group;
    members.add(option);
  }
  if (members.isNotEmpty) yield (label: label, options: members);
}

/// A list or group action that participates in option navigation. Its key is
/// never included in the selected values, form fields or search result count.
class SelectAllOption extends SelectOption {
  SelectAllOption._(
    super.value,
    super.label,
    this._covered, {
    required this.checked,
    required this.indeterminate,
    required super.disabled,
    super.group,
  });

  final bool checked, indeterminate;
  final Set<String> _covered;

  List<String> toggledValues(List<String> selected) => checked
      ? selected.where((value) => !_covered.contains(value)).toList()
      : [
          ...{...selected, ..._covered},
        ];
}

/// The select-all part of a multiple Select or Combobox: the row whose key a
/// [SelectAllOption] in the list carries. [group] names the group it covers,
/// or is null for the whole list. It reads as [checked] once every enabled
/// item it covers is selected and [indeterminate] while only some are, like a
/// checkbox over the items. It's [disabled] while nothing it covers can be
/// chosen, or while choosing them all would pass `maxSelected`. [press]
/// selects the items it covers, or unselects them once they all are, keeping
/// the rest of the selection.
typedef ListSelectAllState = ({
  String id,
  String label,
  String? group,
  bool checked,
  bool indeterminate,
  bool active,
  bool disabled,
  void Function() press,
  void Function() highlight,
});

List<SelectOption> buildSelectRows(
  List<SelectOption> matches, {
  required List<String> selected,
  required Iterable<String> optionKeys,
  String? selectAllLabel,
  String Function(String group)? groupSelectAllLabel,
  int? maxSelected,
  bool Function(SelectOption)? isDisabled,
}) {
  if (selectAllLabel == null && groupSelectAllLabel == null) return matches;
  final taken = optionKeys.toSet();
  final selectedSet = selected.toSet();
  SelectAllOption action(
    String label,
    String? group,
    Iterable<SelectOption> items,
  ) {
    var key = group == null
        ? '__select-all__'
        : '__select-all__:${Uri.encodeComponent(group)}';
    while (!taken.add(key)) {
      key += '~';
    }
    final covered = {
      for (final item in items)
        if (!(isDisabled?.call(item) ?? item.disabled)) item.value,
    };
    final count = covered.where(selectedSet.contains).length;
    final checked = covered.isNotEmpty && count == covered.length;
    return SelectAllOption._(
      key,
      label,
      covered,
      group: group,
      checked: checked,
      indeterminate: count > 0 && !checked,
      disabled:
          covered.isEmpty ||
          (!checked &&
              maxSelected != null &&
              selected.length + covered.length - count > maxSelected),
    );
  }

  final groups = <String, List<SelectOption>>{};
  if (groupSelectAllLabel != null) {
    for (final item in matches) {
      if (item.group case final name?) (groups[name] ??= []).add(item);
    }
  }
  return [
    if (selectAllLabel != null) action(selectAllLabel, null, matches),
    for (final section in optionGroups(matches)) ...[
      if (section.label case final name? when groupSelectAllLabel != null)
        if (groups.remove(name) case final items?)
          action(groupSelectAllLabel(name), name, items),
      ...section.options,
    ],
  ];
}

/// Ranks each consecutive option group and every ungrouped option independently.
List<SelectOption> rankOptions(
  Iterable<SelectOption> options,
  num Function(SelectOption) score,
) {
  final groups = [
    for (final section in optionGroups(options))
      if (section.label == null)
        for (final option in section.options) [option]
      else
        section.options,
  ];
  return [for (final section in rankGroups(groups, score)) ...section];
}

/// Formats the selected options for a compact trigger or accessible value.
String selectValueLabel(
  Iterable<String> labels, {
  int? maxLabels,
  String Function(int remaining)? getMoreLabel,
  String Function(List<String> labels)? formatList,
  String? locale,
}) {
  if (maxLabels == null) return labels.join(', ');
  final items = labels.toList();
  final cap = maxLabels.clamp(0, items.length);
  final shown = [
    ...items.take(cap),
    if (cap < items.length)
      getMoreLabel?.call(items.length - cap) ?? '${items.length - cap} more',
  ];
  if (formatList != null) return formatList(List.unmodifiable(shown));
  return joinConjunction(shown, locale: locale);
}

/// Joins [items] with "and" in [locale]'s words, like `Intl.ListFormat` with
/// the conjunction type. English, which the default count is in, is the
/// default, so a page in another language still reads in one language.
/// A language without its own entry joins in English.
String joinConjunction(List<String> items, {String? locale}) {
  final language = (locale ?? 'en').split(RegExp('[-_]')).first.toLowerCase();
  if (items.length < 2) return items.join();
  final last = items.last;
  final head = items.take(items.length - 1);
  // Spanish writes "e" before a word that starts with an "i" sound.
  String spanish() {
    final word = last.toLowerCase();
    final e =
        (word.startsWith('i') || word.startsWith('hi')) &&
        !word.startsWith('hie') &&
        !word.startsWith('hia');
    return e ? 'e' : 'y';
  }

  final (String separator, String? and, bool serial) = switch (language) {
    'en' => (', ', 'and', true),
    'es' => (', ', spanish(), false),
    'fr' => (', ', 'et', false),
    'de' => (', ', 'und', false),
    'it' => (', ', 'e', false),
    'pt' => (', ', 'e', false),
    'nl' => (', ', 'en', false),
    'sv' => (', ', 'och', false),
    'da' || 'nb' || 'no' || 'nn' => (', ', 'og', false),
    'fi' => (', ', 'ja', false),
    'pl' => (', ', 'i', false),
    'cs' || 'sk' => (', ', 'a', false),
    'ru' || 'uk' => (', ', 'и', false),
    'ja' => ('、', null, false),
    'zh' => ('、', '和', false),
    _ => (', ', 'and', true),
  };
  if (and == null) return items.join(separator);
  if (language == 'zh') return '${head.join(separator)}$and$last';
  if (items.length == 2) return '${items.first} $and $last';
  return '${head.join(separator)}${serial ? ',' : ''} $and $last';
}

enum SelectReason {
  itemPress,
  typeahead,
  clear,
  reset,
  imperative,
  input,

  /// The browser restored the form state it saved, as on going back to the page.
  restore,
}

/// The keys a list saved as its form state, as a JSON list of strings. A
/// browser's autofill restores a plain value, like "5", which selects nothing.
/// A single value keeps only the first key.
List<String> savedFormKeys(String saved, {required bool multiple}) {
  Object? parsed;
  try {
    parsed = jsonDecode(saved);
  } on FormatException {
    return const [];
  }
  if (parsed is! List) return const [];
  final keys = [
    for (final key in parsed)
      if (key is String && key.isNotEmpty) key,
  ];
  return List.unmodifiable(multiple ? keys.toSet() : keys.take(1));
}

/// Single or multiple selection in an ordered collection. Open-list navigation is
/// provisional until choose() commits an enabled option.
class SelectController with ControllerNotifications, HiddenOptions {
  SelectController(
    Iterable<SelectOption> items, {
    String? initial,
    Iterable<String> initialValues = const [],
    this.multiple = false,
    this.selectAllLabel,
    this.groupSelectAllLabel,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.loop = true,
    this.onChange,
    this.controlled = false,
    bool? controlledOpen,
    bool initialOpen = false,
    String? controlledQuery,
    String initialQuery = '',
    Iterable<SelectOption>? emptyItems,
    this.filter,
    this.score,
    this.onOpenChange,
    this.onQueryChange,
    this.onHighlight,
    this.dismissible = true,
    this.onDismissAttempt,
    Iterable<String>? resetValues,
    String Function(String value)? valueToLabel,
  }) : _valueToLabel = valueToLabel,
       _options = SelectOption.validatedList(items),
       _emptyItems = emptyItems == null
           ? null
           : SelectOption.validatedList(emptyItems),
       _controlsOpen = controlledOpen != null,
       _controlsQuery = controlledQuery != null,
       _query = controlledQuery ?? initialQuery {
    final start = {...initialValues, ?initial};
    if ((!multiple && start.length > 1) ||
        !start.every((v) => _resolve(v)?.disabled == false)) {
      throw ArgumentError.value(start, 'initialValues');
    }
    _values = List.unmodifiable(start);
    _initial = resetValues == null
        ? _values
        : List.unmodifiable(resetValues.toSet());
    if (controlledOpen ?? initialOpen) _applyOpen(true);
  }

  List<SelectOption> _options;
  List<SelectOption> get options => _options;
  List<SelectOption>? _emptyItems;
  final bool controlled;
  final bool _controlsOpen, _controlsQuery, dismissible;
  final bool Function(SelectOption, String)? filter;

  /// Overrides [filter] with an app-defined search ranking. Positive scores match.
  final num Function(SelectOption, String)? score;
  final void Function(ValueChange<bool, PopupReason>)? onOpenChange;
  final void Function(QueryChange<SelectReason>)? onQueryChange;
  final void Function(String? value, int index)? onHighlight;
  final void Function(PopupReason)? onDismissAttempt;
  String _query;
  String? _composingFrom;
  String get query => _query;
  String get filterQuery => _composingFrom ?? query;
  AsyncOptions<SelectOption>? _source;
  List<SelectOption>? _lastItems;
  final _external = ExternalOptionState();
  AsyncOptionsStatus get status => _source?.status ?? _external.status;
  Object? get loadError => _source == null ? _external.error : _source!.error;
  bool get hasMore => _source?.hasMore ?? _external.hasMore;

  /// Supplies the status of an app-managed option request. An attached source
  /// owns its own loading state and pagination.
  void syncStatus(
    AsyncOptionsStatus status, {
    Object? error,
    FutureOr<void> Function()? loadMore,
  }) {
    if (_external.sync(status, error, loadMore) && _source == null) {
      notifyListeners();
    }
  }

  @override
  void notifyListeners() {
    _external.searched(query);
    super.notifyListeners();
  }

  Future<void> loadMore() =>
      _source?.loadMore() ??
      _external.loadMore((query, visible.length), () {
        if (_source == null) notifyListeners();
      });

  Future<void> reload() async => _source?.reload();
  void bindSource(AsyncOptions<SelectOption>? source) {
    _source?.removeListener(_sourceChanged);
    _source = source;
    _lastItems = null;
    source?.addListener(_sourceChanged);
    _sourceChanged();
  }

  void _sourceChanged() {
    final items = _source?.items;
    if (items != null && !identical(items, _lastItems)) {
      _lastItems = items;
      replaceOptions(items);
    } else {
      notifyListeners();
    }
  }

  void dispose() {
    _settle(PopupReason.unmount);
    _source?.removeListener(_sourceChanged);
    _source = null;
  }

  List<SelectOption> get visible {
    final text = filterQuery;
    if (text.trim().isEmpty) return isOpen ? _emptyItems ?? options : options;
    if (_source != null) return options;
    if (score case final custom?) {
      return rankOptions(options, (o) => custom(o, text));
    }
    final needle = foldText(text.trim());
    return options
        .where(
          (o) =>
              filter?.call(o, text) ??
              itemMatchesNeedle(o.label, o.keywords, needle),
        )
        .toList();
  }

  final String? selectAllLabel;
  final String Function(String group)? groupSelectAllLabel;

  /// Navigable options including any configured select-all actions.
  List<SelectOption> get listRows => _rowsFor(_values);
  List<SelectOption> _rowsFor(List<String> selected) => multiple
      ? buildSelectRows(
          visible,
          selected: selected,
          optionKeys: _byValue.keys,
          isDisabled: (option) =>
              option.disabled || _byValue[option.value]?.disabled != false,
          selectAllLabel: selectAllLabel,
          groupSelectAllLabel: groupSelectAllLabel,
        )
      : visible;

  Iterable<SelectOption> get formOptions => _byValue.values;

  final _queryRequest = ChangeRequest(), _valueRequest = ChangeRequest();
  late final _latestQuery = LatestValue<String>(() => _query);
  late final _latestValues = LatestValue<List<String>>(() => _values);
  late final _latestOpen = LatestValue<bool>(() => _open);

  /// Whether the last controlled change in this tick asked for it open, and
  /// [isOpen] otherwise. A trigger's press builds on it.
  bool get latestOpen => _latestOpen.value;

  /// Changes the search text. Returns whether the change went through.
  bool setQuery(String query, {bool composing = false}) {
    final held = _composingFrom;
    final commit = held != null && !composing;
    if (_latestQuery.value == query && !commit) return false;
    final event = QueryChange(query, SelectReason.input, composing: composing);
    _composingFrom = composing ? held ?? _query : null;
    final accepted = _queryRequest.run(
      () {
        onQueryChange?.call(event);
        return !event.cancelled || commit && query == _query;
      },
      () {
        if (!_controlsQuery || commit && _query == query) {
          _applyQuery(query, composing, commit: commit);
        } else {
          _latestQuery.ask(query);
        }
      },
    );
    if (!accepted) _composingFrom = held;
    if (_controlsQuery || !accepted) notifyListeners();
    return accepted;
  }

  void endComposition(String text) {
    if (_composingFrom != null) setQuery(text);
  }

  void syncQuery(String query, {bool composing = false}) {
    if (!_controlsQuery) return;
    final hold =
        composing || _queryRequest.isRequesting && _composingFrom != null;
    _queryRequest.sync(() {
      _latestQuery.clear();
      final commit = _composingFrom != null && !hold;
      _composingFrom = hold ? _composingFrom ?? _query : null;
      _applyQuery(query, hold, commit: commit);
    });
  }

  void _applyQuery(String query, bool composing, {bool commit = false}) {
    final changed = _query != query;
    _query = query;
    if (!composing) {
      if (_source?.query != query) _source?.setQuery(query);
      if (changed || commit) {
        _searchPlacedHighlight = isOpen;
        _repairActive();
      }
    }
    if (changed || commit) notifyListeners();
  }

  void _repairActive() {
    if (!isOpen) return;
    final enabled = _enabled;
    if (!_searchPlacedHighlight && enabled.any((o) => o.value == active)) {
      return;
    }
    _searchPlacedHighlight |= query.isNotEmpty;
    _highlight(enabled.firstOrNull?.value);
  }

  /// Keeps committed labels and the initial form value available across pages.
  void replaceOptions(Iterable<SelectOption> items) {
    _options = SelectOption.validatedList(items);
    _syncOptions();
  }

  /// Supplies a separate list, such as recent choices, while the open search
  /// is empty. Pass null to resume showing the main collection.
  void replaceEmptyOptions(Iterable<SelectOption>? items) {
    _emptyItems = items == null ? null : SelectOption.validatedList(items);
    _syncOptions();
  }

  Map<String, SelectOption> _optionLookup() => {
    for (final option in <SelectOption>[...?_emptyItems, ..._options])
      option.value: option,
  };

  void _syncOptions() {
    final lookup = _optionLookup();
    for (final key in {..._initial, ..._values}) {
      final old = _byValue[key];
      if (old != null) lookup.putIfAbsent(key, () => old);
    }
    _byValue = lookup;
    _repairActive();
    notifyListeners();
  }

  late var _byValue = _optionLookup();

  /// The label of a value outside the items, like a saved choice whose item
  /// hasn't loaded. Without it, a value has to be one of the options.
  String Function(String value)? get valueToLabel => _valueToLabel;
  String Function(String value)? _valueToLabel;

  /// Re-read labels after the owner updates, including when a stable callback
  /// now reads a name that was previously unavailable.
  void updateValueLabels(String Function(String)? mapper) {
    _valueToLabel = mapper;
    if (mapper == null) return;
    final actual = _optionLookup();
    var changed = false;
    for (final key in _values) {
      if (actual.containsKey(key)) continue;
      final label = mapper(key);
      if (label == _byValue[key]?.label) continue;
      _byValue[key] = SelectOption(key, label, confirm: _byValue[key]?.confirm);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  // An option for a value, made from [valueToLabel] when it isn't one of the
  // items. Kept like a value whose item left, so its label stays.
  SelectOption? _resolve(String value) {
    final known = _byValue[value];
    if (known != null || valueToLabel == null || value.isEmpty) return known;
    return _byValue[value] = SelectOption(value, valueToLabel!(value));
  }

  final bool multiple, disabled, readOnly, required, loop;
  final void Function(ValueChange<List<String>, SelectReason>)? onChange;
  late final List<String> _initial;
  late List<String> _values;
  List<SelectOption> get _enabled => _enabledIn(listRows);
  List<SelectOption> _enabledIn(List<SelectOption> rows) => rows
      .where(
        (o) =>
            !o.disabled &&
            (o is SelectAllOption || _byValue[o.value]?.disabled == false),
      )
      .toList();
  String? _active;
  bool _searchPlacedHighlight = false;
  bool _open = false;
  bool get isOpen => _open;
  PopupReason? _requestedOpener, _openingReason;

  /// The accepted reason for the current opening, including owner-controlled opens.
  PopupReason? get openingReason => _openingReason;
  bool get hasChoices =>
      !disabled &&
      (_source != null ||
          isOpen ||
          options.any((o) => !o.disabled) ||
          (_emptyItems?.any(
                (o) => !o.disabled && _byValue[o.value]?.disabled == false,
              ) ??
              false));
  bool get invalid => !disabled && required && _values.isEmpty;
  String? get active => _active;
  String? get selected => _values.firstOrNull;
  List<String> get selectedValues => _values;
  List<SelectOption> get selectedOptions => [
    for (final v in _values) _byValue[v]!,
  ];
  bool isSelected(String value) => _values.contains(value);

  /// Opens the list. The result settles with how it closed: at once with
  /// [reason] when the opening is refused, or never opens because [signal] is
  /// already cancelled; cancelling [signal] later closes it.
  Future<PopupResult<void>> open({
    PopupReason reason = PopupReason.imperative,
    PopupOpenSignal? signal,
  }) {
    if (signal?.cancelled == true) return PopupResult.cancelledOpening<void>();
    if (!latestOpen && hasChoices && !readOnly) _requestOpen(true, reason);
    final session = _session;
    if (session == null) {
      return popupResultFuture(
        Future.value(
          PopupResult<void>(reason, null, source: currentChangeSource),
        ),
      );
    }
    return popupSessionResult(
      session,
      signal: signal,
      requestClose: () =>
          withChangeSource(ChangeSource.programmatic, () => dismiss()),
    );
  }

  Completer<PopupResult<void>>? _session;
  PopupReason? _closingReason;
  void _settle(PopupReason reason) {
    final session = _session;
    _session = null;
    if (session != null && !session.isCompleted) {
      session.complete(
        PopupResult<void>(reason, null, source: currentChangeSource),
      );
    }
  }

  void dismiss({PopupReason reason = PopupReason.imperative}) {
    if (!latestOpen) return;
    if (!dismissible &&
        const {
          PopupReason.escapeKey,
          PopupReason.outsidePress,
          PopupReason.focusOut,
          PopupReason.swipe,
          PopupReason.back,
        }.contains(reason)) {
      // Focus leaving is refused silently: it isn't an attempt to dismiss.
      if (reason != PopupReason.focusOut) onDismissAttempt?.call(reason);
      return;
    }
    _requestOpen(false, reason);
  }

  final _disclosureRequest = ChangeRequest();
  void _requestOpen(bool next, PopupReason reason) {
    final event = ValueChange(next, reason);
    _disclosureRequest.run(
      () {
        onOpenChange?.call(event);
        return !event.cancelled;
      },
      () {
        if (next) {
          _requestedOpener = reason;
          _closingReason = null;
          _session ??= Completer<PopupResult<void>>();
        } else {
          _closingReason = reason;
        }
        if (!_controlsOpen) {
          _applyOpen(next);
          return;
        }
        _latestOpen.ask(next);
        if (!next && !_open) {
          // Closed before the owner opened it: the opening won't come.
          _requestedOpener = _closingReason = null;
          _settle(reason);
        }
      },
    );
  }

  void syncOpen(bool open) {
    if (_controlsOpen) {
      _disclosureRequest.sync(() {
        _latestOpen.clear();
        if (!open) _requestedOpener = null;
        if (isOpen != open) _applyOpen(open);
      });
    }
  }

  void _applyOpen(bool next) {
    _typeahead.reset();
    _composingFrom = null;
    _open = next;
    _openingReason = next ? _requestedOpener ?? PopupReason.imperative : null;
    _requestedOpener = null;
    _searchPlacedHighlight = next && query.isNotEmpty;
    if (next) {
      _session ??= Completer<PopupResult<void>>();
    } else {
      final reason = _closingReason ?? PopupReason.imperative;
      _closingReason = null;
      _settle(reason);
    }
    if (next) {
      if (_source case final source? when source.query != _query) {
        source.setQuery(_query);
      }
      final items = _enabled.where((option) => option is! SelectAllOption);
      final chosen = _searchPlacedHighlight
          ? null
          : items.where((option) => isSelected(option.value)).firstOrNull;
      _highlight((chosen ?? items.firstOrNull)?.value);
    } else {
      _highlight(null);
      if (_query.isNotEmpty) {
        final event = QueryChange('', SelectReason.reset);
        onQueryChange?.call(event);
        if (!event.cancelled && !_controlsQuery) _query = '';
      }
    }
    notifyListeners();
  }

  void _highlight(String? value) {
    if (_active == value) return;
    _active = value;
    onHighlight?.call(
      value,
      value == null ? -1 : visible.indexWhere((o) => o.value == value),
    );
  }

  void highlight(String value) {
    if (isOpen && _enabled.any((o) => o.value == value)) _setActive(value);
  }

  void _setActive(String? value) {
    if (_active == value) return;
    _searchPlacedHighlight = false;
    _highlight(value);
    notifyListeners();
  }

  List<SelectOption> _stops(String? from) =>
      reachableOptions(_enabled, (option) => option.value, from);

  void step(int delta) {
    if (!isOpen) return;
    final enabled = _stops(active);
    if (enabled.isEmpty) return;
    _typeahead.reset();
    final index = enabled.indexWhere((o) => o.value == active);
    if (index < 0) {
      _setActive((delta < 0 ? enabled.last : enabled.first).value);
      return;
    }
    if (delta > 0 && index == enabled.length - 1 && hasMore) {
      if (status == AsyncOptionsStatus.idle) loadMore();
      return;
    }
    _setActive(
      enabled[loop
              ? (index + delta) % enabled.length
              : (index + delta).clamp(0, enabled.length - 1)]
          .value,
    );
  }

  void boundary({required bool last}) {
    if (!hasChoices || readOnly || _enabled.isEmpty) return;
    if (!isOpen) open(reason: PopupReason.triggerPress);
    if (!isOpen) return;
    _typeahead.reset();
    final enabled = _stops(active);
    if (enabled.isEmpty) return;
    _setActive((last ? enabled.last : enabled.first).value);
  }

  void choose(String? value) {
    if (disabled || readOnly || value == null) return;
    final held = _latestValues.value;
    final item = _enabledIn(
      _rowsFor(held),
    ).where((option) => option.value == value).firstOrNull;
    if (item == null) return;
    if (item is SelectAllOption) {
      _setValues(item.toggledValues(held), SelectReason.itemPress);
      return;
    }
    final next = multiple
        ? (held.contains(value)
              ? held.where((v) => v != value)
              : [...held, value])
        : [value];
    _setValues(next, SelectReason.itemPress, close: !multiple);
  }

  /// Commit the active option on Alt+ArrowUp. Multiple selection retains its
  /// current values and closes the popup.
  void chooseAndClose() {
    if (!isOpen || disabled || readOnly) return;
    if (multiple || active == null) {
      dismiss(reason: PopupReason.itemPress);
    } else {
      choose(active);
    }
  }

  void syncValues(Iterable<String> values) {
    final next = List<String>.unmodifiable(values.toSet());
    if ((!multiple && next.length > 1) ||
        !next.every((v) => _resolve(v) != null)) {
      throw ArgumentError.value(values, 'values');
    }
    _valueRequest.sync(() {
      _latestValues.clear();
      _values = next;
      notifyListeners();
    });
  }

  Map<String, AgentMethod> observationActions() => {
    'setOpen': (args) {
      if (args.length != 1 || args.single is! bool) return false;
      if (args.single == true) {
        open();
      } else {
        dismiss();
      }
      return isOpen == args.single;
    },
    'setQuery': (args) {
      if (args.length != 1 || args.single is! String) return false;
      setQuery(args.single as String);
      return query == args.single;
    },
    'clear': (args) =>
        args.isEmpty &&
        (selectedValues.isEmpty || clear() && selectedValues.isEmpty),
    'setValue': (args) {
      if (args.length != 1) return false;
      final raw = args.single;
      final values = raw == null
          ? const <String>[]
          : agentChoiceValues(
              raw,
              formOptions.map((option) => option.agentItem),
            );
      if (values == null) return false;
      bool applied() =>
          values.length == selectedValues.length &&
          values.indexed.every((e) => selectedValues[e.$1] == e.$2);
      return applied() || setValues(values) && applied();
    },
  };

  /// Selects [values]. A disabled or read-only select refuses. Returns
  /// whether the value changed.
  bool setValues(Iterable<String> values) =>
      !disabled && !readOnly && _setValues(values, SelectReason.imperative);
  bool clear() => !disabled && !readOnly && _setValues([], SelectReason.clear);
  bool reset() => _setValues(_initial, SelectReason.reset, close: true);

  /// Selects [keys] the browser restored into the form, as a native select
  /// takes them: a disabled or read-only select too. A key whose item hasn't
  /// arrived holds its place under its key, or [valueToLabel]'s label, until
  /// it does. A write a change callback makes meanwhile wins over the restore.
  /// Returns whether the value changed.
  bool restore(Iterable<String> keys) {
    final next = List<String>.unmodifiable(
      multiple ? keys.toSet() : keys.take(1),
    );
    if (next.any((v) => v.isEmpty || _resolve(v)?.disabled == true) ||
        next.length == _values.length &&
            next.indexed.every((item) => item.$2 == _values[item.$1])) {
      return false;
    }
    final before = _values;
    final event = ValueChange(next, SelectReason.restore);
    onChange?.call(event);
    if (event.cancelled || !identical(before, _values)) return false;
    for (final key in next) {
      _byValue.putIfAbsent(key, () => SelectOption(key, key));
    }
    if (!controlled) _values = next;
    notifyListeners();
    return true;
  }

  bool _setValues(
    Iterable<String> values,
    SelectReason reason, {
    bool close = false,
  }) {
    final next = List<String>.unmodifiable(values.toSet());
    final held = _latestValues.value;
    if ((!multiple && next.length > 1) ||
        !next.every(
          (v) =>
              _resolve(v)?.disabled == false ||
              reason == SelectReason.itemPress && held.contains(v),
        )) {
      return false;
    }
    final changed =
        next.length != held.length ||
        next.indexed.any((item) => item.$2 != held[item.$1]);
    if (changed) {
      final event = ValueChange(next, reason);
      if (!_valueRequest.run(
        () {
          onChange?.call(event);
          return !event.cancelled;
        },
        () {
          if (controlled) {
            _latestValues.ask(next);
          } else {
            _values = next;
          }
        },
      )) {
        return false;
      }
    }
    final closed = close && isOpen;
    if (closed) {
      dismiss(
        reason: reason == SelectReason.itemPress
            ? PopupReason.itemPress
            : PopupReason.imperative,
      );
    }
    if (changed && (!closed || isOpen)) notifyListeners();
    return changed || (closed && !isOpen);
  }

  final _typeahead = Typeahead();

  /// A space can extend a recent prefix before it is used to activate.
  bool continueWithSpace(
    Duration elapsed, {
    String Function(SelectOption)? labelForSearch,
  }) {
    if (!_typeahead.active(elapsed)) return false;
    if (type(' ', elapsed, labelForSearch: labelForSearch)) return true;
    _typeahead.reset();
    return false;
  }

  /// Elapsed time is supplied by the renderer so search is deterministic.
  bool type(
    String character,
    Duration elapsed, {
    String Function(SelectOption)? labelForSearch,
  }) {
    if (!hasChoices ||
        readOnly ||
        (!isOpen && multiple) ||
        character.runes.length != 1) {
      return false;
    }
    final from = isOpen ? active : _latestValues.value.firstOrNull;
    final enabled = _stops(from);
    final current = enabled.indexWhere((o) => o.value == from);
    final match = _typeahead.search<SelectOption>(
      character,
      enabled,
      current,
      labelForSearch ?? (o) => o.label,
      elapsed,
    );
    if (match == null) return false;
    if (isOpen) {
      _setActive(match.value);
    } else {
      _setValues([match.value], SelectReason.typeahead);
    }
    return true;
  }
}
