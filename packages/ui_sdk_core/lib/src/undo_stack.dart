/// How an [UndoStack] keeps entries.
typedef UndoStackOptions = ({int limit, Duration groupDelay});

/// An undo stack for any state: a board's columns, a drawing, a form. Record
/// the state after each edit; [undo] and [redo] return the state to show.
/// Edits of one `group` within `groupDelay` join one entry, like a run of
/// typing or a drag's steps.
///
/// [options] is read on every edit, so a limit or delay set after creation
/// applies.
class UndoStack<S> {
  UndoStack(S initial, {UndoStackOptions Function()? options, this.now})
    : _options = options,
      _entries = [initial];

  final UndoStackOptions Function()? _options;

  /// The clock for grouping, `DateTime.now` by default.
  final DateTime Function()? now;

  List<S> _entries;
  int _index = 0;
  ({String group, DateTime time})? _open;

  UndoStackOptions get _settings =>
      _options?.call() ??
      (limit: 100, groupDelay: const Duration(milliseconds: 500));

  /// Records the state after an edit. Edits of the same [group], like
  /// "insert" or "delete", join the last entry while they come within the
  /// group delay of each other. Without a group the edit is its own entry.
  void record(S state, {String? group, DateTime? time}) {
    final (:limit, :groupDelay) = _settings;
    final at = time ?? now?.call() ?? DateTime.now();
    _entries = _entries.sublist(0, _index + 1);
    final open = _open;
    final joins =
        group != null &&
        open?.group == group &&
        at.difference(open!.time) < groupDelay;
    if (joins) {
      _entries[_index] = state;
    } else {
      _entries.add(state);
      if (_entries.length > limit + 1) _entries.removeAt(0);
      _index = _entries.length - 1;
    }
    _open = group == null ? null : (group: group, time: at);
  }

  /// Ends the open group, so the next edit starts an entry, like after a
  /// caret jump.
  void seal() => _open = null;

  /// Steps back and returns the state to show, or null at the first entry.
  S? undo() {
    _open = null;
    if (_index == 0) return null;
    return _entries[--_index];
  }

  /// Steps forward and returns the state to show, or null at the last entry.
  S? redo() {
    _open = null;
    if (_index == _entries.length - 1) return null;
    return _entries[++_index];
  }

  bool get canUndo => _index > 0;
  bool get canRedo => _index < _entries.length - 1;

  /// Rewrites every entry, like a token's status changing everywhere
  /// without an entry of its own.
  void map(S Function(S state) update) =>
      _entries = _entries.map(update).toList();

  /// Starts over from [state], like after a controlled value from outside.
  void reset(S state) {
    _entries = [state];
    _index = 0;
    _open = null;
  }
}
