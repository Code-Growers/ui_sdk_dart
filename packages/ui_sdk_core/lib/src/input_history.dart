/// The text field a history key was pressed in, as a renderer reads it.
///
/// [type] is `textarea` for a multi-line field, or the input's type, like
/// `text` or `email`.
final class HistoryField {
  HistoryField({
    required this.type,
    required this.value,
    int? selectionStart,
    int? selectionEnd,
    this.readOnly = false,
    this.expanded = false,
    this.open = false,
    this.sameRow,
    this.setCaret,
  }) : selectionStart = selectionStart ?? value.length,
       selectionEnd = selectionEnd ?? selectionStart ?? value.length;

  final String type, value;
  final int selectionStart, selectionEnd;

  /// Whether the field is read-only.
  final bool readOnly;

  /// Whether the field carries `aria-expanded="true"`, like an open combobox.
  final bool expanded;

  /// Whether a menu open on the field marks it with `data-open`. A textarea
  /// can't carry `aria-expanded`, so this stands in for it.
  final bool open;

  /// Whether two caret offsets sit on the same visual row. A long line wraps,
  /// so only its first or last row is the edge. Without it, a line without a
  /// newline is one row.
  final bool Function(int a, int b)? sameRow;

  /// Puts the caret at an offset, after a value is brought back.
  final void Function(int offset)? setCaret;
}

/// A key pressed in a field with input history.
final class HistoryKey {
  HistoryKey(
    this.key, {
    this.field,
    this.alt = false,
    this.ctrl = false,
    this.meta = false,
    this.shift = false,
    this.composing = false,
    this.defaultPrevented = false,
    this.event,
  });

  final String key;
  final HistoryField? field;
  final bool alt, ctrl, meta, shift, composing, defaultPrevented;

  /// The renderer's own event, handed on to [InputHistory] `write`.
  final Object? event;
}

/// The input types whose arrow keys don't do anything else.
const _recallableTypes = {'text', 'search', 'url', 'tel'};

bool _atTextEdge(String direction, HistoryKey key) {
  final field = key.field;
  if (field == null) return true;
  if (field.type != 'textarea') return _recallableTypes.contains(field.type);
  final value = field.value;
  final caret = field.selectionStart;
  if (caret != field.selectionEnd) return false;
  final end = direction == 'up' ? 0 : value.length;
  if (caret == end) return true;
  final between = direction == 'up'
      ? value.substring(0, caret)
      : value.substring(caret);
  if (between.contains('\n')) return false;
  // A long line wraps, so only its first or last visual row is the edge.
  return field.sameRow?.call(caret, end) ?? true;
}

bool _sameEntries<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!identical(a[i], b[i]) && a[i] != b[i]) return false;
  }
  return true;
}

/// Steps through earlier values with the arrow keys, like a terminal or a
/// chat box: ArrowUp brings back the previous value, ArrowDown the next, and
/// ArrowDown past the newest brings back what was being typed. Edits to a
/// value brought back last until [entries] changes, like after a send.
///
/// [write] shows a value as if the user typed it; returning `false` means the
/// change was canceled. [atEdge] says whether the caret can't move any
/// further, so the arrow reaches the earlier values; it defaults to the first
/// and last line of a textarea, and anywhere in a text input. With
/// [getEntryKey], values are matched by key: values made again from the same
/// messages keep their place, and so does the value shown when a new one
/// arrives. Without it, any change starts over.
final class InputHistory<T> {
  InputHistory({
    required List<T>? Function() entries,
    required T Function() read,
    required bool? Function(T value, HistoryKey key) write,
    bool Function(String direction, HistoryKey key)? atEdge,
    String Function(T entry)? getEntryKey,
  }) : _entries = entries,
       _read = read,
       _write = write,
       _atEdge = atEdge ?? _atTextEdge,
       _getEntryKey = getEntryKey;

  final List<T>? Function() _entries;
  final T Function() _read;
  final bool? Function(T value, HistoryKey key) _write;
  final bool Function(String direction, HistoryKey key) _atEdge;
  final String Function(T entry)? _getEntryKey;

  List<T> _seen = const [];
  // The index shown, where `_seen.length` is the value being typed.
  int _at = 0;
  final _edits = <int, T>{};

  /// Starts again from the newest value, and forgets edits to values brought
  /// back.
  void reset() {
    _seen = [...?_entries()];
    _at = _seen.length;
    _edits.clear();
  }

  // Keeps the value shown, and edits to values brought back, on their keys.
  void _follow(List<T> entries, String Function(T) key) {
    final shown = _at < _seen.length ? key(_seen[_at]) : null;
    final edited = <String, T>{};
    for (final MapEntry(key: index, :value) in _edits.entries) {
      if (index < _seen.length) edited[key(_seen[index])] = value;
    }
    final typing = _edits.containsKey(_seen.length);
    final draft = _edits[_seen.length];
    _seen = [...entries];
    _edits.clear();
    for (var i = 0; i < _seen.length; i++) {
      final k = key(_seen[i]);
      if (edited.containsKey(k)) _edits[i] = edited[k] as T;
    }
    if (typing) _edits[_seen.length] = draft as T;
    final index = _seen.indexWhere((entry) => key(entry) == shown);
    _at = index == -1 ? _seen.length : index;
  }

  bool _step(int by, HistoryKey key) {
    final entries = _entries() ?? const [];
    if (!_sameEntries(entries, _seen)) {
      final getKey = _getEntryKey;
      if (getKey != null) {
        _follow(entries, getKey);
      } else {
        reset();
      }
    }
    final next = _at + by;
    if (next < 0 || next > _seen.length) return false;
    _edits[_at] = _read();
    final value = _edits.containsKey(next) ? _edits[next] as T : _seen[next];
    if (_write(value, key) == false) return false;
    _at = next;
    final field = key.field;
    if (field != null) {
      final length = switch (value) {
        final String text => text.length,
        _ => field.value.length,
      };
      field.setCaret?.call(length);
    }
    return true;
  }

  /// Handles ArrowUp and ArrowDown on the field. Returns whether it brought
  /// back a value, in which case the renderer prevents the key's default.
  bool keydown(HistoryKey key) {
    final direction = switch (key.key) {
      'ArrowUp' => 'up',
      'ArrowDown' => 'down',
      _ => null,
    };
    final field = key.field;
    if (direction == null ||
        key.defaultPrevented ||
        key.alt ||
        key.ctrl ||
        key.meta ||
        key.shift ||
        key.composing ||
        (field?.readOnly ?? false) ||
        (field?.expanded ?? false) ||
        (field?.open ?? false) ||
        !_atEdge(direction, key)) {
      return false;
    }
    return _step(direction == 'up' ? -1 : 1, key);
  }
}
