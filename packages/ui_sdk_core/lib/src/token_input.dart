import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'controller.dart';
import 'change_request.dart';
import 'observation.dart';

sealed class TokenInputSegment {
  const TokenInputSegment();
  int get length;
  String get label;
}

final class TokenText extends TokenInputSegment {
  const TokenText(this.label);
  @override
  final String label;
  @override
  int get length => label.length;
}

final class InputToken extends TokenInputSegment {
  const InputToken({
    required this.type,
    required this.value,
    required this.label,
    this.id,
    this.data,
    this.status,
  });
  final String type, value;
  final String? id, status;
  final Object? data;
  @override
  final String label;
  @override
  int get length => 1;
  static InputToken? fromMap(Object? part) {
    if (part case {
      'type': final String type,
      'value': final String value,
      'label': final String label,
    }) {
      final id = part['id'], status = part['status'];
      if (id != null && id is! String ||
          status != null && status != 'pending' && status != 'unresolved') {
        return null;
      }
      return InputToken(
        type: type,
        value: value,
        label: label,
        id: id as String?,
        status: status as String?,
        data: part['data'],
      );
    }
    return null;
  }

  InputToken withId(String id) => InputToken(
    type: type,
    value: value,
    label: label,
    id: id,
    data: data,
    status: status,
  );
}

int _lastId = 0;
final _generated = RegExp(r'^t(\d{1,15})$');

List<TokenInputSegment> _normalize(Iterable<TokenInputSegment> segments) {
  final list = segments.toList(), seen = <String>{};
  for (final t in list.whereType<InputToken>()) {
    final digits = _generated.firstMatch(t.id ?? '')?.group(1);
    if (digits != null) _lastId = math.max(_lastId, int.parse(digits));
  }
  final result = <TokenInputSegment>[];
  for (final s in list) {
    if (s is InputToken) {
      final id = s.id;
      result.add(
        id != null && id.isNotEmpty && seen.add(id)
            ? s
            : s.withId('t${++_lastId}'),
      );
    } else if (s.label.isNotEmpty) {
      if (result.lastOrNull is TokenText) {
        result.add(TokenText(result.removeLast().label + s.label));
      } else {
        result.add(s);
      }
    }
  }
  return List.unmodifiable(result);
}

class TokenCodec {
  const TokenCodec();
  // What follows a label: its closing bracket, the type and the value.
  static final _target = RegExp(r'\]\(([\w-]+):((?:\\[\s\S]|[^\\()])*)\)');

  /// The first unescaped `]` from [at], or the end of [s].
  static int _labelEnd(String s, int at) {
    while (at < s.length && s.codeUnitAt(at) != 93) {
      at += s.codeUnitAt(at) == 92 ? 2 : 1;
    }
    return math.min(at, s.length);
  }

  String format(InputToken t) {
    String escape(String s, RegExp chars) =>
        s.replaceAllMapped(chars, (m) => '\\${m[0]}');
    return '[@${escape(t.label, RegExp(r'[\\\[\]]'))}](${t.type}:${escape(t.value, RegExp(r'[\\()]'))})';
  }

  int _slashes(String s, int end, int start) {
    int i = end;
    while (i > start && s.codeUnitAt(i - 1) == 92) {
      i--;
    }
    return end - i;
  }

  String escapeText(String s, {required bool beforeToken}) {
    final parts = s.split('[@'), out = StringBuffer();
    for (var i = 0; i < parts.length; i++) {
      final part = parts[i], last = i == parts.length - 1;
      out.write(part);
      if (!last || beforeToken) {
        out.write('\\' * _slashes(part, part.length, 0));
      }
      if (!last) out.write(r'\[@');
    }
    return out.toString();
  }

  String encode(List<TokenInputSegment> parts) {
    final result = StringBuffer();
    for (var i = 0; i < parts.length; i++) {
      final s = parts[i];
      result.write(
        s is InputToken
            ? format(s)
            : escapeText(
                s.label,
                beforeToken: i + 1 < parts.length && parts[i + 1] is InputToken,
              ),
      );
    }
    return result.toString();
  }

  List<TokenInputSegment> parse(String s) {
    final parts = <TokenInputSegment>[], plain = StringBuffer();
    int index = 0;
    // Every opener before a closing bracket shares it, so it's read only once.
    var labelEnd = -1;
    Match? target;
    String unescape(String s) =>
        s.replaceAllMapped(RegExp(r'\\([\s\S])'), (m) => m[1]!);
    while (index < s.length) {
      final at = s.indexOf('[@', index);
      if (at < 0) break;
      final slashes = _slashes(s, at, index);
      plain.write(s.substring(index, at - slashes));
      plain.write('\\' * (slashes ~/ 2));
      if (slashes.isEven && labelEnd < at + 2) {
        labelEnd = _labelEnd(s, at + 2);
        target = _target.matchAsPrefix(s, labelEnd);
      }
      final match = slashes.isEven ? target : null;
      if (match == null) {
        plain.write('[@');
        index = at + 2;
      } else {
        parts.add(TokenText(plain.toString()));
        plain.clear();
        parts.add(
          InputToken(
            type: match[1]!,
            value: unescape(match[2]!),
            label: unescape(s.substring(at + 2, labelEnd)),
          ),
        );
        index = match.end;
      }
    }
    parts.add(TokenText('${plain}${s.substring(index)}'));
    return _normalize(parts);
  }
}

String describeInputToken(InputToken token) => switch (token.status) {
  'pending' => '${token.type}, loading',
  'unresolved' => '${token.type}, unresolved',
  _ => token.type,
};

/// Compares committed token ids so selection updates and cancelled edits are quiet.
class TokenAnnouncements {
  TokenAnnouncements(Iterable<TokenInputSegment> initial)
    : _tokens = _byId(initial);

  Map<String, InputToken> _tokens;

  static Map<String, InputToken> _byId(Iterable<TokenInputSegment> value) => {
    for (final token in value.whereType<InputToken>())
      if (token.id case final id?) id: token,
  };

  String? update(
    Iterable<TokenInputSegment> value,
    String Function(InputToken) describe,
  ) {
    final before = _tokens;
    _tokens = _byId(value);
    final messages = <String>[
      for (final token in before.values)
        if (!_tokens.containsKey(token.id))
          'Removed ${describe(token)} ${token.label}',
      for (final token in _tokens.values)
        if (!before.containsKey(token.id))
          'Inserted ${describe(token)} ${token.label}'
        else if (before[token.id]?.status == 'pending' &&
            token.status != 'pending')
          if (token.status == 'unresolved')
            "${token.label} couldn't be resolved"
          else
            '${token.label} ready',
    ];
    return messages.isEmpty ? null : messages.join('. ');
  }
}

enum TokenChangeReason {
  input,
  paste,
  drop,
  cut,
  undo,
  redo,
  remove,
  removePress,
  choose,
  resolve,
  reject,
  reset,
  restore,
  imperative,
}

enum TokenDeletionUnit { character, word, line }

enum TokenDeletion { whole, select, revert }

class TokenInputController with ControllerNotifications {
  final _locks = <Object, bool Function()>{};

  /// Tells whether a mounted editor is disabled or read-only, so a menu that
  /// writes into it, like suggestions, waits. Returns what ends that.
  void Function() bindLocked(bool Function() read) {
    final editor = Object();
    _locks[editor] = read;
    return () => _locks.remove(editor);
  }

  /// Whether every mounted editor is disabled or read-only.
  bool get locked => _locks.isNotEmpty && _locks.values.every((read) => read());

  TokenInputController({
    List<TokenInputSegment> initial = const [],
    List<TokenInputSegment>? controlledValue,
    this.codec = const TokenCodec(),
    this.onChange,
    this.historyLimit = 100,
    this.copyAsLabel = false,
    this.groupDelay = const Duration(milliseconds: 500),
    this.clock,
    this.deletion = TokenDeletion.whole,
  }) : assert(historyLimit >= 0),
       _controlled = controlledValue != null,
       _initial = _normalize(initial) {
    _value = controlledValue == null ? _initial : _normalize(controlledValue);
    _start = _end = length;
  }
  final bool copyAsLabel;
  final TokenCodec codec;
  final TokenDeletion deletion;
  final int historyLimit;
  final Duration groupDelay;
  final Duration Function()? clock;
  final _watch = Stopwatch()..start();
  String? _group;
  Duration _lastEdit = Duration.zero;
  void sealHistory() => _group = null;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  final _submitHolds = <bool Function()>[];

  /// Holds the editor's submit shortcut while [hold] returns true, like while
  /// a suggestion menu on this editor is open. Returns the call that removes it.
  void Function() holdSubmit(bool Function() hold) {
    _submitHolds.add(hold);
    return () => _submitHolds.remove(hold);
  }

  /// Whether the submit shortcut waits, like for an open suggestion menu.
  bool get submitHeld => _submitHolds.any((hold) => hold());

  final void Function(ValueChange<List<TokenInputSegment>, TokenChangeReason>)?
  onChange;
  final List<TokenInputSegment> _initial;
  final bool _controlled;
  final _request = ChangeRequest();
  final _settledProposals = Expando<void Function()>();
  ({List<TokenInputSegment> value, int start, int end, void Function() record})?
  _proposed;
  ({List<TokenInputSegment> value, int start, int end})? _cancelledEdit;
  List<TokenInputSegment> get initialValue => _initial;

  bool _sameValue(
    List<TokenInputSegment> next,
    List<TokenInputSegment> current,
  ) =>
      next.length == current.length &&
      next.indexed.every((part) {
        final (index, segment) = part;
        final previous = current[index];
        if (segment is InputToken && previous is InputToken) {
          return segment.id == previous.id &&
              segment.type == previous.type &&
              segment.value == previous.value &&
              segment.label == previous.label &&
              segment.data == previous.data &&
              segment.status == previous.status;
        }
        return segment is TokenText &&
            previous is TokenText &&
            segment.label == previous.label;
      });

  /// Applies an owner update. An echoed edit keeps its caret and undo entry.
  void syncValue(Iterable<TokenInputSegment> segments) {
    final value = _normalize(segments);
    _request.sync(() {
      final proposed = _proposed;
      _proposed = null;
      if (_sameValue(value, _value)) return;
      final cancelled = _cancelledEdit;
      _cancelledEdit = null;
      if (proposed != null && _sameValue(value, proposed.value)) {
        proposed.record();
        _start = proposed.start;
        _end = proposed.end;
      } else {
        sealHistory();
        if (cancelled != null && _sameValue(value, cancelled.value)) {
          _start = cancelled.start;
          _end = cancelled.end;
        } else {
          final length = value.fold(0, (sum, part) => sum + part.length);
          _start = _start.clamp(0, length);
          _end = _end.clamp(_start, length);
        }
      }
      _value = value;
      notifyListeners();
      for (final token in value.whereType<InputToken>()) {
        final settle = _settledProposals[token];
        if (settle != null) {
          _settledProposals[token] = null;
          scheduleMicrotask(settle);
        }
      }
    });
  }

  late List<TokenInputSegment> _value;
  List<TokenInputSegment> get value => _value;
  int get length => _value.fold(0, (n, s) => n + s.length);
  String get offsetText =>
      _value.map((s) => s is InputToken ? '\uFFFC' : s.label).join();
  String get label => _value.map((s) => s.label).join();
  String get text => codec.encode(_value);
  late int _start, _end;
  int get start => _start;
  int get end => _end;
  Set<String> get selectedTokenIds => {
    if (start != end)
      for (final token in slice(start, end).whereType<InputToken>()) token.id!,
  };
  final _undo = <(List<TokenInputSegment>, int, int)>[],
      _redo = <(List<TokenInputSegment>, int, int)>[];
  void select(int a, int b) {
    final start = math.min(a, b).clamp(0, length),
        end = math.max(a, b).clamp(0, length);
    if (_start == start && _end == end) return;
    sealHistory();
    _start = start;
    _end = end;
    notifyListeners();
  }

  List<TokenInputSegment> slice(int a, int b) {
    final result = <TokenInputSegment>[];
    int at = 0;
    for (final s in _value) {
      final from = math.max(0, a - at), to = math.min(s.length, b - at);
      if (from < to) {
        result.add(
          s is InputToken ? s : TokenText(s.label.substring(from, to)),
        );
      }
      at += s.length;
      if (at >= b) break;
    }
    return result;
  }

  bool _apply(
    List<TokenInputSegment> next,
    int start,
    int end,
    TokenChangeReason reason,
    void Function() history,
  ) {
    if (_sameValue(next, value)) {
      select(start, end);
      return false;
    }
    return _request.run(
      () {
        final event = ValueChange(next, reason);
        onChange?.call(event);
        _cancelledEdit = event.cancelled
            ? (value: next, start: start, end: end)
            : null;
        return !event.cancelled;
      },
      () {
        if (_controlled) {
          _proposed = (value: next, start: start, end: end, record: history);
        } else {
          history();
          _value = next;
          _start = start;
          _end = end;
          notifyListeners();
        }
      },
    );
  }

  /// Replaces the whole value. Returns whether it changed. Writing the value
  /// the editor holds leaves the caret where it is, and writing back an edit
  /// the owner canceled keeps that edit's caret.
  bool setValue(Iterable<TokenInputSegment> segments) {
    final next = _normalize(segments);
    if (_sameValue(next, _value)) return false;
    final cancelled = _cancelledEdit;
    final selection = cancelled != null && _sameValue(next, cancelled.value)
        ? (cancelled.start, cancelled.end)
        : null;
    return replace(0, length, next, selection: selection);
  }

  /// Empties the value. Returns whether it changed.
  bool clear() => replace(0, length, const []);

  /// Replaces the range from [a] to [b] with [content] as one undoable step.
  ///
  /// With [spaceAfterToken], a lone token gets a space after it unless
  /// whitespace follows, and the caret lands after that space, like
  /// upstream's `insert` and editor `replace`. [insert], [replacePending] and
  /// a trigger menu's choice pass it.
  bool replace(
    int a,
    int b,
    Iterable<TokenInputSegment> content, {
    TokenChangeReason reason = TokenChangeReason.imperative,
    (int, int)? selection,
    bool spaceAfterToken = false,
  }) {
    final from = math.min(a, b).clamp(0, length),
        to = math.max(a, b).clamp(0, length);
    final insert = content.toList();
    if (spaceAfterToken &&
        insert.length == 1 &&
        insert.single is InputToken &&
        !_whitespaceAt(to)) {
      insert.add(const TokenText(' '));
    }
    if (from == to && insert.every((s) => s.length == 0)) return false;
    final next = _normalize([
      ...slice(0, from),
      ...insert,
      ...slice(to, length),
    ]);
    final caret = insert.fold(from, (n, s) => n + s.length);
    final textOnly = insert.every((s) => s is TokenText);
    final group =
        reason == TokenChangeReason.input &&
            from == to &&
            textOnly &&
            !insert.any((s) => RegExp(r'\s').hasMatch(s.label))
        ? 'insert'
        : (reason == TokenChangeReason.remove ||
                  reason == TokenChangeReason.input) &&
              start == end &&
              insert.isEmpty &&
              slice(from, to).every((s) => s is TokenText)
        ? (from < start ? 'backspace' : 'delete')
        : null;

    final (base, extent) = selection ?? (caret, caret);
    final nextLength = length - (to - from) + (caret - from);
    final nextStart = math.min(base, extent).clamp(0, nextLength);
    final nextEnd = math.max(base, extent).clamp(nextStart, nextLength);
    return _apply(next, nextStart, nextEnd, reason, () {
      final time = clock?.call() ?? _watch.elapsed;
      final join =
          group != null && group == _group && time - _lastEdit < groupDelay;
      _lastEdit = time;
      _group = group;
      if (historyLimit > 0 && !join) {
        if (_undo.length >= historyLimit) _undo.removeAt(0);
        _undo.add((_value, _start, _end));
      }
      _redo.clear();
    });
  }

  bool _whitespaceAt(int offset) {
    final next = slice(offset, offset + 1);
    return next.isNotEmpty &&
        next.first is TokenText &&
        RegExp(r'^\s').hasMatch(next.first.label);
  }

  /// Inserts [content] over the selection as one undoable step. A lone token
  /// gets a space after it unless whitespace follows, and the caret lands
  /// after that space.
  bool insert(
    Iterable<TokenInputSegment> content, {
    TokenChangeReason reason = TokenChangeReason.imperative,
  }) => replace(start, end, content, reason: reason, spaceAfterToken: true);
  ({String plain, String html}) clipboard() {
    final selected = slice(start, end), encoded = codec.encode(selected);
    final label = selected.map((s) => s.label).join();
    const escape = HtmlEscape();
    return (
      plain: copyAsLabel ? label : encoded,
      html:
          '<span data-ui-tokens="${escape.convert(encoded)}">${escape.convert(label)}</span>',
    );
  }

  /// Pastes [plain], or the tokens a token input marked in [html] when they
  /// read the same as [plain].
  ///
  /// The clipboard can come from anywhere, so a token's value may not belong to
  /// its label. Before acting on one, look its value up again, or cancel a
  /// [TokenChangeReason.paste] change in [onChange].
  bool pasteClipboard(
    String plain, {
    String html = '',
    TokenChangeReason reason = TokenChangeReason.paste,
  }) {
    final marker = RegExp(
      r'data-ui-tokens="([^"]*)"',
    ).firstMatch(html)?.group(1);
    final marked = marker?.replaceAllMapped(
      RegExp(r'&(?:amp|quot|apos|lt|gt|#39|#47|#x27|#x2F);'),
      (m) => const {
        '&amp;': '&',
        '&quot;': '"',
        '&apos;': "'",
        '&#39;': "'",
        '&#x27;': "'",
        '&#x2F;': '/',
        '&#47;': '/',
        '&lt;': '<',
        '&gt;': '>',
      }[m[0]]!,
    );
    if (marked != null) {
      // Windows writes the clipboard's plain text with its own line breaks.
      String lines(String text) => text.replaceAll('\r\n', '\n');
      final parts = codec.parse(marked), seen = lines(plain);
      if (seen == lines(marked) ||
          seen == lines(parts.map((s) => s.label).join())) {
        return insert(parts, reason: reason);
      }
    }
    return insert(codec.parse(plain), reason: reason);
  }

  /// The value as agents read it: strings and token maps.
  List<Object?> get agentValue => _agentValue;
  List<Object?> get _agentValue => [
    for (final part in value)
      if (part is InputToken)
        {
          'type': part.type,
          'value': part.value,
          'label': part.label,
          'id': part.id,
          if (part.status != null) 'status': part.status,
          if (part.data != null) 'data': part.data,
        }
      else
        part.label,
  ];

  static List<TokenInputSegment>? _segments(List parts) {
    final result = <TokenInputSegment>[];
    for (final part in parts) {
      if (part is String) {
        result.add(TokenText(part));
      } else if (InputToken.fromMap(part) case final token?) {
        result.add(token);
      } else {
        return null;
      }
    }
    return result;
  }

  bool removeToken(String id, {bool pointer = false}) {
    var offset = 0;
    for (final part in value) {
      if (part is InputToken && part.id == id) {
        int adjust(int at) => at > offset ? at - 1 : at;
        return replace(
          offset,
          offset + 1,
          [],
          reason: pointer
              ? TokenChangeReason.removePress
              : TokenChangeReason.imperative,
          selection: pointer ? (adjust(start), adjust(end)) : null,
        );
      }
      offset += part.length;
    }
    return false;
  }

  bool _agentInsert(List<Object?> args) {
    if (args.isEmpty || args.length > 2) return false;
    final content = args.first;
    final parts = _segments(content is List ? content : [content]);
    if (parts == null) return false;
    var a = start, b = end;
    if (args.length == 2) {
      final options = args.last;
      if (options is! Map) return false;
      switch (options['at']) {
        case 'end':
          a = b = length;
        case 'caret' || null:
          break;
        case {'start': final int x, 'end': final int y}:
          a = x.clamp(0, length);
          b = y.clamp(a, length);
        default:
          return false;
      }
    }
    if (parts.length == 1 &&
        parts.single is InputToken &&
        (b == length || offsetText[b].trim().isNotEmpty)) {
      parts.add(const TokenText(' '));
    }
    return replace(a, b, parts);
  }

  void bindObservation(
    ValueObservationBinding<List<Object?>> binding,
    ObservationRegistry? registry, {
    required String label,
    required bool Function() locked,
  }) {
    binding.bind(
      registry,
      this,
      component: 'token-input',
      key: 'value',
      read: () => _agentValue,
      write: writeAgentValue,
      locked: locked,
      label: label,
      extraActions: agentActions,
    );
  }

  /// Replaces the value with an agent's parts: strings and token maps.
  bool writeAgentValue(List parts) {
    final next = _segments(parts);
    return next != null && replace(0, length, next);
  }

  /// The agent actions of the observed field: setValue, insert, clear and
  /// removeToken.
  Map<String, AgentMethod> agentActions() => {
    'setValue': (args) =>
        args.length == 1 &&
        args.first is List &&
        writeAgentValue(args.first as List),
    'insert': _agentInsert,
    'clear': (args) => args.isEmpty && replace(0, length, []),
    'removeToken': (args) =>
        args.length == 1 &&
        args.first is String &&
        removeToken(args.first as String),
  };

  /// Rewrites the token with [id] everywhere, history included, without an
  /// undo step or a caret move. The token keeps its id.
  bool updateToken(String id, InputToken Function(InputToken token) patch) {
    List<TokenInputSegment> rewrite(List<TokenInputSegment> segments) =>
        List.unmodifiable([
          for (final s in segments)
            s is InputToken && s.id == id ? patch(s).withId(id) : s,
        ]);
    for (final history in [_undo, _redo]) {
      for (var i = 0; i < history.length; i++) {
        final (segments, start, end) = history[i];
        history[i] = (rewrite(segments), start, end);
      }
    }
    if (!value.any((s) => s is InputToken && s.id == id)) return false;
    return _apply(
      rewrite(value),
      start,
      end,
      TokenChangeReason.imperative,
      () {},
    );
  }

  /// Pastes [text], with the tokens written in it. As with [pasteClipboard],
  /// a token's value may not belong to its label.
  bool paste(String text) =>
      insert(codec.parse(text), reason: TokenChangeReason.paste);
  bool reset() => replace(0, length, _initial, reason: TokenChangeReason.reset);
  int _boundary(int at, bool backward, TokenDeletionUnit unit) {
    final text = offsetText;
    if (unit == TokenDeletionUnit.line) {
      if (backward) {
        if (at == 0) return 0;
        final start = text.lastIndexOf('\n', at - 1) + 1;
        return start == at ? at - 1 : start;
      }
      final end = text.indexOf('\n', at);
      return end < 0
          ? text.length
          : end == at
          ? at + 1
          : end;
    }
    final step = backward ? -1 : 1, initial = at;
    String? adjacent() => (backward ? at == 0 : at == text.length)
        ? null
        : text[backward ? at - 1 : at];
    if (adjacent() == '\uFFFC') return at + step;
    var char = adjacent();
    while (char != null && char.trim().isEmpty && char != '\n') {
      at += step;
      char = adjacent();
    }
    while (char != null && char.trim().isNotEmpty && char != '\uFFFC') {
      at += step;
      char = adjacent();
    }
    return at == initial && adjacent() != null ? at + step : at;
  }

  bool delete({
    bool backward = true,
    TokenDeletionUnit unit = TokenDeletionUnit.character,
  }) {
    int a = start, b = end;
    if (a == b && unit != TokenDeletionUnit.character) {
      final boundary = _boundary(a, backward, unit);
      return replace(a, boundary, [], reason: TokenChangeReason.remove);
    }
    if (a == b) {
      if (backward) {
        a--;
      } else {
        b++;
      }
      final s = slice(a, b).firstOrNull;
      if (s == null) return false;
      if (s is InputToken && deletion == TokenDeletion.select) {
        select(a, b);
        return true;
      }
      if (s is InputToken && deletion == TokenDeletion.revert) {
        final trigger = switch (s.data) {
          {'trigger': final String prefix} => prefix,
          _ => '',
        };
        return replace(a, b, [
          TokenText(trigger + s.label),
        ], reason: TokenChangeReason.remove);
      }
      if (s is TokenText && (backward ? a > 0 : b < length)) {
        final index = backward ? a - 1 : a, text = offsetText;
        if (text.codeUnitAt(index) >> 10 == 0x36 &&
            text.codeUnitAt(index + 1) >> 10 == 0x37) {
          if (backward) {
            a--;
          } else {
            b++;
          }
        }
      }
    }
    return replace(a, b, [], reason: TokenChangeReason.remove);
  }

  /// Resolves the inserted token wherever it survives, including undo and redo.
  bool replacePending(
    int from,
    int to,
    InputToken token,
    Future<InputToken?> resolution, {
    TokenChangeReason reason = TokenChangeReason.choose,
  }) {
    final pending = InputToken(
      type: token.type,
      value: token.value,
      label: token.label,
      id: token.id,
      data: token.data,
      status: 'pending',
    );
    final start = math.min(from, to).clamp(0, length);
    final before = value;
    final inserted = replace(
      from,
      to,
      [pending],
      reason: reason,
      spaceAfterToken: true,
    );
    InputToken? insertedToken() {
      var at = 0;
      for (final part in _proposed?.value ?? value) {
        if (part is InputToken &&
            at == start &&
            part.status == 'pending' &&
            part.type == pending.type &&
            part.value == pending.value &&
            !before.any((previous) => identical(previous, part))) {
          return part;
        }
        at += part.length;
      }
      return null;
    }

    final instance = inserted ? insertedToken() : null;
    void settle(InputToken? result) {
      if (instance == null) return;
      if (_proposed?.value.any((part) => identical(part, instance)) == true) {
        _settledProposals[instance] = () => _settle(instance, result);
      } else {
        _settle(instance, result);
      }
    }

    resolution.then(
      (result) {
        if (instance != null) {
          final finalToken = result ?? token;
          settle(
            InputToken(
              type: finalToken.type,
              value: finalToken.value,
              label: finalToken.label,
              id: instance.id,
              data: finalToken.data,
              status: finalToken.status,
            ),
          );
        }
      },
      onError: (Object error, StackTrace stack) {
        settle(null);
      },
    );
    return inserted;
  }

  void _settle(InputToken token, InputToken? result) {
    (List<TokenInputSegment>, int, int) rewrite(
      (List<TokenInputSegment>, int, int) entry,
    ) {
      final (segments, start, end) = entry;
      final index = segments.indexOf(token);
      if (index < 0) return entry;
      final at = segments.take(index).fold(0, (offset, s) => offset + s.length);
      final next = _normalize([
        for (final s in segments)
          if (!identical(s, token)) s else if (result != null) result,
      ]);
      return (
        next,
        start - (result == null && start > at ? 1 : 0),
        end - (result == null && end > at ? 1 : 0),
      );
    }

    void updateHistory() {
      for (final history in [_undo, _redo]) {
        for (var i = 0; i < history.length; i++) {
          history[i] = rewrite(history[i]);
        }
      }
    }

    final (next, start, end) = rewrite((_value, _start, _end));
    if (identical(next, _value)) {
      updateHistory();
      return;
    }
    _apply(
      next,
      start,
      end,
      result == null ? TokenChangeReason.reject : TokenChangeReason.resolve,
      updateHistory,
    );
  }

  bool history({bool redo = false}) {
    final source = redo ? _redo : _undo, target = redo ? _undo : _redo;
    if (source.isEmpty) return false;
    final (value, start, end) = source.last;
    return _apply(
      value,
      start,
      end,
      redo ? TokenChangeReason.redo : TokenChangeReason.undo,
      () {
        sealHistory();
        source.removeLast();
        target.add((_value, _start, _end));
      },
    );
  }
}
