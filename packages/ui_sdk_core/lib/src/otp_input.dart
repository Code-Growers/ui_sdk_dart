import 'controller.dart';
import 'change_request.dart';
import 'package:unorm_dart/unorm_dart.dart' as unorm;

enum OtpPattern { digits, letters, alphanumeric }

enum OtpReason { input, paste, undo, redo, reset, restore, imperative }

typedef OtpSelection = ({int start, int end});
typedef OtpSlot = ({String? character, bool active, bool caret});

class OtpController with ControllerNotifications {
  OtpController({
    this.length = 6,
    this.pattern = OtpPattern.digits,
    this.customPattern,
    String initial = '',
    this.disabled = false,
    this.readOnly = false,
    this.controlled = false,
    this.onChange,
    this.onCommit,
  }) {
    if (length < 1) throw ArgumentError.value(length, 'length');
    _initial = _clean(initial);
    _value = _initial;
    _selection = _end;
  }
  final int length;
  final OtpPattern pattern;
  final RegExp? customPattern;
  final bool disabled, readOnly, controlled;
  final void Function(ValueChange<String, OtpReason>)? onChange;
  final void Function(String, OtpReason)? onCommit;
  late final String _initial;
  final _request = ChangeRequest();
  late String _value;
  late OtpSelection _selection;
  bool _focused = false;
  String get value => _value;
  bool get focused => _focused;
  bool get complete => value.length == length;
  OtpSelection get selection => _selection;
  String get characterClass => customPattern != null
      ? '.'
      : switch (pattern) {
          OtpPattern.digits => '[0-9]',
          OtpPattern.letters => '[A-Za-z]',
          OtpPattern.alphanumeric => '[A-Za-z0-9]',
        };
  late final RegExp _allowed = customPattern ?? RegExp(characterClass);
  bool _accepts(String char) {
    final match = _allowed.matchAsPrefix(char);
    return match != null && match.end == char.length;
  }

  String _clean(String input) => String.fromCharCodes(
    input.runes.where((r) => _accepts(String.fromCharCode(r))),
  ).split('').take(length).join();
  OtpSelection get _end =>
      (start: complete ? length - 1 : value.length, end: value.length);
  List<OtpSlot> get slots => List.generate(length, (i) {
    final active =
        focused &&
        (selection.start == selection.end
            ? i == selection.start
            : i >= selection.start && i < selection.end);
    return (
      character: i < value.length ? value[i] : null,
      active: active,
      caret: active && i >= value.length,
    );
  }, growable: false);

  /// Slot ranges in display order. Each end is exclusive.
  Iterable<({int start, int end})> slotGroups(Iterable<int> groupStarts) sync* {
    final boundaries = groupStarts.toSet();
    var start = 0;
    for (var end = 1; end <= length; end++) {
      if (end == length || boundaries.contains(end)) {
        yield (start: start, end: end);
        start = end;
      }
    }
  }

  int _focusRequest = 0;
  int get focusRequest => _focusRequest;
  void focus() {
    if (disabled) return;
    _focusRequest++;
    notifyListeners();
  }

  void didFocus(bool next) {
    if (next == focused || disabled && next) return;
    _focused = next;
    _selection = _end;
    notifyListeners();
  }

  void select(int start, int end) {
    final a = start.clamp(0, value.length), b = end.clamp(0, value.length);
    final next = (start: a < b ? a : b, end: a > b ? a : b);
    if (next == selection) return;
    _selection = next;
    notifyListeners();
  }

  void pressSlot(int index) {
    if (disabled) return;
    focus();
    select(index.clamp(0, _end.start), (index + 1).clamp(0, value.length));
  }

  bool key(String key, {bool rtl = false}) {
    final start = selection.start, end = selection.end;
    final i = switch (key) {
      'Home' => 0,
      'End' => _end.start,
      'ArrowLeft' when !rtl => start - (end - start <= 1 ? 1 : 0),
      'ArrowRight' when rtl => start - (end - start <= 1 ? 1 : 0),
      'ArrowRight' || 'ArrowLeft' => start + (end == start ? 0 : 1),
      _ => null,
    };
    if (i == null || disabled) return false;
    final pos = i.clamp(0, _end.start);
    select(pos, (pos + 1).clamp(0, value.length));
    return true;
  }

  void syncValue(String next) => _request.sync(() {
    final cleaned = _clean(next);
    if (cleaned == value) return;
    _value = cleaned;
    _selection = _end;
    notifyListeners();
  });

  bool _write(String next, OtpReason reason) {
    if (next == value) return false;
    final accepted = _request.run(
      () {
        final change = ValueChange(next, reason);
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (!controlled) syncValue(next);
      },
    );
    if (!accepted) return false;
    if (next.length == length &&
        reason != OtpReason.reset &&
        reason != OtpReason.restore)
      onCommit?.call(next, reason);
    return true;
  }

  bool setValue(String next, {OtpReason reason = OtpReason.imperative}) =>
      _write(_clean(next), reason);
  bool clear() => setValue('');
  bool reset() => setValue(_initial, reason: OtpReason.reset);
  bool edit(
    String text,
    int caret, {
    OtpReason reason = OtpReason.input,
    bool deleting = false,
  }) {
    if (disabled ||
        readOnly ||
        text.length > length ||
        !text.runes.every((r) => _accepts(String.fromCharCode(r))))
      return false;
    final changed = _write(text, reason);
    if (changed && value == text) {
      final i = caret.clamp(0, _end.start);
      // Typing after deletion inserts into the gap instead of overwriting its neighbor.
      select(i, deleting ? i : (i + 1).clamp(0, value.length));
    }
    return changed;
  }

  static final _spaces = RegExp(r'[\s\u00a0\-\u2010-\u2015]'),
      _decimal = RegExp(r'^\p{Nd}$', unicode: true);
  String? normalizeInsertion(String input) {
    final folded = unorm.nfkc(input).replaceAll(_spaces, '');
    if (folded.isEmpty) return null;
    if (folded.runes.every((r) => _accepts(String.fromCharCode(r))))
      return folded;
    final plain = String.fromCharCodes(
      folded.runes.map((r) {
        if (!_decimal.hasMatch(String.fromCharCode(r))) return r;
        var start = r;
        while (start > 0 && _decimal.hasMatch(String.fromCharCode(start - 1)))
          start--;
        return 48 + (r - start) % 10;
      }),
    );
    return plain.runes.every((r) => _accepts(String.fromCharCode(r)))
        ? plain
        : null;
  }

  /// The value and caret after inserting at the selected slots.
  ({String value, int caret})? insertion(String text) {
    if (disabled || readOnly) return null;
    final code = normalizeInsertion(text);
    if (code == null) return null;
    final all = code.length >= length
        ? code
        : value.replaceRange(selection.start, selection.end, code);
    return (
      value: all.substring(0, all.length.clamp(0, length)),
      caret: code.length >= length ? length : selection.start + code.length,
    );
  }

  bool insert(String text, {OtpReason reason = OtpReason.paste}) {
    final next = insertion(text);
    return next != null && edit(next.value, next.caret, reason: reason);
  }
}
