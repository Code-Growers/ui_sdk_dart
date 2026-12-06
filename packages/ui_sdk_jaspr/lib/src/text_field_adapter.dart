import 'dart:async';

import 'package:ui_sdk_core/ui_sdk_core.dart'
    show EditorChange, EditorSelection;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Where two texts differ: the range of [before] that was replaced, and what
/// replaced it.
({EditorSelection range, String inserted}) textDiff(
  String before,
  String after,
) {
  var start = 0;
  final shortest = before.length < after.length ? before.length : after.length;
  while (start < shortest && before[start] == after[start]) {
    start++;
  }
  var end = 0;
  while (end < shortest - start &&
      before[before.length - 1 - end] == after[after.length - 1 - end]) {
    end++;
  }
  return (
    range: (start: start, end: before.length - end),
    inserted: after.substring(start, after.length - end),
  );
}

/// One change a [TextFieldAdapter] reports. An input change carries the
/// [range] of the old text it replaced and the text [inserted] there, and
/// tells a person's edit ([EditorChange.userInput]) from a program's.
class TextFieldChange {
  const TextFieldChange(this.kind, {this.range, this.inserted = ''});
  final EditorChange kind;
  final EditorSelection? range;
  final String inserted;
  bool get user => kind == EditorChange.userInput;
  bool get isInput =>
      kind == EditorChange.userInput || kind == EditorChange.programmaticInput;
}

/// Reports the edits of a native `<input>` or `<textarea>` as ranges, for
/// suggestion menus that follow what was typed where.
///
/// [trusted] decides whether an input event came from a person; it defaults
/// to the browser's `isTrusted`. The adapter's own [replace] always reports
/// a program's edit.
class TextFieldAdapter {
  TextFieldAdapter(this.field, {bool Function(web.Event event)? trusted})
    : _trusted = trusted ?? ((event) => event.isTrusted),
      _previous = _valueOf(field);

  final web.HTMLElement field;
  final bool Function(web.Event) _trusted;
  final _listeners = <void Function(TextFieldChange)>{};
  String _previous;
  bool _composing = false;
  // Our own insertion fires input events. It's reported as a program's edit.
  bool _programmatic = false;
  String _lastSelection = '';

  static String _valueOf(web.HTMLElement field) =>
      field.isA<web.HTMLTextAreaElement>()
      ? (field as web.HTMLTextAreaElement).value
      : (field as web.HTMLInputElement).value;
  String get text => _valueOf(field);

  bool get composing => _composing;

  EditorSelection? get selection {
    if (field.ownerDocument?.activeElement != field) return null;
    final (start, end) = _range;
    return start == null ? null : (start: start, end: end ?? start);
  }

  (int?, int?) get _range => field.isA<web.HTMLTextAreaElement>()
      ? (
          (field as web.HTMLTextAreaElement).selectionStart,
          (field as web.HTMLTextAreaElement).selectionEnd,
        )
      : (
          (field as web.HTMLInputElement).selectionStart,
          (field as web.HTMLInputElement).selectionEnd,
        );

  void _emit(TextFieldChange change) {
    for (final listener in _listeners.toList()) {
      listener(change);
    }
  }

  // During a composition the text from before it stays, so compositionend
  // reports the whole commit: Chrome fires no input after it.
  late final _onBeforeInput = ((web.Event _) {
    if (!_composing) _previous = text;
  }).toJS;

  // A framework may read a controlled field in its own listener at the root,
  // after this one, so the change waits until the event reaches the window.
  late final _onInput = ((web.Event event) {
    final user = !_programmatic && _trusted(event);
    final root = field.getRootNode();
    if (!event.bubbles ||
        !field.isConnected ||
        (!event.composed && root != field.ownerDocument)) {
      _readInput(event, user);
      return;
    }
    var done = false;
    late final JSFunction run;
    void read([web.Event? seen]) {
      if (done || (seen != null && seen != event)) return;
      done = true;
      web.window.removeEventListener('input', run);
      _readInput(event, user);
    }

    run = ((web.Event seen) => read(seen)).toJS;
    web.window.addEventListener('input', run);
    // A listener that stopped the event keeps it from the window.
    Timer.run(read);
  }).toJS;

  void _readInput(web.Event event, bool user) {
    // An input event outside a composition means any composition is over,
    // even when the browser dropped its compositionend.
    if (!(event.isA<web.InputEvent>() &&
        (event as web.InputEvent).isComposing)) {
      _composing = false;
    }
    if (_composing) return;
    final value = text;
    final diff = textDiff(_previous, value);
    _previous = value;
    _emit(
      TextFieldChange(
        user ? EditorChange.userInput : EditorChange.programmaticInput,
        range: diff.range,
        inserted: diff.inserted,
      ),
    );
    _noteSelection();
  }

  void _noteSelection() {
    final (start, end) = _range;
    final key = '$start:$end';
    if (key == _lastSelection) return;
    _lastSelection = key;
    _emit(const TextFieldChange(EditorChange.selection));
  }

  late final _onSelection = ((web.Event _) => _noteSelection()).toJS;

  late final _onCompositionStart = ((web.Event _) {
    _composing = true;
    _previous = text;
    _emit(const TextFieldChange(EditorChange.compositionStart));
  }).toJS;

  late final _onCompositionEnd = ((web.Event _) {
    _composing = false;
    final value = text;
    final diff = textDiff(_previous, value);
    _previous = value;
    _emit(const TextFieldChange(EditorChange.compositionEnd));
    if (diff.range.start != diff.range.end || diff.inserted.isNotEmpty) {
      _emit(
        TextFieldChange(
          EditorChange.userInput,
          range: diff.range,
          inserted: diff.inserted,
        ),
      );
    }
  }).toJS;

  late final _onBlur = ((web.Event _) {
    _composing = false;
    _lastSelection = '';
    _emit(const TextFieldChange(EditorChange.selection));
  }).toJS;

  static const _selectionEvents = [
    'selectionchange',
    'keyup',
    'pointerup',
    'focus',
  ];

  void _attach() {
    field.addEventListener('beforeinput', _onBeforeInput);
    field.addEventListener('input', _onInput);
    field.addEventListener('compositionstart', _onCompositionStart);
    field.addEventListener('compositionend', _onCompositionEnd);
    field.addEventListener('blur', _onBlur);
    for (final type in _selectionEvents) {
      field.addEventListener(type, _onSelection);
    }
  }

  void _detach() {
    field.removeEventListener('beforeinput', _onBeforeInput);
    field.removeEventListener('input', _onInput);
    field.removeEventListener('compositionstart', _onCompositionStart);
    field.removeEventListener('compositionend', _onCompositionEnd);
    field.removeEventListener('blur', _onBlur);
    for (final type in _selectionEvents) {
      field.removeEventListener(type, _onSelection);
    }
  }

  /// Hears every change until the returned function is called.
  void Function() subscribe(void Function(TextFieldChange change) listener) {
    if (_listeners.isEmpty) _attach();
    _listeners.add(listener);
    return () {
      if (_listeners.remove(listener) && _listeners.isEmpty) _detach();
    };
  }

  /// Replaces [range] with [content] as one native edit, so Undo reverts it,
  /// and reports it as a program's.
  void replace(EditorSelection range, String content) {
    _programmatic = true;
    try {
      insertText(field, range, content);
    } finally {
      _programmatic = false;
    }
    _previous = text;
  }
}

/// Replaces [range] of a text field as one native edit, so Undo reverts it.
/// Writing `value` or calling setRangeText would empty the browser's undo
/// stack; where `execCommand` is refused, setRangeText is the fallback.
void insertText(web.HTMLElement field, EditorSelection range, String text) {
  final document = field.ownerDocument;
  if (document?.activeElement != field) {
    field.focus(web.FocusOptions(preventScroll: true));
  }
  final area = field.isA<web.HTMLTextAreaElement>()
      ? field as web.HTMLTextAreaElement
      : null;
  final input = area == null ? field as web.HTMLInputElement : null;
  area?.setSelectionRange(range.start, range.end);
  input?.setSelectionRange(range.start, range.end);
  var inserted = false;
  try {
    inserted = text.isEmpty && range.start != range.end
        ? document?.execCommand('delete', false) ?? false
        : document?.execCommand('insertText', false, text) ?? false;
  } catch (_) {}
  if (inserted) return;
  area?.setRangeText(text, range.start, range.end, 'end');
  input?.setRangeText(text, range.start, range.end, 'end');
  field.dispatchEvent(
    web.InputEvent(
      'input',
      web.InputEventInit(bubbles: true, inputType: 'insertText', data: text),
    ),
  );
}
