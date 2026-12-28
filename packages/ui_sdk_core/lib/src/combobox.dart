import 'dart:async';
import 'hidden_options.dart';
import 'action.dart';
import 'agent_string_list.dart';
import 'async_options.dart';
import 'change_request.dart';
import 'change_source.dart' show resolveChangeSource;
import 'observation.dart';
import 'text_match.dart';
import 'controller.dart';
import 'list_composition.dart';
import 'select.dart';
import 'listbox.dart';
import 'list_input_step.dart';
import 'suggestion_reason.dart';

export 'suggestion_reason.dart';

enum SuggestionFilter { contains, startsWith, fuzzy, none }

/// Automatic highlighting for a combobox with or without a search query.
enum ComboboxAutoHighlight { none, whileTyping, always, selected }

/// How an opening of a suggestion list ended.
typedef SuggestionResult = ({SuggestionReason reason, ChangeSource source});

/// Shared query filtering and virtual focus. The two controls differ in what
/// a commit means: Combobox stores option values, Autocomplete stores text.
abstract class SuggestionsController
    with ControllerNotifications, HiddenOptions {
  SuggestionsController(
    Iterable<SelectOption> options, {
    this.filter = SuggestionFilter.contains,
    this.autoHighlight = true,
    this.loop = true,
    String? controlledQuery,
    bool initialOpen = false,
    bool? controlledOpen,
    this.dismissible = true,
    this.onOpenChange,
    this.onDismissAttempt,
    this.score,
    Iterable<SelectOption>? emptyItems,
    this.onHighlight,
    this.disabled = false,
    this.readOnly = false,
    this.onQueryChange,
  }) : _controlsQuery = controlledQuery != null,
       _query = controlledQuery ?? '',
       _open = controlledOpen ?? initialOpen,
       _controlledOpen = controlledOpen != null,
       _emptyItems = emptyItems == null
           ? null
           : SelectOption.validatedList(emptyItems),
       _options = SelectOption.validatedList(options);
  List<SelectOption>? _emptyItems;
  List<SelectOption>? get emptyItems => _emptyItems;
  List<SelectOption> _options;
  List<SelectOption> get options => _options;
  List<SelectOption> get selectedOptions => const [];
  AsyncOptions<SelectOption>? _source;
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
    _external.searched(_filterText);
    super.notifyListeners();
  }

  Future<void> loadMore() =>
      _source?.loadMore() ??
      _external.loadMore((_filterText, visible.length), () {
        if (_source == null) notifyListeners();
      });

  Future<void> reload() async => _source?.reload();

  /// The caller owns the source and may reuse it after detaching.
  void bindSource(AsyncOptions<SelectOption>? source) {
    _source?.removeListener(_sourceChanged);
    _source = source;
    source?.addListener(_sourceChanged);
    _sourceChanged();
  }

  void dispose() {
    _settleSession(SuggestionReason.unmount);
    _source?.removeListener(_sourceChanged);
    _source = null;
  }

  Completer<SuggestionResult>? _session;
  void _settleSession(SuggestionReason reason) {
    final session = _session;
    _session = null;
    if (session != null && !session.isCompleted) {
      session.complete((reason: reason, source: currentChangeSource));
    }
  }

  /// Opens the list. The result settles with how it closed: at once with
  /// [reason] when the opening is refused, or never opens because [signal] is
  /// already cancelled; cancelling [signal] later closes it.
  Future<SuggestionResult> open({
    SuggestionReason reason = SuggestionReason.imperative,
    PopupOpenSignal? signal,
  }) {
    if (signal?.cancelled == true) {
      return Future.value((
        reason: SuggestionReason.imperative,
        source: resolveChangeSource(programmatic: true),
      ));
    }
    _show(reason);
    final session = _session;
    if (session == null) {
      return Future.value((reason: reason, source: currentChangeSource));
    }
    return popupSessionResult(
      session,
      signal: signal,
      requestClose: () => withChangeSource(
        ChangeSource.programmatic,
        () => dismiss(imperative: true),
      ),
    );
  }

  List<SelectOption>? _lastItems;
  void _sourceChanged() {
    final items = _source?.items;
    if (items != null && !identical(items, _lastItems)) {
      replaceOptions(items);
    } else {
      notifyListeners();
    }
    _lastItems = items;
  }

  void replaceOptions(Iterable<SelectOption> items) {
    _options = SelectOption.validatedList(items);
    _syncOptions();
  }

  /// Changes the suggestions shown for an empty query. Null restores the main list.
  void replaceEmptyOptions(Iterable<SelectOption>? items) {
    _emptyItems = items == null ? null : SelectOption.validatedList(items);
    _syncOptions();
  }

  void _syncOptions() {
    optionsChanged(selectedOptions);
    _settleHighlight(fresh: false);
    notifyListeners();
  }

  void optionsChanged(List<SelectOption> retained) {}

  final bool loop;
  final double Function(SelectOption, String)? score;
  final void Function(String? value, int index)? onHighlight;
  final SuggestionFilter filter;

  /// Whether typing highlights a match, so Enter chooses it: the option whose
  /// label is the text, or else the first one.
  final bool autoHighlight;
  final bool disabled, readOnly;
  final void Function(QueryChange<SuggestionReason>)? onQueryChange;
  final bool _controlsQuery;
  final _queryRequest = ChangeRequest();
  late final _latestQuery = LatestValue<String>(() => _query);
  String _query, _filterText = '';
  String? _composingFrom;

  /// Text currently used to filter and announce results.
  String get filterQuery => _composingFrom ?? _filterText;
  final bool _controlledOpen, dismissible;
  final void Function(ValueChange<bool, SuggestionReason>)? onOpenChange;
  final void Function(SuggestionReason)? onDismissAttempt;
  bool _open;
  int _closeRevision = 0;
  void _applyOpen(bool next) {
    if (_open && !next) _closeRevision++;
    _open = next;
    if (next) {
      _session ??= Completer<SuggestionResult>();
    } else {
      _settleSession(_closeReason ?? SuggestionReason.imperative);
    }
  }

  final _openRequest = ChangeRequest();
  late final _latestOpen = LatestValue<bool>(() => _open);

  /// Whether the last controlled change in this tick asked for it open, and
  /// [isOpen] otherwise. A trigger's press builds on it.
  bool get latestOpen => _latestOpen.value;
  SuggestionReason? _closeReason;
  bool _restoreOnChoose = false;
  bool? _highlightLastOnOpen;
  bool _openFromEdit = false;

  void syncOpen(bool next) {
    if (!_controlledOpen) return;
    _openRequest.sync(() {
      _latestOpen.clear();
      if (!next) {
        _highlightLastOnOpen = null;
        _openFromEdit = false;
      }
      if (_open == next) return;
      _applyOpen(next);
      if (next) {
        _applyOpeningHighlight();
      } else {
        // Closed by the owner's prop alone, the text reverts as imperative.
        if (_closeReason != SuggestionReason.choose || _restoreOnChoose) {
          _settleDismiss(SuggestionReason.imperative);
        } else {
          _highlight(null);
        }
      }
      _closeReason = null;
      notifyListeners();
    });
  }

  bool _requestOpen(
    bool next,
    SuggestionReason reason, {
    bool? highlightLast,
    bool restoreOnChoose = false,
  }) {
    if (latestOpen == next) return true;
    if (next && (disabled || readOnly)) return false;
    return _openRequest.run(
      () {
        final event = ValueChange(next, reason);
        onOpenChange?.call(event);
        return !event.cancelled;
      },
      () {
        _openFromEdit = next && reason == SuggestionReason.input;
        _highlightLastOnOpen = next ? highlightLast : null;
        _closeReason = next ? null : reason;
        _restoreOnChoose = restoreOnChoose;
        if (next) _session ??= Completer<SuggestionResult>();
        if (!_controlledOpen) {
          _applyOpen(next);
          return;
        }
        _latestOpen.ask(next);
        if (!next && !_open) {
          // Closed before the owner opened it: the opening won't come.
          _closeReason = null;
          _settleSession(reason);
        }
      },
    );
  }

  String? _active;
  bool get isOpen => _open;
  String get query => _query;
  String? get active => _active;
  List<String> get selected;
  bool get multiple => false;
  bool blocked(SelectOption o) => o.disabled || disabled;

  /// Whether keys and the pointer pass over a row. A row the selection limit
  /// blocks can't be chosen but stays reachable.
  bool unreachable(SelectOption o) => o.disabled || disabled;
  List<SelectOption> get visible {
    final text = filterQuery.trim(), term = foldText(text);
    // The empty list shows while the input is empty, not while it shows the
    // chosen label with nothing typed to filter by.
    if (text.isEmpty) return (query.isEmpty ? emptyItems : null) ?? options;
    if (score != null || filter == SuggestionFilter.fuzzy) {
      return rankOptions(
        options,
        (option) =>
            score?.call(option, filterQuery) ??
            fuzzyItemScore(option.label, option.keywords, text),
      );
    }
    return options
        .where(
          (o) => switch (filter) {
            SuggestionFilter.startsWith => itemMatchesNeedle(
              o.label,
              o.keywords,
              term,
              startsWith: true,
            ),
            SuggestionFilter.contains => itemMatchesNeedle(
              o.label,
              o.keywords,
              term,
            ),
            _ => true,
          },
        )
        .toList(growable: false);
  }

  List<SelectOption> get listRows => visible;

  // The text a person typed last. Text set from code highlights no match, so
  // text counts as typed only while it's still this one.
  String? _typedText;
  bool get _queryTyped => _typedText != null && query == _typedText;
  String _typedPart(String text) => text;

  // Whether the owner hasn't answered the text a person typed yet.
  bool _typingAsked = false;

  /// The option whose label is the text, or else the first one that can be
  /// chosen.
  SelectOption? get _bestMatch {
    final enabled = visible.where((o) => !blocked(o));
    final text = foldText(filterQuery.trim());
    return enabled.where((o) => foldText(o.label) == text).firstOrNull ??
        enabled.firstOrNull;
  }

  String? get _typingHighlight =>
      autoHighlight && _queryTyped ? _bestMatch?.value : null;

  void _settleHighlight({bool fresh = true}) {
    if (fresh || !visible.any((o) => !blocked(o) && o.value == active)) {
      _highlight(isOpen ? _typingHighlight : null);
    }
  }

  bool _automaticallyPlaced = false;
  void _highlight(String? key, {bool automatic = false}) {
    if (_active != key || automatic) _automaticallyPlaced = automatic;
    if (_active == key) return;
    _active = key;
    onHighlight?.call(
      key,
      key == null ? -1 : visible.indexWhere((o) => o.value == key),
    );
  }

  /// The suggestion being chosen, reported with the text it puts in place.
  SelectOption? _choosing;

  bool _acceptText(
    String text,
    SuggestionReason reason, {
    bool composing = false,
  }) {
    final held = _composingFrom;
    final commit =
        reason == SuggestionReason.input && held != null && !composing;
    _composingFrom = composing ? held ?? _filterText : null;
    final typed = _typedText;
    if (reason == SuggestionReason.input) _typedText = _typedPart(text);
    if (text == _latestQuery.value && !commit) return true;
    if (reason != SuggestionReason.input &&
        reason != SuggestionReason.navigate) {
      _typedText = null;
    }
    _superseding = null;
    final accepted = _queryRequest.run(
      () {
        final change = QueryChange(
          text,
          reason,
          composing: composing,
          item: reason == SuggestionReason.choose ? _choosing : null,
        );
        onQueryChange?.call(change);
        return !change.cancelled || commit && text == _query;
      },
      () {
        if (!_controlsQuery) return;
        _latestQuery.ask(text);
        _typingAsked = reason == SuggestionReason.input;
      },
    );
    // Text the owner set from inside onQueryChange replaces the typed text.
    if (_superseding case final next?) {
      _superseding = null;
      _composingFrom = null;
      _setQuery(next, SuggestionReason.imperative);
      return false;
    }
    if (!accepted) {
      _composingFrom = held;
      _typedText = typed;
    }
    return accepted;
  }

  String? _superseding;

  void syncQuery(String next, {bool composing = false}) {
    if (!_controlsQuery) return;
    final hold =
        composing || _queryRequest.isRequesting && _composingFrom != null;
    _queryRequest.sync(() {
      final before = (_filterText, _composingFrom);
      final answersTyping = _typingAsked;
      _typingAsked = false;
      _latestQuery.clear();
      _composingFrom = hold ? _composingFrom ?? _filterText : null;
      _query = _filterText = next;
      ownerTextChanged(next);
      if (answersTyping) _typingAnswered();
      _source?.setQuery(_filterText, composing: _composingFrom != null);
      if (_composingFrom == null) {
        // An owner that passes the same text again leaves the highlight.
        _settleHighlight(
          fresh:
              this is! ComboboxController &&
              (answersTyping || before != (_filterText, null)),
        );
      }
      notifyListeners();
    });
  }

  void ownerTextChanged(String next) {}
  void _typingAnswered() {}

  bool edit(String text, {bool composing = false}) {
    if (disabled ||
        readOnly ||
        !_acceptText(text, SuggestionReason.input, composing: composing)) {
      return false;
    }
    if (!_controlsQuery) _query = text;
    _finishEdit(query, composing);
    return true;
  }

  void _finishEdit(String typed, bool composing) {
    _filterText = typed;
    _requestOpen(true, SuggestionReason.input);
    _source?.setQuery(typed, composing: composing);
    if (!composing) _settleHighlight();
    notifyListeners();
  }

  /// Releases the held search when the IME commits without another text edit.
  void endComposition(String text) {
    if (_composingFrom != null) edit(text);
  }

  void show() => _show(SuggestionReason.imperative);

  /// Press the adjacent trigger, or open at an edge with a combobox arrow key.
  void pressTrigger({bool? highlightLast}) {
    if (disabled || readOnly) return;
    if (highlightLast != null && (isOpen || this is! ComboboxController)) {
      return;
    }
    if (latestOpen) {
      dismiss(reason: SuggestionReason.triggerPress);
    } else {
      _show(SuggestionReason.triggerPress, highlightLast: highlightLast);
    }
  }

  String get _popupSearch => multiple ? query : '';

  void _syncPopupFilter() {
    final search = _popupSearch;
    _filterText = search;
    final source = _source;
    if (source != null && source.query != search) {
      source.setQuery(search);
    }
  }

  bool _preferOpeningHighlight(bool? last) => false;

  void _applyOpeningHighlight() {
    final last = _highlightLastOnOpen;
    final fromEdit = _openFromEdit;
    _highlightLastOnOpen = null;
    _openFromEdit = false;
    if (!fromEdit) _syncPopupFilter();
    if (_composingFrom != null) return;
    if (fromEdit || _preferOpeningHighlight(last)) {
      _settleHighlight();
    } else if (last != null) {
      final enabled = listRows.where((option) => !unreachable(option));
      _highlight((last ? enabled.lastOrNull : enabled.firstOrNull)?.value);
    } else {
      _highlight(null);
    }
  }

  void _show(SuggestionReason reason, {bool? highlightLast}) {
    if (latestOpen || disabled || readOnly) return;
    if (!_requestOpen(true, reason, highlightLast: highlightLast)) return;
    if (!_controlledOpen) _applyOpeningHighlight();
    notifyListeners();
  }

  String get textOnDismiss;
  void dismiss({
    bool escape = false,
    bool imperative = false,
    SuggestionReason reason = SuggestionReason.dismiss,
  }) {
    if (!latestOpen) return;
    final closeReason = imperative
        ? SuggestionReason.imperative
        : escape
        ? SuggestionReason.escapeKey
        : reason;
    if (!dismissible &&
        const {
          SuggestionReason.dismiss,
          SuggestionReason.escapeKey,
          SuggestionReason.focusOut,
          SuggestionReason.outsidePress,
          SuggestionReason.swipe,
          SuggestionReason.back,
        }.contains(closeReason)) {
      // Focus leaving is refused silently: it isn't an attempt to dismiss.
      if (closeReason != SuggestionReason.focusOut) {
        onDismissAttempt?.call(closeReason);
      }
      return;
    }
    if (!_requestOpen(false, closeReason, restoreOnChoose: true) || isOpen) {
      return;
    }
    if (!_controlledOpen) {
      _settleDismiss();
      notifyListeners();
    }
  }

  void _settleDismiss([SuggestionReason fallback = SuggestionReason.dismiss]) {
    afterDismiss();
    final text = textOnDismiss;
    final reason = _closeReason ?? fallback;
    if (_acceptText(text, reason) && !_controlsQuery) _query = text;
    _highlight(null);
    _syncPopupFilter();
  }

  void afterDismiss() {}
  Object? get formValue;
  bool get hasValue;
  bool get showClearButton =>
      !disabled && !readOnly && (hasValue || query.isNotEmpty);
  bool clear();
  bool pressClear() => clear();
  void reset();
  bool applyValue(Object? next);
  bool _applyAgentValue(Object? input) => applyValue(input);

  /// Writes an agent's value, resolving option labels like an observed view.
  bool applyAgentValue(Object? input) => _applyAgentValue(input);

  /// The options an agent can choose, the empty-search ones included.
  Iterable<AgentItem> get agentItems {
    final listed = {for (final option in options) option.value};
    return {
      for (final option in [...?emptyItems, ...options])
        option.value: AgentItem(
          option.value,
          option.label,
          disabled: blocked(option),
          confirm: option.confirm,
          // One only the empty query lists shows only while the query is.
          suggestion: !listed.contains(option.value),
        ),
    }.values;
  }

  Iterable<SelectOption> get _agentOptions => [...?emptyItems, ...options];

  /// The option an agent's step names by its value or its one label.
  SelectOption? agentOption(String target) {
    final known = {for (final option in _agentOptions) option.value: option};
    return known[AgentItem.resolve(
      known.values.map((option) => option.agentItem),
      target,
    )?.value];
  }

  /// What a person must approve for an agent's [step] beside the marks of
  /// [agentItems].
  Iterable<String?> agentConfirms(AgentStep step) => const [];

  bool setQuery(String text) => _setQuery(text, SuggestionReason.imperative);
  bool _setQuery(String text, SuggestionReason reason) {
    if (!_controlsQuery &&
        _queryRequest.isRequesting &&
        !disabled &&
        !readOnly) {
      _superseding = text;
      return true;
    }
    if (disabled || readOnly || text == _latestQuery.value) return false;
    if (!_acceptText(text, reason)) return false;
    if (!_controlsQuery) _query = text;
    _filterText = query;
    _source?.setQuery(query);
    _settleHighlight();
    notifyListeners();
    return true;
  }

  void bindObservation(
    ValueObservationBinding<Object?> binding,
    ObservationRegistry? registry, {
    required String label,
    String? Function()? resolvePlaceholder,
    bool Function()? resolveSecret,
    List<String> Function()? resolveSections,
    bool Function()? unavailable,
  }) {
    binding.bind(
      registry,
      this,
      component: this is AutocompleteController ? 'autocomplete' : 'combobox',
      dataPreviewLimit: agentDataPreviewLimit,
      key: 'value',
      items: () => agentItems,
      stepConfirms: agentConfirms,
      action: 'setValue',
      label: label,
      resolvePlaceholder: resolvePlaceholder,
      resolveSecret: resolveSecret,
      resolveSections: resolveSections,
      read: () => formValue,
      locked: () => disabled || readOnly || unavailable?.call() == true,
      write: applyValue,
      extraActions: () => {
        'setValue': (args) => args.length == 1 && _applyAgentValue(args.single),
        'setOpen': (args) {
          if (args.length != 1 || args.single is! bool) return false;
          if (args.single == true) {
            show();
          } else {
            dismiss(imperative: true);
          }
          return isOpen == args.single;
        },
        'clear': (args) => args.isEmpty && clear(),
        if (this is ComboboxController)
          'setQuery': (args) =>
              args.length == 1 &&
              args.single is String &&
              (query == args.single ||
                  setQuery(args.single as String) && query == args.single),
      },
    );
  }

  bool choose(String value);

  /// Sets virtual focus to a visible enabled suggestion. Null clears it.
  bool highlight(String? value) {
    if (!isOpen || value == active) return false;
    if (value != null &&
        !listRows.any((o) => o.value == value && !unreachable(o))) {
      return false;
    }
    _highlight(value);
    notifyListeners();
    return true;
  }

  /// Highlights the hovered suggestion without changing the editor text.
  void hover(String value) {
    if (!disabled && !readOnly) highlight(value);
  }

  void navigated(SelectOption option) {}
  void move(int delta, {bool edge = false}) {
    if (disabled || readOnly) return;
    if (!_open) show();
    if (!_open) return;
    final enabled = reachableOptions(
      listRows.where((o) => !unreachable(o)),
      (option) => option.value,
      active,
    );
    if (enabled.isEmpty) return;
    final index = enabled.indexWhere((o) => o.value == active);
    if (!edge && delta > 0 && index == enabled.length - 1 && hasMore) {
      if (status == AsyncOptionsStatus.idle) loadMore();
      return;
    }
    final next = edge
        ? (delta > 0 ? enabled.last : enabled.first)
        : index < 0
        ? (delta < 0 ? enabled.last : enabled.first)
        : enabled[loop && delta.abs() == 1
              ? (index + delta) % enabled.length
              : (index + delta).clamp(0, enabled.length - 1)];
    _highlight(next.value);
    navigated(next);
    // Reaching the last row asks for the next page before the user steps past it.
    if (delta > 0 &&
        identical(next, enabled.last) &&
        hasMore &&
        status == AsyncOptionsStatus.idle) {
      loadMore();
    }
    notifyListeners();
  }

  bool handleKey(
    String key, {
    bool alt = false,
    bool meta = false,
    bool control = false,
    bool shift = false,
    bool apple = false,
  }) {
    if (disabled || readOnly) return false;
    if (alt && key == 'ArrowDown' && !isOpen) {
      show();
      return true;
    }
    final step = listInputStep(
      key,
      apple: apple,
      control: control,
      meta: meta,
      alt: alt,
      shift: shift,
    );
    if (step != null) {
      if (!isOpen && (step.edge || step.delta.abs() != 1)) return false;
      if (!isOpen) {
        _show(SuggestionReason.navigate, highlightLast: step.delta < 0);
        return true;
      }
      move(step.delta, edge: step.edge);
      return true;
    }
    return _handleEditorAction(key, alt: alt, shift: shift);
  }

  bool _handleEditorAction(
    String key, {
    required bool alt,
    required bool shift,
  }) {
    if (!isOpen) return false;
    if (key == 'Escape' || alt && key == 'ArrowUp') {
      dismiss(escape: key == 'Escape');
      return true;
    }
    if (key == 'Tab') {
      dismiss(reason: SuggestionReason.focusOut);
      return false;
    }
    if (key == 'Enter' && active != null) return choose(active!);
    return false;
  }
}

/// Number of leading chips that fit beside an editor and its overflow label.
int comboboxChipsThatFit({
  required double available,
  required List<double?> widths,
  required double overflow,
  required double reserve,
  double gap = 0,
}) {
  var used = 0.0, fits = 0;
  for (var index = 0; index < widths.length; index++) {
    final width = widths[index];
    // Expose an unmeasured chip only after every preceding chip fits.
    if (width == null) return fits == index ? index + 1 : fits;
    used += (index == 0 ? 0 : gap) + width;
    if (fits == index && used + gap + overflow + gap + reserve <= available) {
      fits++;
    }
  }
  final allFit = widths.isEmpty || used + gap + reserve <= available;
  return allFit ? widths.length : fits;
}

/// Committed selection and its display text for a combobox value part.
typedef ComboboxValue = ({Object? value, List<String> labels, String label});

/// A command row for creating an item from the current editor text.
class ComboboxCreateOption extends SelectOption {
  ComboboxCreateOption._(
    super.value,
    super.label,
    this.query,
    this.error, {
    required this.pending,
  }) : super(disabled: pending);
  final String query;
  final bool pending;
  final Object? error;
}

class ComboboxController extends SuggestionsController {
  /// Typing highlights a match, so Enter chooses it, unless [autoHighlight] is
  /// false. With [allowCustomValue] it's off by default, so Enter keeps the
  /// typed text. [autoHighlightMode] wins over [autoHighlight].
  ComboboxController(
    super.options, {
    Iterable<String> initial = const [],
    Iterable<String>? resetValues,
    this.multiple = false,
    this.maxSelected,
    this.selectAllLabel,
    this.groupSelectAllLabel,
    this.keepQuery = false,
    this.allowCustomValue = false,
    this.onCreate,
    this.createLabel,
    this.createMinLength = 1,
    this.controlled = false,
    String? initialQuery,
    super.controlledQuery,
    bool? autoHighlight,
    ComboboxAutoHighlight? autoHighlightMode,
    super.loop,
    super.initialOpen,
    super.controlledOpen,
    super.dismissible,
    super.onOpenChange,
    super.onDismissAttempt,
    super.score,
    super.emptyItems,
    super.onHighlight,
    super.filter,
    super.disabled,
    super.readOnly,
    super.onQueryChange,
    this.onChange,
  }) : _mode =
           autoHighlightMode ??
           (autoHighlight ?? !allowCustomValue
               ? ComboboxAutoHighlight.whileTyping
               : ComboboxAutoHighlight.none) {
    _selection = ListboxController(
      _knownOptions(initial),
      initial: initial,
      controlled: controlled,
      multiple: multiple,
      preserveSelectionOrder: true,
      disabled: disabled,
      readOnly: readOnly,
      onChange: onChange,
    );
    if (maxSelected != null &&
        (maxSelected! < 1 || initial.length > maxSelected!)) {
      throw ArgumentError.value(maxSelected);
    }
    _initial = List.unmodifiable(resetValues ?? _selection.value);
    _initialOptions = List.unmodifiable(selectedOptions);
    if (!_controlsQuery) _query = initialQuery ?? textOnDismiss;
    _filterText = _controlsQuery ? query : initialQuery ?? '';
    if (isOpen) {
      _active = _typingHighlight;
      _automaticallyPlaced = _active != null;
    }
  }

  ComboboxAutoHighlight _mode;
  ComboboxAutoHighlight get autoHighlightMode => _mode;
  set autoHighlightMode(ComboboxAutoHighlight mode) {
    if (_mode == mode) return;
    _mode = mode;
    _settleHighlight(fresh: false);
    notifyListeners();
  }

  @override
  bool get autoHighlight => _mode != ComboboxAutoHighlight.none;

  @override
  String? get _typingHighlight {
    if (!autoHighlight) return null;
    if (filterQuery.isNotEmpty) {
      if (_mode != ComboboxAutoHighlight.always && !_queryTyped) return null;
      return _bestMatch?.value ?? (!createPending ? createOption?.value : null);
    }
    if (_mode == ComboboxAutoHighlight.whileTyping) return null;
    final enabled = visible.where((option) => !blocked(option));
    final selectedValues = selected.toSet();
    final chosen = enabled
        .where((option) => selectedValues.contains(option.value))
        .firstOrNull;
    return (chosen ??
            (_mode == ComboboxAutoHighlight.always
                ? enabled.firstOrNull
                : null))
        ?.value;
  }

  @override
  bool _preferOpeningHighlight(bool? last) =>
      _mode == ComboboxAutoHighlight.always ||
      (_mode == ComboboxAutoHighlight.selected && _typingHighlight != null) ||
      (last != true && _typingHighlight != null);

  @override
  void _settleHighlight({bool fresh = true}) {
    if (!isOpen) {
      _highlight(null);
      return;
    }
    // Each of these filters the whole list, so they run only when needed.
    bool kept() =>
        active != null &&
        listRows.any((o) => o.value == active && !unreachable(o));
    final target = _typingHighlight;
    if (target != null && (fresh || _automaticallyPlaced || !kept())) {
      _highlight(target, automatic: true);
    } else if (_automaticallyPlaced || !kept()) {
      _highlight(null);
    }
  }

  Map<String, SelectOption> get _choices => {
    for (final item in [...?emptyItems, ...options]) item.value: item,
  };
  Iterable<SelectOption> _knownOptions(Iterable<String> keys) {
    final byValue = _choices;
    // An owner-held value may arrive before its items; its key is its label until then.
    if (allowCustomValue || controlled) {
      for (final key in keys.where((key) => key.isNotEmpty)) {
        byValue.putIfAbsent(key, () => SelectOption(key, key));
      }
    }
    return byValue.values;
  }

  late ListboxController _selection;
  final void Function(ValueChange<List<String>, ListboxReason>)? onChange;
  @override
  List<SelectOption> get selectedOptions {
    final lookup = {
      for (final option in _selection.options) option.value: option,
    };
    return [for (final key in selected) lookup[key]!];
  }

  String? _valueLocale;

  /// The page language a renderer read once a part bound. The value's labels
  /// join in English, like the server's, until then, and in it after.
  String? get valueLocale => _valueLocale;
  void setValueLocale(String? locale) {
    if (_valueLocale == locale) return;
    _valueLocale = locale;
    notifyListeners();
  }

  ComboboxValue describeValue({
    int? maxLabels,
    String Function(int remaining)? getMoreLabel,
    String Function(List<String> labels)? formatList,
    String? locale,
  }) {
    final labels = List<String>.unmodifiable(
      selectedOptions.map((option) => option.label),
    );
    return (
      value: formValue,
      labels: labels,
      label: selectValueLabel(
        labels,
        maxLabels: maxLabels,
        getMoreLabel: getMoreLabel,
        formatList: formatList,
        locale: locale ?? _valueLocale,
      ),
    );
  }

  @override
  void optionsChanged(List<SelectOption> retained) {
    final byValue = _choices;
    if (_deletedSelection case final option?) {
      byValue.putIfAbsent(option.value, () => option);
    }
    final initial = selected;
    // A restored key's item arrived: its label shows without a query change.
    final arrived = _restoredKeys.where(byValue.containsKey).toSet();
    _restoredKeys.removeAll(arrived);
    // Keep committed labels and values while a different result page is shown.
    for (final o in retained) {
      final option = byValue.putIfAbsent(o.value, () => o);
      if (option.disabled) {
        byValue[o.value] = SelectOption(
          o.value,
          option.label,
          group: option.group,
          keywords: option.keywords,
          confirm: option.confirm,
        );
      }
    }
    _selection = ListboxController(
      byValue.values,
      initial: initial,
      controlled: controlled,
      multiple: multiple,
      preserveSelectionOrder: true,
      disabled: disabled,
      readOnly: readOnly,
      onChange: onChange,
    );
    if (!_controlsQuery && !isOpen && !multiple) {
      if (selected.any(arrived.contains)) {
        _query = textOnDismiss;
      } else {
        _showValueLabel();
      }
    }
  }

  // Restored keys still waiting for their items, held under their key.
  final _restoredKeys = <String>{};

  /// Selects [keys] the browser restored into the form, as a native control
  /// takes them: a disabled or read-only combobox too. A key whose item hasn't
  /// arrived holds its place under its key until it does, and its label then
  /// shows without a query change. A write a change callback makes meanwhile
  /// wins over the restore. Returns whether the value changed.
  bool restore(Iterable<String> keys) {
    final values = (multiple ? keys.toSet() : keys.take(1)).toList();
    if (!_validSize(values)) return false;
    final known = {for (final o in _selection.options) o.value: o};
    if (values.any((key) => key.isEmpty || known[key]?.disabled == true)) {
      return false;
    }
    final waiting = values.where((key) => !known.containsKey(key)).toSet();
    if (waiting.isNotEmpty) {
      _selection.replaceOptions([
        ...known.values,
        for (final key in waiting) SelectOption(key, key),
      ]);
    }
    if (!_selection.restore(values)) {
      final held = selected.toSet();
      if (waiting.any((key) => !held.contains(key))) {
        _selection.replaceOptions(
          _selection.options.where(
            (o) => !waiting.contains(o.value) || held.contains(o.value),
          ),
        );
      }
      return false;
    }
    _restoredKeys.addAll(waiting);
    _deletedSelection = null;
    if (!_controlsQuery && !multiple) _query = textOnDismiss;
    notifyListeners();
    return true;
  }

  /// Puts the selected label in the editor after the owner changes the value
  /// or its items, and reports the new text as an imperative query change.
  void _showValueLabel() {
    final label = textOnDismiss;
    if (label == _query) return;
    _query = label;
    onQueryChange?.call(QueryChange(label, SuggestionReason.imperative));
  }

  @override
  final bool multiple;
  final bool keepQuery, allowCustomValue, controlled;

  @override
  void ownerTextChanged(String next) {
    // An owner echoing the selected label should preserve the full list.
    if (!multiple && !_dirty && next == textOnDismiss) _filterText = '';
  }

  bool _dirty = false;
  SelectOption? _deletedSelection;
  late final List<String> _initial;
  late final List<SelectOption> _initialOptions;
  @override
  Object? get formValue => multiple ? selected : selected.firstOrNull;
  @override
  bool get hasValue => selected.isNotEmpty;
  @override
  bool clear() => _clear(SuggestionReason.imperative);
  @override
  bool pressClear() => _clear(SuggestionReason.clearPress);

  bool _clear(SuggestionReason reason) {
    if (disabled || readOnly) return false;
    final selected = _held.isNotEmpty;
    if (selected) {
      final dirty = _dirty;
      // The clear request owns the editor change, including its reason and veto.
      _dirty = true;
      final accepted = _selection.setValue(
        [],
        reason: reason == SuggestionReason.clearPress
            ? ListboxReason.clearPress
            : ListboxReason.imperative,
      );
      if (!accepted || hasValue) {
        _dirty = dirty;
        return false;
      }
    }
    _dirty = false;
    _deletedSelection = null;
    final cleared = _setQuery('', reason);
    if (selected && !cleared) notifyListeners();
    return selected || cleared;
  }

  @override
  void reset() {
    _deletedSelection = null;
    _dirty = false;
    final known = {for (final o in _selection.options) o.value: o};
    for (final initial in _initialOptions) {
      known.putIfAbsent(initial.value, () => initial);
    }
    if (known.length != _selection.options.length) {
      _selection.replaceOptions(known.values);
    }
    _writeValue(_initial, guarded: false);
    if (!_controlsQuery) _query = multiple ? '' : textOnDismiss;
    _syncPopupFilter();
    _highlight(null);
    notifyListeners();
  }

  // One that a search or the owner took off the list can still be chosen or
  // held.
  @override
  Iterable<SelectOption> get _agentOptions => [
    ..._selection.options,
    ...super._agentOptions,
  ];

  /// The marks of the options [step] picks or takes out. An option keeps its
  /// mark after a search or the owner replaced the list it came from.
  @override
  Iterable<String?> agentConfirms(AgentStep step) {
    if (step.action != 'setValue' && step.action != 'clear') return const [];
    final changed = {
      ...selected,
      for (final argument in step.arguments) ...?_agentValues(argument),
    };
    return [
      for (final option in _selection.options)
        if (changed.contains(option.value)) option.confirm,
    ];
  }

  List<String>? _agentValues(Object? input) => agentChoiceValues(
    input,
    _selection.options.map((option) => option.agentItem),
    allowCustomValue: allowCustomValue,
  );

  @override
  bool _applyAgentValue(Object? input) {
    if (input == null) return applyValue(null);
    final values = _agentValues(input);
    return values != null && applyValue(values);
  }

  @override
  bool applyValue(Object? next) {
    final values = next == null ? const <String>[] : agentStringList(next);
    if (values == null || !_validSize(values)) return false;
    return _selection.matchesValue(values) ||
        setValue(values) && _selection.matchesValue(values);
  }

  final int? maxSelected;
  final String? selectAllLabel;
  final String Function(String group)? groupSelectAllLabel;

  /// Enables a create row. The owner can add and select the new option in this callback.
  final FutureOr<void> Function(String query)? onCreate;
  final String Function(String query)? createLabel;
  final int createMinLength;
  final _creation = ButtonAction();
  final _pendingAnnouncements = PendingAnnouncements();
  bool _disposed = false;
  bool get hasCreate => onCreate != null || createLabel != null;
  bool get createPending => _creation.pending;
  Object? get createError => _creation.error;
  bool get announceCreatePending => _pendingAnnouncements.active;

  ComboboxCreateOption? get createOption {
    if (!hasCreate ||
        disabled ||
        readOnly ||
        _composingFrom != null ||
        (!multiple && !_dirty)) {
      return null;
    }
    final text = query.trim();
    if (text.isEmpty || text.length < createMinLength) return null;
    final term = foldText(text);
    if (options.any((o) => foldText(o.label) == term)) return null;
    var key = '__create__';
    final used = _selection.options.map((o) => o.value).toSet();
    while (used.contains(key)) {
      key += '~';
    }
    return ComboboxCreateOption._(
      key,
      createLabel?.call(text) ?? 'Create “$text”',
      text,
      createError,
      pending: createPending,
    );
  }

  /// Requests creation once. The current text and popup session are captured
  /// so a delayed result cannot erase a newer edit or close a reopened popup.
  bool create() {
    final row = createOption;
    if (row == null || _creation.running || _disposed) return false;
    final requested = query, session = _closeRevision;
    void finish() {
      if (_disposed) return;
      if (!multiple) {
        if (session == _closeRevision) dismiss(reason: SuggestionReason.choose);
      } else if (!keepQuery && query == requested) {
        _setQuery('', SuggestionReason.choose);
      }
    }

    _creation.press(
      () {
        final result = onCreate?.call(row.query);
        if (result is Future<void>) return result.then((_) => finish());
        finish();
      },
      changed: () {
        if (_disposed) return;
        _pendingAnnouncements.update('create', createPending, notifyListeners);
        notifyListeners();
      },
    );
    return true;
  }

  @override
  List<SelectOption> get listRows => _rowsFor(selected);
  List<SelectOption> _rowsFor(List<String> values) {
    final matches = visible;
    final rows = multiple
        ? buildSelectRows(
            matches,
            selected: values,
            optionKeys: _selection.options.map((o) => o.value),
            selectAllLabel: selectAllLabel,
            groupSelectAllLabel: groupSelectAllLabel,
            maxSelected: maxSelected,
          )
        : matches;
    final create = createOption;
    return create == null ? rows : [...rows, create];
  }

  @override
  List<String> get selected => _selection.value;

  // The values the next command builds on.
  List<String> get _held => _selection.latestValue;
  @override
  String get textOnDismiss => multiple
      ? (keepQuery ? query : '')
      : selectedOptions.firstOrNull?.label ?? '';
  @override
  bool blocked(SelectOption o) => _blockedBy(o, selected);
  bool _blockedBy(SelectOption o, List<String> values) =>
      super.blocked(o) ||
      o is! SelectAllOption &&
          o is! ComboboxCreateOption &&
          multiple &&
          maxSelected != null &&
          values.length >= maxSelected! &&
          !values.contains(o.value);
  bool _remember(Iterable<String> keys, {bool owner = false}) {
    final known = {for (final o in _selection.options) o.value: o};
    for (final key in keys) {
      if (key.isEmpty || known[key]?.disabled == true) return false;
      if (!known.containsKey(key)) {
        if (!allowCustomValue && !(owner && controlled)) return false;
        known[key] = SelectOption(key, key);
      }
    }
    if (known.length != _selection.options.length) {
      _selection.replaceOptions(known.values);
    }
    return true;
  }

  bool _validSize(List<String> values) =>
      (multiple || values.length <= 1) &&
      (maxSelected == null || values.length <= maxSelected!) &&
      values.toSet().length == values.length;

  bool setValue(Iterable<String> raw) => _writeValue(raw, guarded: true);

  // A form reset reaches a disabled or read-only control, as it does a
  // native one, so it skips the guard a person's or owner's write has.
  bool _writeValue(Iterable<String> raw, {required bool guarded}) {
    final values = raw.toList();
    if (guarded && (disabled || readOnly) ||
        !_validSize(values) ||
        !_remember(values)) {
      return false;
    }
    if (!_selection.setValue(
      values,
      reason: guarded ? ListboxReason.imperative : ListboxReason.reset,
    )) {
      return false;
    }
    _deletedSelection = null;
    if (!_controlsQuery && !multiple) _query = textOnDismiss;
    notifyListeners();
    return true;
  }

  void syncValue(Iterable<String> raw) {
    final values = raw.toList();
    if (!_validSize(values) || !_remember(values, owner: true)) {
      throw ArgumentError.value(values);
    }
    _selection.syncValue(values);
    if (values.isNotEmpty) _deletedSelection = null;
    if (!_controlsQuery && !multiple && !_dirty) _showValueLabel();
    notifyListeners();
  }

  /// Edits the input's text. Pass [searching] when the input searches
  /// instead of showing the value, like one in the popup that a trigger
  /// opens: deleting its text then keeps the selection.
  @override
  bool edit(String text, {bool composing = false, bool searching = false}) {
    final before = _dirty;
    _dirty = true;
    _searching = searching;
    try {
      if (super.edit(text, composing: composing)) return true;
    } finally {
      _searching = false;
    }
    _dirty = before;
    return false;
  }

  bool _searching = false;

  @override
  void _finishEdit(String typed, bool composing) {
    final value = _held.firstOrNull;
    if (!multiple && !_searching && typed.isEmpty && value != null) {
      final option = _selection.options.firstWhere((o) => o.value == value);
      if (_selection.setValue([], reason: ListboxReason.inputChange)) {
        _deletedSelection = option;
      }
    }
    super._finishEdit(typed, composing);
  }

  bool _custom() {
    final text = query.trim();
    if (!allowCustomValue || !_dirty || text.isEmpty || disabled || readOnly) {
      return false;
    }
    final held = _held;
    final next = multiple ? [...held, if (!held.contains(text)) text] : [text];
    if (!_validSize(next) || !_remember(next)) return false;
    if (!held.contains(text) && !_selection.setValue(next)) return false;
    _dirty = false;
    final visibleText = multiple && keepQuery ? query : textOnDismiss;
    if (_acceptText(visibleText, SuggestionReason.choose) && !_controlsQuery) {
      _query = visibleText;
    }
    _syncPopupFilter();
    _highlight(null);
    return true;
  }

  @override
  void afterDismiss() {
    final deleted = _deletedSelection;
    _deletedSelection = null;
    if (!multiple &&
        !_custom() &&
        _dirty &&
        _held.isEmpty &&
        _closeReason == SuggestionReason.escapeKey &&
        deleted != null &&
        _remember([deleted.value])) {
      _selection.setValue([deleted.value], reason: ListboxReason.escapeKey);
    }
    _dirty = false;
  }

  @override
  bool choose(String value) {
    final held = _held;
    final option = _rowsFor(held).where((o) => o.value == value).firstOrNull;
    if (option == null || _blockedBy(option, held) || readOnly) return false;
    if (option is ComboboxCreateOption) return create();
    if (option is SelectAllOption) {
      final accepted = _selection.setValue(
        option.toggledValues(held),
        reason: ListboxReason.itemPress,
      );
      if (accepted) {
        _settleHighlight(fresh: false);
        notifyListeners();
      }
      return accepted;
    }
    final next = multiple
        ? (held.contains(value)
              ? held.where((v) => v != value).toList()
              : [...held, value])
        : [value];
    final text = multiple ? (keepQuery ? query : '') : option.label;
    if (!_acceptText(text, SuggestionReason.choose)) return false;
    if ((multiple || !held.contains(value)) &&
        !_selection.setValue(next, reason: ListboxReason.itemPress)) {
      return false;
    }
    _deletedSelection = null;
    _dirty = false;
    if (!_controlsQuery) {
      _query = controlled && !multiple ? textOnDismiss : text;
    }
    _syncPopupFilter();
    if (multiple) {
      _settleHighlight(fresh: false);
    } else {
      _requestOpen(false, SuggestionReason.choose);
      _highlight(null);
    }
    notifyListeners();
    return true;
  }

  final _removalListeners = <void Function(String)>{};
  void addChipRemovalListener(void Function(String label) listener) =>
      _removalListeners.add(listener);
  void removeChipRemovalListener(void Function(String label) listener) =>
      _removalListeners.remove(listener);

  @override
  void dispose() {
    _disposed = true;
    _pendingAnnouncements.clear();
    _removalListeners.clear();
    super.dispose();
  }

  bool remove(String value) {
    if (!multiple) return false;
    final held = _held;
    final option = held.contains(value)
        ? _selection.options.where((o) => o.value == value).firstOrNull
        : null;
    if (option == null ||
        !_selection.setValue(
          held.where((v) => v != value),
          reason: ListboxReason.removePress,
        )) {
      return false;
    }
    notifyListeners();
    for (final listener in _removalListeners.toList()) {
      if (_removalListeners.contains(listener)) listener(option.label);
    }
    return true;
  }

  /// The chip reached by pressing toward the chips from the start of the editor.
  String? chipFromEditor(
    String key, {
    required bool rtl,
    required bool atStart,
    int? visibleCount,
  }) {
    if (disabled ||
        !multiple ||
        !atStart ||
        key != (rtl ? 'ArrowRight' : 'ArrowLeft')) {
      return null;
    }
    final chips = selected;
    final count = (visibleCount ?? chips.length).clamp(0, chips.length);
    return count == 0 ? null : chips[count - 1];
  }

  /// Moves focus among selected chips. A null destination denotes the editor.
  bool handleChipKey(
    String value,
    String key, {
    required bool rtl,
    required void Function(String?) focus,
    int? visibleCount,
  }) {
    final chips = selected;
    final count = (visibleCount ?? chips.length).clamp(0, chips.length);
    final index = chips.indexOf(value);
    if (!multiple || disabled || index < 0 || index >= count) return false;
    final previous = index > 0 ? chips[index - 1] : null;
    final next = index + 1 < count ? chips[index + 1] : null;
    switch (key) {
      case 'ArrowLeft':
      case 'ArrowRight':
        if ((key == 'ArrowLeft') != rtl) {
          if (previous != null) focus(previous);
        } else {
          focus(next);
        }
      case 'Backspace':
      case 'Delete':
        remove(value);
        focus(previous ?? next);
      case 'Escape':
        focus(null);
      default:
        return false;
    }
    return true;
  }

  @override
  bool _handleEditorAction(
    String key, {
    required bool alt,
    required bool shift,
  }) {
    if (key == 'Enter' &&
        (isOpen ||
            multiple &&
                (allowCustomValue || hasCreate) &&
                query.trim().isNotEmpty)) {
      final highlighted = active;
      if (isOpen && highlighted != null) {
        choose(highlighted);
        return true;
      }
      final text = foldText(query.trim());
      final exact = text.isEmpty
          ? null
          : visible
                .where((option) => foldText(option.label) == text)
                .firstOrNull;
      if (exact != null) {
        choose(exact.value);
      } else if (hasCreate) {
        create();
      } else if (_custom()) {
        if (multiple) {
          notifyListeners();
        } else {
          dismiss();
        }
      }
      return true;
    }
    if (key == 'Backspace' && multiple && query.isEmpty && _held.isNotEmpty) {
      return remove(_held.last);
    }
    return super._handleEditorAction(key, alt: alt, shift: shift);
  }
}

class AutocompleteController extends SuggestionsController {
  AutocompleteController(
    super.options, {
    String initial = '',
    String? controlledValue,
    this.inlineComplete = false,
    this.openOnFocus = false,
    this.submitOnSelect = false,
    super.autoHighlight,
    super.loop,
    super.initialOpen,
    super.controlledOpen,
    super.dismissible,
    super.onOpenChange,
    super.onDismissAttempt,
    super.score,
    super.emptyItems,
    super.onHighlight,
    super.filter,
    super.disabled,
    super.readOnly,
    super.onQueryChange,
    this.onSubmit,
  }) : super(controlledQuery: controlledValue) {
    _initial = initial;
    _typed = _query = controlledValue ?? initial;
    _filterText = _query;
  }
  final bool inlineComplete, openOnFocus, submitOnSelect;
  int _submitRequest = 0;
  int get submitRequest => _submitRequest;
  String? _submittedText;

  /// The accepted label for the latest selection, even before an owner sync.
  String get submittedText => _submittedText ?? query;
  final void Function(String text)? onSubmit;
  late final String _initial;
  @override
  String get formValue => query;
  @override
  bool get hasValue => query.isNotEmpty;
  @override
  bool applyValue(Object? next) =>
      next is String && (next == query || setQuery(next) && query == next);
  @override
  bool _setQuery(String text, SuggestionReason reason) {
    final previousRequest = _requestedCompletion;
    final previousText = _typed;
    _requestedCompletion = null;
    if (!_controlsQuery) _typed = text;
    if (super._setQuery(text, reason)) return true;
    _requestedCompletion = previousRequest;
    _typed = previousText;
    return false;
  }

  /// Empties the text. Returns whether it changed.
  @override
  bool clear() => query.isNotEmpty && _clear(SuggestionReason.imperative);
  @override
  bool pressClear() => _clear(SuggestionReason.clearPress);

  bool _clear(SuggestionReason reason) =>
      query.isEmpty || _setQuery('', reason) && query.isEmpty;
  @override
  void reset() {
    _setQuery(_initial, SuggestionReason.imperative);
  }

  @override
  void ownerTextChanged(String next) {
    final request = _requestedCompletion;
    _typed = request != null && request.value == next ? request.prefix : next;
    _filterText = _typed;
    if (request?.value != next) _requestedCompletion = null;
  }

  // What the owner made of the typed text still counts as typed.
  @override
  void _typingAnswered() => _typedText = _typed;

  void syncValue(String next) => syncQuery(next);
  String _typed = '';
  ({String value, String prefix})? _requestedCompletion;

  /// UTF-16 offset where the suggested suffix begins in the displayed value.
  int? get completionStart {
    if (!isOpen || !inlineComplete || query == _typed) return null;
    return foldText(query).startsWith(foldText(_typed))
        ? _typed.length.clamp(0, query.length)
        : query.length;
  }

  SelectOption? _prefixMatch(String text, Iterable<SelectOption> rows) {
    final prefix = foldText(text);
    if (prefix.isEmpty) return null;
    return rows
        .where((o) => !blocked(o) && foldText(o.label).startsWith(prefix))
        .firstOrNull;
  }

  // A completion or an arrow key changes the text after the typed prefix.
  @override
  bool get _queryTyped => _typedText != null && _typed == _typedText;
  @override
  String _typedPart(String text) => _requestedCompletion?.prefix ?? text;

  @override
  String? get _typingHighlight {
    if (filterQuery.isEmpty || !_queryTyped) return null;
    if (!inlineComplete) return super._typingHighlight;
    final rows = visible;
    return (_prefixMatch(filterQuery, rows) ??
            rows.where((o) => !blocked(o)).firstOrNull)
        ?.value;
  }

  bool _setEditorValue(
    String value,
    String prefix,
    SuggestionReason reason, {
    bool composing = false,
  }) {
    final before = _requestedCompletion;
    _requestedCompletion = (value: value, prefix: prefix);
    if (!_acceptText(value, reason, composing: composing)) {
      _requestedCompletion = before;
      return false;
    }
    if (!_controlsQuery) _query = value;
    if (query == value) _typed = prefix;
    return true;
  }

  @override
  List<String> get selected => const [];
  @override
  String get textOnDismiss => query;
  @override
  String get _popupSearch => _typed;
  @override
  bool _preferOpeningHighlight(bool? last) =>
      last == false &&
      filterQuery.isNotEmpty &&
      (_typingHighlight != null || !autoHighlight && !inlineComplete);

  @override
  void dismiss({
    bool escape = false,
    bool imperative = false,
    SuggestionReason reason = SuggestionReason.dismiss,
  }) {
    if (escape &&
        isOpen &&
        query != _typed &&
        _setEditorValue(_typed, _typed, SuggestionReason.escapeKey)) {
      notifyListeners();
    }
    super.dismiss(escape: escape, imperative: imperative, reason: reason);
  }

  @override
  bool edit(
    String text, {
    bool composing = false,
    bool insertionAtEnd = false,
  }) {
    if (disabled || readOnly) return false;
    final match = inlineComplete && insertionAtEnd && !composing
        ? _prefixMatch(text, visible)
        : null;
    final value = match != null && match.label.length > text.length
        ? text + match.label.substring(text.length)
        : text;
    if (!_setEditorValue(
      value,
      text,
      SuggestionReason.input,
      composing: composing,
    )) {
      return false;
    }
    _finishEdit(_typed, composing);
    return true;
  }

  @override
  void navigated(SelectOption option) {
    if (inlineComplete) {
      _setEditorValue(option.label, _typed, SuggestionReason.navigate);
    }
  }

  @override
  bool choose(String value) {
    final option = visible.where((o) => o.value == value).firstOrNull;
    if (option == null || blocked(option) || readOnly) return false;
    _choosing = option;
    try {
      if (!_setEditorValue(
        option.label,
        option.label,
        SuggestionReason.choose,
      )) {
        return false;
      }
    } finally {
      _choosing = null;
    }
    _highlight(null);
    _requestOpen(false, SuggestionReason.choose);
    _syncPopupFilter();
    if (submitOnSelect) {
      _submittedText = option.label;
      _submitRequest++;
      onSubmit?.call(option.label);
    }
    notifyListeners();
    return true;
  }

  @override
  bool _handleEditorAction(
    String key, {
    required bool alt,
    required bool shift,
  }) {
    if (isOpen &&
        inlineComplete &&
        _typed != query &&
        !shift &&
        (key == 'ArrowRight' || key == 'End')) {
      _requestedCompletion = null;
      _typed = _typedText = _filterText = query;
      _source?.setQuery(query);
      _highlight(_typingHighlight);
      notifyListeners();
    }
    if (!disabled && !readOnly && key == 'Enter' && active == null) {
      dismiss(reason: SuggestionReason.inputCommit);
      onSubmit?.call(query);
      return onSubmit != null;
    }
    return super._handleEditorAction(key, alt: alt, shift: shift);
  }
}
