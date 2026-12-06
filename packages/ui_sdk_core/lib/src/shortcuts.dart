import 'change_source.dart';
import 'controller.dart';
import 'primitive.dart' show PrimitivePartBinder;

const _names = {
  'cmd': 'Meta',
  'command': 'Meta',
  'meta': 'Meta',
  'ctrl': 'Control',
  'control': 'Control',
  'alt': 'Alt',
  'option': 'Alt',
  'shift': 'Shift',
  'return': 'Enter',
  'enter': 'Enter',
  'del': 'Delete',
  'delete': 'Delete',
  'backspace': 'Backspace',
  'esc': 'Escape',
  'escape': 'Escape',
  'tab': 'Tab',
  'space': 'Space',
  'up': 'ArrowUp',
  'down': 'ArrowDown',
  'left': 'ArrowLeft',
  'right': 'ArrowRight',
  'arrowup': 'ArrowUp',
  'arrowdown': 'ArrowDown',
  'arrowleft': 'ArrowLeft',
  'arrowright': 'ArrowRight',
  'home': 'Home',
  'end': 'End',
  'pageup': 'PageUp',
  'pagedown': 'PageDown',
};
Iterable<String> _alternatives(String keys) =>
    keys.split(RegExp(r'\s+')).where((key) => key.isNotEmpty);

String ariaKeyshortcuts(String shortcut, {required bool apple}) =>
    _alternatives(shortcut).map((keys) => _ariaKeys(keys, apple)).join(' ');

String _ariaKeys(String shortcut, bool apple) => shortcut
    .split('+')
    .map((part) {
      final key = part.trim();
      if (key.isEmpty) return '';
      final name = key.toLowerCase();
      if (name == 'mod') return apple ? 'Meta' : 'Control';
      return _names[name] ?? (key[0].toUpperCase() + key.substring(1));
    })
    .join('+');

String formatShortcut(String shortcut, {required bool apple}) {
  final first = _alternatives(shortcut).firstOrNull;
  if (first == null) return '';
  const glyphs = {
    'Meta': '⌘',
    'Control': '⌃',
    'Alt': '⌥',
    'Shift': '⇧',
    'Backspace': '⌫',
    'Delete': '⌦',
    'Enter': '↩',
    'Escape': '⎋',
    'Tab': '⇥',
    'Space': '␣',
    'ArrowUp': '↑',
    'ArrowDown': '↓',
    'ArrowLeft': '←',
    'ArrowRight': '→',
    'PageUp': '⇞',
    'PageDown': '⇟',
    'Home': '↖',
    'End': '↘',
  };
  const names = {
    'Control': 'Ctrl',
    'Delete': 'Del',
    'Escape': 'Esc',
    'ArrowUp': 'Up',
    'ArrowDown': 'Down',
    'ArrowLeft': 'Left',
    'ArrowRight': 'Right',
  };
  final parts = _ariaKeys(first, apple).split('+');
  if (apple) {
    const modifiers = ['Control', 'Alt', 'Shift', 'Meta'];
    parts.replaceRange(0, parts.length, [
      for (final modifier in modifiers)
        for (final part in parts)
          if (part == modifier) part,
      ...parts.where((part) => !modifiers.contains(part)),
    ]);
  }
  final hint = parts
      .map((p) => (apple ? glyphs : names)[p] ?? p)
      .join(apple ? '' : '+');
  return '\u2066$hint\u2069';
}

class ShortcutPress extends ActionInput {
  const ShortcutPress(
    this.key, {
    this.code = '',
    super.event,
    super.control,
    super.meta,
    super.alt,
    super.shift,
    this.repeat = false,
    this.composing = false,
    this.inInput = false,
  });
  final String key, code;
  final bool repeat, composing, inInput;

  bool allowedInInput([bool? allow]) =>
      !inInput || (allow ?? (control || meta || alt));
}

/// Whether [press] matches [shortcut], like `mod+k`. Letters and digits match
/// by physical key when the layout types another character, like Option+N on
/// a Mac, as does punctuation held with Option or Shift, like Option+, on a
/// Mac. A symbol matches whether or not the layout needs Shift to type it.
bool matchesShortcut(
  ShortcutPress press,
  String shortcut, {
  required bool apple,
}) {
  return !press.composing &&
      _alternatives(shortcut).any((keys) => _matchesKeys(press, keys, apple));
}

bool _matchesKeys(ShortcutPress press, String keys, bool apple) {
  final parts = _ariaKeys(keys, apple).split('+');
  final key = parts.last;
  if (key.isEmpty) return false;
  final typed = press.key.toUpperCase();
  final digit = RegExp(r'^[0-9]$');
  final latin = RegExp(r'^[A-Z0-9]$');
  final physical =
      latin.hasMatch(key) &&
      !latin.hasMatch(typed) &&
      press.code == '${digit.hasMatch(key) ? "Digit" : "Key"}$key';
  final same = key == 'Space'
      ? press.key == ' '
      : key.toUpperCase() == typed || physical;
  final shift = parts.contains('Shift'), alt = parts.contains('Alt');
  final symbol =
      key.length == 1 &&
      !digit.hasMatch(key) &&
      key.toLowerCase() == key.toUpperCase() &&
      !shift;
  return (same || (shift || alt) && _matchesPunctuation(press, key)) &&
      press.meta == parts.contains('Meta') &&
      press.control == parts.contains('Control') &&
      press.alt == alt &&
      (same && symbol || press.shift == shift);
}

// Each punctuation key's physical code, and what Shift types on it in US.
const _punctuation = {
  ',': ('Comma', '<'),
  '.': ('Period', '>'),
  '/': ('Slash', '?'),
  ';': ('Semicolon', ':'),
  "'": ('Quote', '"'),
  '[': ('BracketLeft', '{'),
  ']': ('BracketRight', '}'),
  '-': ('Minus', '_'),
  '=': ('Equal', '+'),
  '`': ('Backquote', '~'),
  '\\': ('Backslash', '|'),
};
final _printableAscii = RegExp(r'^[!-~]$');

// Option+, on a Mac types "≤" and Shift+, types "<", so punctuation held with
// Option or Shift matches by physical key. Any other ASCII character there
// means the layout puts another key in that place.
bool _matchesPunctuation(ShortcutPress press, String key) {
  final physical = _punctuation[key];
  if (physical == null || press.code != physical.$1) return false;
  return press.key == physical.$2 || !_printableAscii.hasMatch(press.key);
}

class ShortcutBinding {
  ShortcutBinding(
    this.keys,
    this.handler, {
    this.scope,
    this.description,
    this.allowInInput,
    this.repeat = false,
    this.when,
  });
  final String keys;
  final void Function() handler;
  final String? scope, description;

  /// With no override, only Control, Meta or Alt shortcuts run in an editor.
  final bool? allowInInput;
  final bool repeat;
  final bool Function()? when;
}

class SdkShortcutRegistry {
  ShortcutPress? _currentPress;

  /// The originating press while a shortcut handler is running.
  ShortcutPress? get currentPress => _currentPress;
  final _bindings = <ShortcutBinding>[];
  final _scopes = <String>{};
  void Function() register(ShortcutBinding binding) {
    assert(() {
      if (binding.when != null) return true;
      Set<String> normalized(String keys) => {
        for (final one in _alternatives(keys))
          (_ariaKeys(one, true).split('+')..sort()).join('+'),
      };
      final keys = normalized(binding.keys);
      if (_bindings.any(
        (older) =>
            older.scope == binding.scope &&
            older.when == null &&
            normalized(older.keys).any(keys.contains),
      )) {
        print(
          'Shortcut "${binding.keys}" overlaps another binding in the same scope. The newest binding wins.',
        );
      }
      return true;
    }());
    _bindings.add(binding);
    return () => _bindings.remove(binding);
  }

  void setScope(String scope, bool enabled) {
    if (enabled) {
      _scopes.add(scope);
    } else {
      _scopes.remove(scope);
    }
  }

  Iterable<ShortcutBinding> get active => _bindings.where(
    (b) =>
        (b.scope == null || _scopes.contains(b.scope)) &&
        (b.when?.call() ?? true),
  );

  /// The eligible binding that would receive this press in the current scope.
  ShortcutBinding? match(
    ShortcutPress press, {
    required bool apple,
    bool Function()? available,
  }) {
    if (press.composing) return null;
    for (final binding in _bindings.toList().reversed) {
      if (binding.scope != null && !_scopes.contains(binding.scope)) continue;
      if (!press.allowedInInput(binding.allowInInput)) continue;
      if (matchesShortcut(press, binding.keys, apple: apple) &&
          (binding.when?.call() ?? true)) {
        if (press.repeat && !binding.repeat || available?.call() == false) {
          return null;
        }
        return binding;
      }
    }
    return null;
  }

  bool dispatch(
    ShortcutPress press, {
    required bool apple,
    bool Function()? available,
    ChangeSource source = ChangeSource.keyboard,
  }) {
    final binding = match(press, apple: apple, available: available);
    if (binding == null) return false;
    final previous = _currentPress;
    _currentPress = press;
    try {
      withChangeSource(
        currentChangeSource == ChangeSource.agent ? ChangeSource.agent : source,
        binding.handler,
      );
    } finally {
      _currentPress = previous;
    }
    return true;
  }
}

/// Binds a part's own shortcut, like a dialog trigger's `shortcut` prop: it
/// registers with [registry] only while [shortcutOf] reads one from the
/// part's props, registers again when a render changes it, and unregisters
/// when a render drops it or the part unbinds. A part without one registers
/// nothing, so presses never ask it.
PrimitivePartBinder partShortcutBinder(
  SdkShortcutRegistry registry, {
  required String? Function(Map<String, Object?> props) shortcutOf,
  required void Function() handler,
  String? scope,
  String? description,
}) => (props) {
  String? current;
  void Function()? off;
  var bound = true;
  void sync(Map<String, Object?> props) {
    if (!bound) return;
    final next = shortcutOf(props);
    if (next == current) return;
    off?.call();
    off = null;
    current = next;
    if (next != null && next.isNotEmpty) {
      off = registry.register(
        ShortcutBinding(next, handler, scope: scope, description: description),
      );
    }
  }

  sync(props);
  return (
    update: sync,
    dispose: () {
      bound = false;
      off?.call();
      off = null;
      current = null;
    },
  );
};
