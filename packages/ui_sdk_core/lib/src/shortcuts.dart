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
String ariaKeyshortcuts(String shortcut, {required bool apple}) => shortcut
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
  if (shortcut.isEmpty) return '';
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
  final parts = ariaKeyshortcuts(shortcut, apple: apple).split('+');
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

class ShortcutPress {
  const ShortcutPress(
    this.key, {
    this.code = '',
    this.control = false,
    this.meta = false,
    this.alt = false,
    this.shift = false,
    this.repeat = false,
    this.composing = false,
    this.inInput = false,
  });
  final String key, code;
  final bool control, meta, alt, shift, repeat, composing, inInput;
}

bool matchesShortcut(
  ShortcutPress press,
  String shortcut, {
  required bool apple,
}) {
  final parts = ariaKeyshortcuts(shortcut, apple: apple).split('+');
  final key = parts.last;
  if (key.isEmpty || press.composing) return false;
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
  final symbol =
      key.length == 1 &&
      !digit.hasMatch(key) &&
      key.toLowerCase() == key.toUpperCase() &&
      !parts.contains('Shift');
  return same &&
      press.meta == parts.contains('Meta') &&
      press.control == parts.contains('Control') &&
      press.alt == parts.contains('Alt') &&
      (symbol || press.shift == parts.contains('Shift'));
}

class ShortcutBinding {
  ShortcutBinding(
    this.keys,
    this.handler, {
    this.scope,
    this.description,
    this.allowInInput = false,
    this.repeat = false,
    this.when,
  });
  final String keys;
  final void Function() handler;
  final String? scope, description;
  final bool allowInInput, repeat;
  final bool Function()? when;
}

class SdkShortcutRegistry {
  final _bindings = <ShortcutBinding>[];
  final _scopes = <String>{};
  void Function() register(ShortcutBinding binding) {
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
  bool dispatch(ShortcutPress press, {required bool apple}) {
    if (press.composing) return false;
    for (final binding in active.toList().reversed) {
      if (press.repeat && !binding.repeat ||
          press.inInput &&
              !binding.allowInInput &&
              !press.meta &&
              !press.control &&
              !press.alt)
        continue;
      if (matchesShortcut(press, binding.keys, apple: apple)) {
        binding.handler();
        return true;
      }
    }
    return false;
  }
}
