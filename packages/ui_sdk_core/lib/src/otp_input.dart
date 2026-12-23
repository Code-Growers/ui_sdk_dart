import 'dart:async';

import 'controller.dart';
import 'change_request.dart';
import 'package:unorm_dart/unorm_dart.dart' as unorm;

enum OtpPattern { digits, letters, alphanumeric }

enum OtpReason { input, paste, undo, redo, reset, restore, imperative }

typedef OtpSelection = ({int start, int end});
typedef OtpSlot = ({String? character, bool active, bool caret});

/// Where a native [selection] lands in a code of [length] characters out of
/// [maxLength] slots: a collapsed caret moves onto the character under it, so
/// that slot is the one typing replaces. Null keeps the selection: a real
/// range, an empty code, or the empty slot after a code that isn't full.
/// [previous] is the selection before, which tells ArrowLeft from a click.
({int start, int end, bool backward})? otpSlotSelection(
  OtpSelection selection,
  OtpSelection? previous,
  int length,
  int maxLength,
) {
  final caret = selection.start;
  if (selection.start != selection.end || length == 0) return null;
  if (caret == length && length < maxLength) return null;
  if (caret >= maxLength) {
    return (start: maxLength - 1, end: maxLength, backward: true);
  }
  if (caret == 0) return (start: 0, end: 1, backward: false);
  final backward = previous != null && caret < previous.end;
  // From a selected slot, ArrowLeft collapses to that slot's start, which is
  // one slot back. From the empty slot at the end, it's the last character.
  final wasInserting =
      previous != null &&
      previous.start == previous.end &&
      previous.start < maxLength;
  final index = backward && !wasInserting ? caret - 1 : caret;
  return (start: index, end: index + 1, backward: backward);
}

class _OtpDraft {
  _OtpDraft(this.value, this.selection);
  final String value;
  OtpSelection selection;
}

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
  _OtpDraft? _draft;

  /// The native editor keeps an accepted edit until the controlled owner renders.
  String get editingValue => _draft?.value ?? value;
  OtpSelection get editingSelection => _draft?.selection ?? selection;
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

  bool _fits(String text) =>
      text.runes.every((r) => _accepts(String.fromCharCode(r)));

  String _clean(String input) => String.fromCharCodes(
    input.runes.where((r) => _accepts(String.fromCharCode(r))),
  ).split('').take(length).join();
  OtpSelection _endFor(String code) => (
    start: code.length == length ? length - 1 : code.length,
    end: code.length,
  );
  OtpSelection get _end => _endFor(value);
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
    final a = start.clamp(0, editingValue.length),
        b = end.clamp(0, editingValue.length);
    final next = (start: a < b ? a : b, end: a > b ? a : b);
    if (next == editingSelection) return;
    if (_draft case final draft?) {
      draft.selection = next;
      if (draft.value == value) _selection = next;
    } else {
      _selection = next;
    }
    notifyListeners();
  }

  /// Mirrors the native editor's selection, first moving a collapsed caret
  /// onto the character under it (see [otpSlotSelection]). Right after a
  /// deletion the caret stays where the character was, so typing puts one
  /// back there and the characters after it keep their slots.
  void selectNative(int start, int end, {bool afterDelete = false}) {
    final current = (
      start: start < end ? start : end,
      end: start < end ? end : start,
    );
    final next = afterDelete && current.start == current.end
        ? null
        : otpSlotSelection(
            current,
            editingSelection,
            editingValue.length,
            length,
          );
    select(next?.start ?? current.start, next?.end ?? current.end);
  }

  void pressSlot(int index) {
    if (disabled) return;
    focus();
    final end = _endFor(editingValue);
    select(index.clamp(0, end.start), (index + 1).clamp(0, end.end));
  }

  bool key(String key, {bool rtl = false}) {
    final start = editingSelection.start, end = editingSelection.end;
    final limit = _endFor(editingValue);
    final i = switch (key) {
      'Home' => 0,
      'End' => limit.start,
      'ArrowLeft' when !rtl => start - (end - start <= 1 ? 1 : 0),
      'ArrowRight' when rtl => start - (end - start <= 1 ? 1 : 0),
      'ArrowRight' || 'ArrowLeft' => start + (end == start ? 0 : 1),
      _ => null,
    };
    if (i == null || disabled) return false;
    final pos = i.clamp(0, limit.start);
    select(pos, (pos + 1).clamp(0, limit.end));
    return true;
  }

  late final _latest = LatestValue<String>(() => _value);

  void syncValue(String next) => _request.sync(() {
    _latest.clear();
    final cleaned = _clean(next);
    if (cleaned == value) return;
    _value = cleaned;
    final draft = _draft;
    _selection = draft != null && draft.value == value ? draft.selection : _end;
    notifyListeners();
  });

  bool _write(String next, OtpReason reason) {
    if (next == _latest.value) return false;
    final accepted = _request.run(
      () {
        final change = ValueChange(next, reason);
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlled) {
          _latest.ask(next);
        } else {
          syncValue(next);
        }
      },
    );
    if (!accepted) return false;
    if (next.length == length &&
        reason != OtpReason.reset &&
        reason != OtpReason.restore) {
      onCommit?.call(next, reason);
    }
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
    if (disabled || readOnly) return false;
    if (text.length > length || !_fits(text)) {
      final code = normalizeInsertion(text);
      if (code == null || code.length > length) {
        _draft = null;
        return false;
      }
      caret -= (text.length - code.length).clamp(0, text.length);
      text = code;
    }
    final previous = value;
    final changed = _write(text, reason);
    _draft = null;
    if (!changed) return false;
    final i = caret.clamp(0, _endFor(text).start);
    // A deletion leaves a gap for the replacement digit.
    final end = deleting ? i : (i + 1).clamp(0, text.length);
    if (value == text) {
      select(i, end);
    } else if (controlled && value == previous) {
      final draft = _OtpDraft(text, (start: i, end: end));
      _draft = draft;
      scheduleMicrotask(() {
        if (!identical(_draft, draft)) return;
        _draft = null;
        notifyListeners();
      });
    }
    return true;
  }

  static final _spaces = RegExp(r'[\s\u00a0\-\u2010-\u2015]'),
      _decimal = RegExp(r'^\p{Nd}$', unicode: true);
  String? normalizeInsertion(String input) {
    final folded = unorm.nfkc(input).replaceAll(_spaces, '');
    if (folded.isEmpty) return null;
    if (_fits(folded)) return folded;
    final plain = String.fromCharCodes(
      folded.runes.map((r) {
        if (!_decimal.hasMatch(String.fromCharCode(r))) return r;
        var start = r;
        while (start > 0 && _decimal.hasMatch(String.fromCharCode(start - 1))) {
          start--;
        }
        return 48 + (r - start) % 10;
      }),
    );
    return _fits(plain) ? plain : null;
  }

  /// The value and caret after inserting at the selected slots.
  ({String value, int caret})? insertion(String text) {
    if (disabled || readOnly) return null;
    final code = normalizeInsertion(text);
    if (code == null) return null;
    final all = code.length >= length
        ? code
        : editingValue.replaceRange(
            editingSelection.start,
            editingSelection.end,
            code,
          );
    return (
      value: all.substring(0, all.length.clamp(0, length)),
      caret: code.length >= length
          ? length
          : editingSelection.start + code.length,
    );
  }

  bool insert(String text, {OtpReason reason = OtpReason.paste}) {
    final next = insertion(text);
    return next != null && edit(next.value, next.caret, reason: reason);
  }
}
