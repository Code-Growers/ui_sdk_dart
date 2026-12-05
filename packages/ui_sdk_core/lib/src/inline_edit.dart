import 'dart:async';

import 'controller.dart';

/// Why an inline edit started or ended.
enum InlineEditReason {
  editKey,
  type,
  doubleClick,
  enterKey,
  escapeKey,
  focusOut,
  tabKey,
  imperative,
}

/// The text field an [InlineEdit] fills and reads, as a renderer exposes it.
abstract interface class InlineEditInput {
  String get text;
  set text(String value);
  void focus();

  /// Selects all of the text, or with [all] false puts the caret at the end.
  void select({required bool all});
}

/// Edits a value where it shows: a cell in a table, a title on a card, a
/// file's name in a list. Enter or F2 starts editing with the text, typing a
/// character starts over with it, like a spreadsheet; Enter, Tab or leaving
/// saves, Escape puts the text back, and focus goes back to where editing
/// started either way.
///
/// [E] is the renderer's focusable element. [activeElement] reads the one
/// with focus, null when focus is on the page itself; [focusElement] moves
/// focus; [isConnected] says whether an element is still rendered.
class InlineEdit<E extends Object> with ControllerNotifications {
  InlineEdit({
    required this.value,
    required this.commit,
    this.disabled,
    this.activeElement,
    this.focusElement,
    this.isConnected,
  });

  /// The text an id shows now, put in the input when editing starts.
  final String Function(String id) value;

  /// Saves the text and returns whether it went through. Return false to
  /// keep editing, like when the text isn't valid.
  final bool Function(String id, String text, InlineEditReason reason) commit;

  /// Whether an id can't be edited.
  final bool Function(String id)? disabled;

  final E? Function()? activeElement;
  final void Function(E element)? focusElement;
  final bool Function(E element)? isConnected;

  String? _editing;
  InlineEditInput? _input;
  // Where focus was when editing started, and the focusable element around
  // the input, for when the button that started editing is gone by the end.
  E? _origin, _holder;
  ({String text, bool typed}) _start = (text: '', typed: false);

  /// The id being edited, or null.
  String? get editing => _editing;

  /// The text the input starts with, and whether it was typed, in which case
  /// the caret goes after it instead of selecting it.
  ({String text, bool typed}) get startText => _start;

  bool _connected(E element) => isConnected?.call(element) ?? true;

  void _set(String? id) {
    if (_editing == id) return;
    _editing = id;
    notifyListeners();
  }

  void _finish(bool refocus) {
    final targets = [_origin, _holder];
    _origin = _holder = null;
    _input = null;
    _set(null);
    // Only when focus was lost with the input: code that moved it on, like a
    // grid going to the next cell after Tab, keeps its place.
    if (refocus) {
      scheduleMicrotask(() {
        final back = targets.nonNulls.where(_connected).firstOrNull;
        final active = activeElement?.call();
        if (back != null && (active == null || !_connected(active))) {
          focusElement?.call(back);
        }
      });
    }
  }

  /// Starts editing [id]. With [text], the input starts with it instead of
  /// the value, as typing does.
  bool start(
    String id, {
    InlineEditReason reason = InlineEditReason.imperative,
    String? text,
  }) {
    if (disabled?.call(id) == true || _editing == id) return false;
    _origin = activeElement?.call();
    _start = text == null
        ? (text: value(id), typed: false)
        : (text: text, typed: true);
    _set(id);
    return true;
  }

  /// Handles a key pressed where the value shows and returns whether it
  /// started editing, in which case the caller prevents its default: Enter
  /// or F2 with the text, a printable character with that character.
  bool keydown(
    String key,
    String id, {
    bool control = false,
    bool meta = false,
    bool alt = false,
  }) {
    if (_editing != null || control || meta || alt) return false;
    if (key == 'Enter' || key == 'F2') {
      return start(id, reason: InlineEditReason.editKey);
    }
    if (key.runes.length == 1 && key != ' ') {
      return start(id, reason: InlineEditReason.type, text: key);
    }
    return false;
  }

  /// Starts editing on a double click, as most tables do.
  bool doubleClick(String id) =>
      start(id, reason: InlineEditReason.doubleClick);

  /// Fills and focuses the input once it renders. [holder] is the focusable
  /// element around it, where focus goes back when the element that started
  /// editing is gone. Returns a cleanup.
  void Function() bindInput(InlineEditInput input, {E? holder}) {
    _input = input;
    _holder = holder;
    input
      ..text = _start.text
      ..focus()
      ..select(all: !_start.typed);
    return () {
      if (identical(_input, input)) _input = null;
    };
  }

  /// Handles a key in the input: Enter and Tab save, Escape puts the text
  /// back. Returns whether it handled the key, in which case the caller
  /// prevents its default, and for Escape stops it from reaching a popup
  /// around. An Enter that confirms an input method's text, [composing] or
  /// Safari's [keyCode] 229, does nothing. With [multiline], Shift+Enter is
  /// a new line.
  bool inputKeydown(
    String key, {
    bool composing = false,
    int? keyCode,
    bool shift = false,
    bool multiline = false,
  }) {
    if (composing || keyCode == 229) return false;
    if (key == 'Enter' && !(multiline && shift)) {
      return end(InlineEditReason.enterKey);
    }
    if (key == 'Escape') {
      cancel();
      return true;
    }
    if (key == 'Tab') return end(InlineEditReason.tabKey);
    return false;
  }

  /// Saves what the input holds and stops editing. Returns whether it saved.
  bool end([InlineEditReason reason = InlineEditReason.imperative]) {
    final id = _editing;
    if (id == null) return false;
    final text = _input?.text ?? _start.text;
    final saved = text == value(id) || commit(id, text, reason);
    if (!saved) {
      if (reason != InlineEditReason.focusOut) _input?.focus();
      return false;
    }
    _finish(reason != InlineEditReason.focusOut);
    return true;
  }

  /// Stops editing without saving.
  void cancel() {
    if (_editing != null) _finish(true);
  }
}
