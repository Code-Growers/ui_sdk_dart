import 'observation.dart';
import 'action.dart'
    show PopupOpenSignal, popupResultFuture, popupSessionResult;
import 'dart:async';
import 'dart:math' as math;
import 'change_request.dart';
import 'async_options.dart';
import 'text_match.dart';
import 'controller.dart';
import 'select.dart';
import 'popover.dart' show AnchorBox;
import 'token_input.dart';

enum TriggerBoundary { start, line, word, anywhere }

enum TriggerMenuReason {
  input,

  /// The caret left the match in an external editor.
  caretMove,
  selection,
  escape,
  outside,
  focusOut,
  anchorHidden,
  imperative,
  shortcut,
  unmount,
}

enum TriggerAfter { compose, submit, continueChoosing }

class TriggerArgument {
  const TriggerArgument(
    this.name, {
    this.hint,
    this.required = false,
    this.allowCustomValue = true,
    this.items = const [],
    this.load,
  });
  final String name;
  final String? hint;
  final bool required, allowCustomValue;
  final List<SelectOption> items;
  final FutureOr<List<SelectOption>> Function(String query)? load;
}

class TriggerOption extends SelectOption {
  const TriggerOption(
    super.value,
    super.label, {
    super.disabled,
    super.group,
    super.confirm,
    this.keywords = const [],
    this.arguments = const [],
    this.after = TriggerAfter.compose,
    this.onSelect,
  });
  final List<String> keywords;
  final List<TriggerArgument> arguments;
  final TriggerAfter after;
  final void Function(TriggerSelection)? onSelect;
}

class TriggerSelection {
  TriggerSelection(this.item, this.match, this.arguments);
  final SelectOption item;
  final TriggerMatch match;
  final Map<String, String> arguments;
  bool _cancelled = false;
  bool get cancelled => _cancelled;
  void cancel() => _cancelled = true;
  TokenInputSegment? replacement;
  Future<InputToken?>? resolution;
}

class TriggerDefinition {
  const TriggerDefinition(
    this.trigger, {
    this.items = const [],
    this.load,
    this.type = 'mention',
    this.boundary = TriggerBoundary.word,
    this.maxLength = 50,
    this.allowSpaces = false,
    this.maxWords,
    this.maxVisible,
    this.pattern,
    this.insert,
  });
  final String trigger, type;
  final TriggerBoundary boundary;
  final int maxLength;
  final bool allowSpaces;
  final int? maxWords, maxVisible;
  final RegExp? pattern;
  final List<SelectOption> items;
  final FutureOr<List<SelectOption>> Function(String query)? load;
  final TokenInputSegment Function(SelectOption option, TriggerMatch match)?
  insert;
}

class TriggerMatch {
  const TriggerMatch(this.rule, this.start, this.end, this.query);
  final TriggerDefinition rule;
  final int start, end;
  final String query;
}

final _character = RegExp(r'[\p{L}\p{N}\p{M}_\-.]', unicode: true);
final _space = RegExp(r'\s');
final _fullWidth = RegExp('[＠＃／＋：［]');
const _ascii = {'＠': '@', '＃': '#', '／': '/', '＋': '+', '：': ':', '［': '['};

/// A dismissed match: where its trigger starts and where its text ends.
typedef TriggerDismissal = ({String trigger, int start, int end});

/// Moves a [dismissed] match through an edit that replaced [range] with
/// [inserted] characters. An edit before it shifts it, typing at its end or
/// inside grows it, and deleting or replacing its trigger clears it.
TriggerDismissal? mapDismissed(
  TriggerDismissal dismissed,
  ({int start, int end}) range,
  int inserted,
) {
  final delta = inserted - (range.end - range.start);
  final triggerEnd = dismissed.start + dismissed.trigger.length;
  if (range.end <= dismissed.start) {
    return (
      trigger: dismissed.trigger,
      start: dismissed.start + delta,
      end: dismissed.end + delta,
    );
  }
  if (range.start < triggerEnd) return null;
  if (range.start <= dismissed.end) {
    return (
      trigger: dismissed.trigger,
      start: dismissed.start,
      end: math.max(triggerEnd, dismissed.end + delta),
    );
  }
  return dismissed;
}

TriggerMatch? findTriggerMatch(
  String text,
  int caret,
  List<TriggerDefinition> rules,
) {
  if (caret < 0 || caret > text.length || rules.isEmpty) return null;
  final distance = rules.fold(
    0,
    (n, r) => math.max(n, r.trigger.length + r.maxLength),
  );
  final base = math.max(0, caret - distance - 1),
      raw = text.substring(base, caret);
  final source = raw.replaceAllMapped(_fullWidth, (m) => _ascii[m[0]]!);
  for (var i = source.length - 1; i >= 0; i--) {
    for (final r in rules) {
      if (r.trigger.isEmpty || !source.startsWith(r.trigger, i)) continue;
      final before = i > 0 ? source[i - 1] : '';
      final boundary =
          i + base == 0 ||
          switch (r.boundary) {
            TriggerBoundary.anywhere => true,
            TriggerBoundary.start => false,
            TriggerBoundary.line => before == '\n',
            TriggerBoundary.word =>
              _space.hasMatch(before) ||
                  ['(', '[', '{', '"', "'", "\uFFFC"].contains(before),
          };
      if (!boundary) continue;
      final query = source.substring(i + r.trigger.length);
      if (query.length > r.maxLength ||
          query.startsWith(_space) ||
          query.contains('\n') ||
          query.contains('  ')) {
        continue;
      }
      if (query.contains(' ') && !r.allowSpaces && r.maxWords == null) continue;
      if (r.maxWords case final words?
          when query.trimRight().split(' ').length > words) {
        continue;
      }
      final pattern = r.pattern ?? _character;
      if (query.runes.any(
        (c) => c != 32 && !pattern.hasMatch(String.fromCharCode(c)),
      )) {
        continue;
      }
      return TriggerMatch(
        r,
        base + i,
        caret,
        raw.substring(i + r.trigger.length),
      );
    }
  }
  return null;
}

// What to type at [at] for [char] to match there: the trigger, after a space
// where its boundary needs one. Null when neither matches.
String? _triggerInsertion(
  String text,
  int at,
  List<TriggerDefinition> rules,
  String char,
) {
  final before = text.substring(0, at);
  for (final insertion in [char, ' $char']) {
    final match = findTriggerMatch(
      before + insertion,
      at + insertion.length,
      rules,
    );
    if (match?.rule.trigger == char) return insertion;
  }
  return null;
}

typedef EditorSelection = ({int start, int end});

enum EditorChange {
  userInput,
  programmaticInput,
  selection,
  compositionStart,
  compositionEnd,
}

/// Connects an application-owned text editor to suggestion behavior.
/// Text offsets count each inline token as one U+FFFC code unit.
class TextEditorAdapter {
  const TextEditorAdapter({
    required this.text,
    required this.selection,
    required this.replace,
    required this.subscribe,
    this.rectAt,
    this.focus,
    this.submit,
    this.isComposing,
    this.isReadOnly,
    this.acceptsTokens = false,
  });

  final String Function() text;
  final EditorSelection? Function() selection;

  /// Applies one edit and advances the selection to the end of the replacement.
  final bool Function(
    int start,
    int end,
    TokenInputSegment content,
    Future<InputToken?>? pending,
  )
  replace;
  final void Function() Function(void Function(EditorChange)) subscribe;

  /// A caret rectangle in the renderer's global coordinate space.
  final AnchorBox? Function(int offset)? rectAt;
  final void Function()? focus, submit;
  final bool Function()? isComposing;
  final bool Function()? isReadOnly;
  final bool acceptsTokens;
}

class TriggerMenuController with ControllerNotifications {
  TriggerMenuController(
    TokenInputController? editor,
    List<TriggerDefinition> rules, {
    this.editorAdapter,
    this.loop = true,
    this.plainText = false,
    this.onSelect,
    this.onSubmit,
    bool? controlledOpen,
    this.onOpenChange,
    this.onQueryChange,
    this.dismissible = true,
    this.onDismissAttempt,
    this.autoHighlight = true,
    this.onHighlight,
  }) : rules = List.unmodifiable(rules),
       _tokenEditor = editor,
       _ownerOpen = controlledOpen {
    if ((editor == null) == (editorAdapter == null)) {
      throw ArgumentError('Provide a token editor or a text editor adapter.');
    }
    if (editorAdapter case final adapter?) {
      _disconnectEditor = adapter.subscribe((event) {
        if (event == EditorChange.compositionStart) return;
        _refresh(
          allowOpen:
              event == EditorChange.userInput ||
              event == EditorChange.compositionEnd,
          reason: event == EditorChange.selection
              ? TriggerMenuReason.caretMove
              : TriggerMenuReason.input,
        );
      });
    } else {
      editor!.addListener(_refresh);
      // The editor's submit shortcut waits while the menu is open.
      final release = editor.holdSubmit(() => open);
      _disconnectEditor = () {
        editor.removeListener(_refresh);
        release();
      };
    }
    _refresh(
      approved: controlledOpen != null,
      allowOpen: editorAdapter == null || controlledOpen == true,
    );
  }
  factory TriggerMenuController.withEditor(
    TextEditorAdapter editor,
    List<TriggerDefinition> rules, {
    bool loop = true,
    void Function(TriggerSelection)? onSelect,
    void Function()? onSubmit,
    bool? controlledOpen,
    void Function(ValueChange<bool, TriggerMenuReason>)? onOpenChange,
    void Function(TriggerMatch, TriggerArgument?)? onQueryChange,
    bool dismissible = true,
    void Function(TriggerMenuReason)? onDismissAttempt,
    bool autoHighlight = true,
    void Function(String? value, int index)? onHighlight,
  }) => TriggerMenuController(
    null,
    rules,
    editorAdapter: editor,
    loop: loop,
    onSelect: onSelect,
    onSubmit: onSubmit,
    controlledOpen: controlledOpen,
    onOpenChange: onOpenChange,
    onQueryChange: onQueryChange,
    dismissible: dismissible,
    onDismissAttempt: onDismissAttempt,
    autoHighlight: autoHighlight,
    onHighlight: onHighlight,
  );

  final TokenInputController? _tokenEditor;
  final TextEditorAdapter? editorAdapter;
  late final void Function() _disconnectEditor;

  TokenInputController get editor =>
      _tokenEditor ??
      (throw StateError('This menu uses an external text editor.'));

  EditorSelection? get editorSelection => editorAdapter != null
      ? editorAdapter!.selection()
      : (start: editor.start, end: editor.end);
  String get _text => editorAdapter?.text() ?? editor.offsetText;
  bool get _textOnly => plainText || editorAdapter?.acceptsTokens == false;

  final List<TriggerDefinition> rules;
  final bool loop, autoHighlight, plainText, dismissible;

  /// Runs when the highlight moves, with the item's index among the matching
  /// [items], so a virtualized list can bring a row it hasn't rendered into
  /// view. Null with -1 once nothing is highlighted.
  final void Function(String? value, int index)? onHighlight;
  final void Function(ValueChange<bool, TriggerMenuReason>)? onOpenChange;
  final void Function(TriggerMatch match, TriggerArgument? argument)?
  onQueryChange;
  final void Function(TriggerMenuReason)? onDismissAttempt;
  Completer<TriggerMenuReason>? _session;
  final _disclosureRequest = ChangeRequest();
  bool? _ownerOpen;
  bool _requestingOpen = false;
  TriggerMenuReason? _pendingDisclosureReason;

  /// Updates controlled disclosure. A menu still requires an editor match.
  void syncOpen(bool value) {
    if (_ownerOpen == null || _disposed) return;
    _disclosureRequest.sync(() {
      if (_ownerOpen == value) return;
      _ownerOpen = value;
      final reason = _pendingDisclosureReason ?? TriggerMenuReason.imperative;
      _pendingDisclosureReason = null;
      if (_requestingOpen) return;
      if (value) {
        _closedAt = null;
        _dismissed = null;
      }
      _refresh(force: true, reason: reason, approved: true);
    });
  }

  bool _requestOpen(bool open, TriggerMenuReason reason) {
    if (_requestingOpen) return false;
    if (!open &&
        !dismissible &&
        const {
          TriggerMenuReason.escape,
          TriggerMenuReason.outside,
          TriggerMenuReason.focusOut,
        }.contains(reason)) {
      // Focus leaving is refused silently: it isn't an attempt to dismiss.
      if (reason != TriggerMenuReason.focusOut) onDismissAttempt?.call(reason);
      return false;
    }
    final change = ValueChange(open, reason);
    _requestingOpen = true;
    try {
      return _disclosureRequest.run(
        () {
          onOpenChange?.call(change);
          return !change.cancelled;
        },
        () {
          if (_ownerOpen != null) _pendingDisclosureReason = reason;
        },
      );
    } finally {
      _requestingOpen = false;
    }
  }

  void _settle(TriggerMenuReason reason) {
    final previous = _session;
    _session = null;
    previous?.complete(reason);
  }

  /// Inserts the trigger at the caret when needed and follows the disclosure
  /// until it closes. Right after a word, a space goes before the trigger, and
  /// where it still couldn't match, nothing is typed. A pre-cancelled [signal] leaves the editor alone and
  /// resolves with [reason]. An unavailable trigger returns null.
  Future<TriggerMenuReason>? openTrigger({
    String? trigger,
    TriggerMenuReason reason = TriggerMenuReason.imperative,
    PopupOpenSignal? signal,
  }) {
    if (_disposed) return null;
    if (signal?.cancelled == true) {
      return popupResultFuture(Future.value(reason));
    }
    final char = trigger ?? rules.firstOrNull?.trigger;
    if (char == null || !rules.any((rule) => rule.trigger == char)) return null;
    if (match?.rule.trigger != char) {
      var selection = editorSelection;
      if (selection == null) {
        editorAdapter?.focus?.call();
        selection = editorSelection;
        if (selection == null) return null;
      }
      final at = selection.end;
      final current = findTriggerMatch(_text, at, rules);
      if (current?.rule.trigger != char) {
        final insertion = _triggerInsertion(_text, at, rules, char);
        if (insertion == null || !_write(at, at, TokenText(insertion))) {
          return null;
        }
      }
      reopen(reason: reason);
    }
    if (match?.rule.trigger != char) return null;
    final session = _session ??= Completer<TriggerMenuReason>();
    return popupSessionResult(
      session,
      signal: signal,
      requestClose: () =>
          withChangeSource(ChangeSource.programmatic, () => setOpen(false)),
    );
  }

  /// Updates text and selection from a platform text field as one menu update.
  void editText(String text, int start, int end) {
    if (!plainText || editorAdapter != null) {
      throw StateError('A built-in plain text editor is required');
    }
    _writing = true;
    try {
      if (editor.label != text &&
          !editor.replace(0, editor.length, [
            TokenText(text),
          ], reason: TokenChangeReason.input)) {
        return;
      }
      editor.select(start, end);
    } finally {
      _writing = false;
      _refresh();
    }
  }

  final void Function(TriggerSelection)? onSelect;
  final void Function()? onSubmit;
  TriggerOption? _command;
  int _argIndex = 0, _queryStart = 0;
  bool _continued = false, _writing = false;
  String _prefix = '';
  Map<String, String> _arguments = {};

  /// The command whose arguments the menu lists now, or null while it lists
  /// commands.
  TriggerOption? get command => _command;
  TriggerArgument? get argument => _command?.arguments[_argIndex];
  String? get hint => argument?.hint ?? argument?.name;
  void _clearLevel() {
    _command = null;
    _continued = false;
    _argIndex = 0;
    _arguments = {};
    _prefix = '';
  }

  bool _write(
    int start,
    int end,
    TokenInputSegment content, {
    Future<InputToken?>? pending,
  }) {
    if (editorAdapter?.isReadOnly?.call() == true) return false;
    _writing = true;
    try {
      if (editorAdapter case final adapter?) {
        return adapter.replace(start, end, content, pending);
      }
      if (content is InputToken && pending != null) {
        return editor.replacePending(start, end, content, pending);
      }
      return editor.replace(
        start,
        end,
        [content],
        reason: TokenChangeReason.choose,
        spaceAfterToken: true,
      );
    } finally {
      _writing = false;
    }
  }

  void _startQuery() {
    _queryStart = editorSelection?.end ?? _text.length;
    _prefix = _text.substring(0, _queryStart);
    _refresh(force: true);
  }

  TriggerMatch? _match;
  TriggerDismissal? _dismissed;
  String _dismissedText = '';

  void _dismissAt(TriggerMatch? m, [int? end]) {
    _dismissed = m == null
        ? null
        : (trigger: m.rule.trigger, start: m.start, end: end ?? m.end);
    _dismissedText = _text;
  }

  // Follows the dismissed match through the edits since it was dismissed.
  void _mapDismissed(String text) {
    final dismissed = _dismissed;
    if (dismissed == null || text == _dismissedText) return;
    final before = _dismissedText;
    var prefix = 0;
    final shorter = math.min(before.length, text.length);
    while (prefix < shorter && before[prefix] == text[prefix]) {
      prefix++;
    }
    var suffix = 0;
    while (suffix < shorter - prefix &&
        before[before.length - 1 - suffix] == text[text.length - 1 - suffix]) {
      suffix++;
    }
    _dismissed = mapDismissed(dismissed, (
      start: prefix,
      end: before.length - suffix,
    ), text.length - suffix - prefix);
    _dismissedText = text;
  }

  (int, int, TriggerDefinition, String)? _closedAt;
  TriggerMatch? get match => _match;

  /// Whether the menu is open. A trigger opens it, and it closes when nothing
  /// matches unless it's loading, failed, or a view renders an empty part.
  bool get open => _match != null && _listed;
  bool get _listed =>
      _items.isNotEmpty ||
      loading ||
      error != null ||
      argument != null ||
      _emptyParts > 0 ||
      _external;

  // A level with no items and no loader gets its results from the owner
  // through [syncOptions], so it has nothing of its own to stop matching
  // until the owner reports some. Once a view binds item or empty parts,
  // the rows it renders decide.
  bool get _external {
    final rule = _match?.rule;
    return rule != null &&
        rule.items.isEmpty &&
        rule.load == null &&
        (_itemParts > 0 || !_rowsBound && !_ownerSynced);
  }

  int _emptyParts = 0, _itemParts = 0;
  bool _rowsBound = false;

  // Whether the owner reported results for the current match's level.
  bool _ownerSynced = false;

  /// Counts a rendered item row, for a trigger whose rows the view renders
  /// itself. The menu closes once its last row unmounts. Returns the call that
  /// removes it.
  void Function() bindItemPart() {
    _rowsBound = true;
    _itemParts++;
    _scheduleVisibility();
    var bound = true;
    return () {
      if (!bound) return;
      bound = false;
      _itemParts--;
      _scheduleVisibility();
    };
  }

  // Parts bind and unbind together in one commit, so the list is checked
  // once they settle: a part that rebinds at once keeps the menu open.
  bool _visibilityQueued = false;
  void _scheduleVisibility() {
    if (_visibilityQueued) return;
    _visibilityQueued = true;
    scheduleMicrotask(() {
      _visibilityQueued = false;
      if (_disposed) return;
      if (_syncVisibility(TriggerMenuReason.input)) notifyListeners();
    });
  }

  bool _visible = false;

  /// Counts a rendered empty part, which keeps the menu open with no matches.
  /// Returns the call that removes it.
  void Function() bindEmptyPart() {
    _rowsBound = true;
    _emptyParts++;
    if (_syncVisibility(TriggerMenuReason.input)) notifyListeners();
    var bound = true;
    return () {
      if (!bound) return;
      bound = false;
      _emptyParts--;
      _scheduleVisibility();
    };
  }

  // The list opens and closes the menu while the match stays, as results
  // arrive or stop matching. Returns whether it did.
  bool _syncVisibility(TriggerMenuReason reason) {
    final now = open;
    if (now == _visible) return false;
    _visible = now;
    if (_match != null || !now) onOpenChange?.call(ValueChange(now, reason));
    return true;
  }

  bool loading = false;
  Object? error;
  TriggerArgument? _listedArgument;
  int _pending = 0;
  Timer? _pendingTimer;
  bool _announcePending = false;
  bool get announcePending => _announcePending;

  void _watchResolution(Future<InputToken?> resolution) {
    if (_pending++ == 0) {
      _pendingTimer = Timer(const Duration(seconds: 1), () {
        _announcePending = true;
        notifyListeners();
      });
    }
    void settled() {
      if (_disposed || --_pending != 0) return;
      _pendingTimer?.cancel();
      _pendingTimer = null;
      if (_announcePending) {
        _announcePending = false;
        notifyListeners();
      }
    }

    unawaited(
      resolution.then<void>(
        (_) => settled(),
        onError: (Object _, StackTrace __) => settled(),
      ),
    );
  }

  List<SelectOption> _items = const [];
  List<SelectOption> get items => _items;
  String? _active;
  String? get active => _active;
  bool _navigated = false;
  bool get navigated => _navigated;
  int _generation = 0;
  bool _disposed = false;
  void dispose() {
    _disposed = true;
    _settle(TriggerMenuReason.unmount);
    _pendingTimer?.cancel();
    _generation++;
    _disconnectEditor();
  }

  void _refresh({
    bool force = false,
    TriggerMenuReason reason = TriggerMenuReason.input,
    bool approved = false,
    bool allowOpen = true,
  }) {
    if (_disposed || _writing || editorAdapter?.isComposing?.call() == true) {
      return;
    }
    final selection = editorSelection, text = _text;
    final caret = selection != null && selection.start == selection.end
        ? selection.end
        : null;
    TriggerMatch? next;
    if ((_command != null || _continued) &&
        _match != null &&
        caret != null &&
        caret >= _queryStart &&
        caret <= text.length &&
        text.startsWith(_prefix)) {
      final query = text.substring(_queryStart, caret);
      if (!query.contains('\n') && !query.contains('\uFFFC')) {
        next = TriggerMatch(_match!.rule, _match!.start, caret, query);
      }
    }
    if (next == null) {
      _clearLevel();
      next = caret == null ? null : findTriggerMatch(text, caret, rules);
    }
    _mapDismissed(text);
    final dismissed = _dismissed;
    // A dismissed match stays closed until an edit removes its trigger.
    final held =
        next != null &&
        dismissed != null &&
        next.start == dismissed.start &&
        next.rule.trigger == dismissed.trigger;
    final position = next == null
        ? null
        : (next.start, next.end, next.rule, next.query);
    if (position != _closedAt) _closedAt = null;
    var m = !held && _closedAt == null ? next : null;
    final old = _match;
    if (!allowOpen && old == null) return;
    if (!allowOpen && (old?.start != m?.start || old?.rule != m?.rule)) {
      m = null;
    }
    if (!force &&
        m?.start == old?.start &&
        m?.rule == old?.rule &&
        m?.query == old?.query) {
      return;
    }
    if ((m != null) != (old != null) &&
        !approved &&
        !_requestOpen(m != null, reason) &&
        (m != null || _ownerOpen == null)) {
      return;
    }
    if (_ownerOpen == false) m = null;
    if (m == null && old == null) return;
    if ((m != null) != (old != null)) _visible = m != null;
    _match = m;
    _navigated = false;
    final generation = ++_generation;
    final level = argument;
    final load = m == null ? null : _loader(m);
    final sameLevel =
        m != null &&
        old?.rule == m.rule &&
        old?.start == m.start &&
        _listedArgument == level;
    _listedArgument = level;
    if (!sameLevel) _ownerSynced = false;
    error = null;
    loading = load != null;

    if (!sameLevel || load == null) {
      final query = foldText(m?.query ?? '');
      _show(
        (m == null || load != null
                ? const <SelectOption>[]
                : level?.items ?? m.rule.items)
            .where(
              (option) =>
                  foldText(option.label).contains(query) ||
                  option is TriggerOption &&
                      option.keywords.any(
                        (word) => foldText(word).contains(query),
                      ),
            ),
      );
    }
    if (m == null) {
      if (old != null) _settle(reason);
      notifyListeners();
      return;
    }
    _syncVisibility(reason);
    if (!sameLevel || old?.query != m.query) {
      onQueryChange?.call(m, level);
      if (generation != _generation || _disposed) return;
    }
    if (load != null) {
      final query = m.query;
      Future.sync(() => load(query)).then(
        (values) {
          if (generation != _generation) return;
          loading = false;
          _show(values);
          _syncVisibility(reason);
          notifyListeners();
        },
        onError: (Object e) {
          if (generation != _generation) return;
          error = e;
          loading = false;
          _syncVisibility(reason);
          notifyListeners();
        },
      );
    }
    notifyListeners();
  }

  FutureOr<List<SelectOption>> Function(String)? _loader(TriggerMatch m) =>
      argument == null ? m.rule.load : argument!.load;

  void _show(Iterable<SelectOption> values) {
    final limit = argument == null ? _match?.rule.maxVisible : null;
    _items = List.unmodifiable(
      limit == null ? values : values.take(math.max(0, limit)),
    );
    _highlight(
      autoHighlight
          ? _items.where((o) => !o.disabled).firstOrNull?.value
          : null,
    );
  }

  void _highlight(String? key) {
    if (_active == key) return;
    _active = key;
    onHighlight?.call(
      key,
      key == null ? -1 : _items.indexWhere((o) => o.value == key),
    );
  }

  /// Publishes results for the current match when the app owns the request.
  /// Responses for a previous match are ignored.
  bool syncOptions(
    TriggerMatch request,
    Iterable<SelectOption> options, {
    AsyncOptionsStatus status = AsyncOptionsStatus.idle,
    Object? failure,
  }) {
    if (_disposed || !identical(match, request) || _loader(request) != null) {
      return false;
    }
    _ownerSynced = true;
    _show(options);
    loading = status == AsyncOptionsStatus.loading;
    error = status == AsyncOptionsStatus.error ? failure ?? status : null;
    _syncVisibility(TriggerMenuReason.input);
    notifyListeners();
    return true;
  }

  bool setOpen(bool next) {
    if (_disposed || next == open) return false;
    if (next) {
      reopen(reason: TriggerMenuReason.imperative);
    } else {
      if (!_requestOpen(false, TriggerMenuReason.imperative) ||
          _ownerOpen == true) {
        return false;
      }
      _clearLevel();
      final caret = editorSelection?.end;
      final current = caret == null
          ? null
          : findTriggerMatch(_text, caret, rules);
      _closedAt = current == null
          ? null
          : (current.start, current.end, current.rule, current.query);
      _match = null;
      _visible = false;
      _navigated = false;
      _listedArgument = null;
      _settle(TriggerMenuReason.imperative);
      _items = const [];
      _highlight(null);
      _generation++;
      loading = false;
      error = null;
      notifyListeners();
    }
    return next == open;
  }

  bool insert(TokenInputSegment content) {
    if (_disposed) return false;
    var at = editorSelection?.end;
    if (at == null) {
      editorAdapter?.focus?.call();
      at = editorSelection?.end;
    }
    if (at == null || _disposed) return false;
    final m = match;
    final inserted = _write(
      m?.start ?? at,
      at,
      _textOnly && content is InputToken ? TokenText(content.label) : content,
    );
    if (inserted) {
      _clearLevel();
      _dismissAt(m, editorSelection?.end);
      _refresh(force: true);
    }
    return inserted;
  }

  final _locks = <Object, bool Function()>{};

  /// Tells whether the editor the renderer mounts is disabled or read-only.
  /// Returns what ends that.
  void Function() bindEditorLocked(bool Function() read) {
    final view = Object();
    _locks[view] = read;
    return () => _locks.remove(view);
  }

  /// Whether nobody can write in the editor now, so nothing can be chosen.
  bool get editorLocked =>
      editorAdapter?.isReadOnly?.call() == true ||
      _tokenEditor?.locked == true ||
      _locks.isNotEmpty && _locks.values.every((read) => read());

  void bindObservation(
    ValueObservationBinding<bool> binding,
    ObservationRegistry? registry, {
    required String label,
    List<String> Function()? resolveSections,
    bool Function()? editorLocked,
  }) {
    binding.bind(
      registry,
      this,
      component: 'trigger-menu',
      key: 'open',
      action: 'setOpen',
      label: label,
      resolveSections: resolveSections,
      read: () => open,
      write: setOpen,
      locked: () =>
          _disposed || this.editorLocked || editorLocked?.call() == true,
      items: agentChoices,
      stepConfirms: agentConfirms,
      extraActions: () => {
        if (open) 'choose': chooseFromAgent,
        'insert': (args) {
          if (args.length != 1) return false;
          final value = args.single;
          final part = value is String
              ? TokenText(value)
              : InputToken.fromMap(value);
          return part != null && insert(part);
        },
      },
    );
  }

  void dismiss({TriggerMenuReason reason = TriggerMenuReason.escape}) {
    if (!open || !_requestOpen(false, reason) || _ownerOpen == true) return;
    _dismissAt(_match);
    _clearLevel();
    _refresh(force: true, reason: reason, approved: true);
  }

  void reopen({TriggerMenuReason reason = TriggerMenuReason.imperative}) {
    _closedAt = null;
    _dismissed = null;
    _refresh(force: true, reason: reason);
  }

  void move(int step) {
    final enabled = items.where((o) => !o.disabled).toList();
    if (enabled.isEmpty) return;
    final previous = enabled.indexWhere((o) => o.value == active);
    final i = previous < 0
        ? (step < 0 ? enabled.length - 1 : 0)
        : previous + step;
    _navigated = true;
    _highlight(
      enabled[loop ? i % enabled.length : i.clamp(0, enabled.length - 1)].value,
    );
    notifyListeners();
  }

  /// The items an agent may choose in the open menu.
  Iterable<AgentItem> agentChoices() sync* {
    if (!open) return;
    for (final item in items) {
      yield item.agentItem;
    }
  }

  /// What a person must approve for a choice beside the item's own mark: one
  /// that completes a command's arguments runs that command.
  Iterable<String?> agentConfirms(AgentStep step) => [
    if (step.action == 'choose' && argument != null) _command?.confirm,
  ];

  /// Resolves an agent's item by value or by its unambiguous label.
  bool chooseFromAgent(List<Object?> args) {
    if (args case [final String target] when open) {
      final item = AgentItem.resolve(agentChoices(), target);
      return item != null && !item.disabled && choose(item.value);
    }
    return false;
  }

  bool choose([String? key]) => accept(key: key);

  bool accept({String? key, bool tab = false}) {
    final m = match;
    if (m == null || editorLocked) return false;
    final chosen = items
        .where((o) => o.value == (key ?? active) && !o.disabled)
        .firstOrNull;
    if (key != null && chosen == null) return false;
    final arg = argument;
    if (arg != null) {
      final value =
          chosen?.value ?? (arg.allowCustomValue ? m.query.trim() : '');
      if (value.isEmpty && arg.required) return false;
      final values = {..._arguments, if (value.isNotEmpty) arg.name: value};
      final command = _command!;
      final rest = command.arguments.skip(_argIndex + 1);
      if (rest.isEmpty || (!tab && rest.every((a) => !a.required))) {
        return _complete(command, m, values, tab);
      }
      final label = chosen?.label ?? m.query.trim();
      if (label.isNotEmpty &&
          !_write(_queryStart, m.end, TokenText('$label '))) {
        return false;
      }
      _arguments = values;
      _argIndex++;
      _startQuery();
      return true;
    }
    if (chosen == null) return false;
    if (chosen is TriggerOption && chosen.arguments.isNotEmpty) {
      final text = '${_continued ? "" : m.rule.trigger}${chosen.label} ';
      if (!_write(m.start, m.end, TokenText(text))) return false;
      _command = chosen;
      _argIndex = 0;
      _startQuery();
      return true;
    }
    return _complete(chosen, m, const {}, tab);
  }

  bool _complete(
    SelectOption item,
    TriggerMatch m,
    Map<String, String> values,
    bool tab,
  ) {
    final selection = TriggerSelection(item, m, Map.unmodifiable(values));
    if (item is TriggerOption) item.onSelect?.call(selection);
    onSelect?.call(selection);
    if (selection.cancelled || _disposed || !identical(match, m)) return false;
    final trigger = _continued ? '' : m.rule.trigger;
    final custom = selection.replacement ?? m.rule.insert?.call(item, m);
    final token =
        custom ??
        (_textOnly
            ? TokenText(
                '${['$trigger${item.label}', ...values.values].join(" ")} ',
              )
            : InputToken(
                type: m.rule.type,
                value: item.value,
                label: [item.label, ...values.values].join(' '),
                data: {
                  'trigger': trigger,
                  if (values.isNotEmpty) 'arguments': selection.arguments,
                },
              ));
    final output = _textOnly && token is InputToken
        ? TokenText(token.label)
        : token;
    final pending = output is InputToken ? selection.resolution : null;
    final end = custom == null && _textOnly && _text.startsWith(' ', m.end)
        ? m.end + 1
        : m.end;
    if (!_write(m.start, end, output, pending: pending)) return false;
    if (pending != null) _watchResolution(pending);
    _clearLevel();
    if (item is TriggerOption && item.after == TriggerAfter.continueChoosing) {
      _continued = true;
      final at = editorSelection?.end ?? _text.length;
      _match = TriggerMatch(m.rule, at, at, '');
      _startQuery();
    } else {
      _dismissAt(m, editorSelection?.end);
      _refresh(force: true, reason: TriggerMenuReason.selection);
      if (!tab && item is TriggerOption && item.after == TriggerAfter.submit) {
        (onSubmit ?? editorAdapter?.submit)?.call();
      }
    }
    return true;
  }
}
