import 'dart:async';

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

// A space separates shortcuts, except around `then`, which joins the steps of
// a sequence: `g then i mod+i` is the sequence `g then i` or `mod+i`.
List<String> _alternatives(String keys) {
  final shortcuts = <String>[];
  var joins = false;
  for (final token in keys.split(RegExp(r'\s+')).where((k) => k.isNotEmpty)) {
    if (shortcuts.isNotEmpty && (joins || token == 'then')) {
      shortcuts.last += ' $token';
      joins = token == 'then';
    } else {
      shortcuts.add(token);
      joins = false;
    }
  }
  return shortcuts;
}

List<String> _stepsOf(String shortcut) => shortcut.split(' then ');

/// The `aria-keyshortcuts` value of [shortcut]: `mod+k` is `Meta+K` on Apple
/// platforms and `Control+K` elsewhere. A sequence, like `g then i`, has no
/// such form, so it is left out. Omit the attribute when this is empty.
String ariaKeyshortcuts(String shortcut, {required bool apple}) => [
  for (final keys in _alternatives(shortcut))
    if (_stepsOf(keys).length == 1) _ariaKeys(keys, apple),
].join(' ');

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

/// What to show next to an item: `⌘K` on Apple platforms, `Ctrl+K` elsewhere.
/// Of several shortcuts it shows the first. A sequence shows its steps with a
/// space between: `G I` for `g then i`.
String formatShortcut(String shortcut, {required bool apple}) {
  final first = _alternatives(shortcut).firstOrNull;
  if (first == null) return '';
  final hint = _stepsOf(first).map((step) => _formatKeys(step, apple));
  return '\u2066${hint.join(' ')}\u2069';
}

String _formatKeys(String keys, bool apple) {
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
  final parts = _ariaKeys(keys, apple).split('+');
  if (apple) {
    const modifiers = ['Control', 'Alt', 'Shift', 'Meta'];
    parts.replaceRange(0, parts.length, [
      for (final modifier in modifiers)
        for (final part in parts)
          if (part == modifier) part,
      ...parts.where((part) => !modifiers.contains(part)),
    ]);
  }
  return parts
      .map((p) => (apple ? glyphs : names)[p] ?? p)
      .join(apple ? '' : '+');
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
/// A sequence, like `g then i`, never matches a single press.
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

// Whether a press, after the earlier ones, types the first [count] steps.
bool _matchesSteps(
  ShortcutPress press,
  List<String> steps,
  List<ShortcutPress> earlier,
  bool apple,
  int count,
) {
  final before = count - 1;
  if (earlier.length < before) return false;
  for (var step = 0; step < before; step++) {
    final typed = earlier[earlier.length - before + step];
    if (!_matchesKeys(typed, steps[step], apple)) return false;
  }
  return _matchesKeys(press, steps[before], apple);
}

// Which of a shortcut's keys a press matches: `mod+y` of `mod+shift+z mod+y`.
// A sequence matches on its last step, when [earlier] holds the presses of the
// steps before it. The longest wins, so `g then i` of `i g then i` does.
String? _matchedShortcut(
  ShortcutPress press,
  String shortcut,
  bool apple,
  List<ShortcutPress> earlier,
) {
  String? found;
  var length = 0;
  for (final keys in _alternatives(shortcut)) {
    final steps = _stepsOf(keys);
    if (steps.length > length &&
        _matchesSteps(press, steps, earlier, apple, steps.length)) {
      found = keys;
      length = steps.length;
    }
  }
  return found;
}

// Which of a shortcut's sequences a press, after [earlier], types the start of
// without finishing it, as its step [least] or later.
String? _startedSequence(
  ShortcutPress press,
  String shortcut,
  bool apple,
  List<ShortcutPress> earlier,
  int least,
) {
  for (final keys in _alternatives(shortcut)) {
    final steps = _stepsOf(keys);
    for (var count = steps.length - 1; count >= least; count--) {
      if (_matchesSteps(press, steps, earlier, apple, count)) return keys;
    }
  }
  return null;
}

// Whether a shortcut holds Command, Control or Option, so it can't be typing.
// A sequence does when each of its steps does.
bool _hasCommandModifier(String keys) => _stepsOf(keys).every(
  (step) => _ariaKeys(
    step,
    true,
  ).split('+').any(const {'Meta', 'Control', 'Alt'}.contains),
);

final _modifierKeys = {
  for (final side in ['', 'Left', 'Right']) ...{
    'Shift$side',
    'Control$side',
    'Alt$side',
    'Meta$side',
  },
  'AltGraph',
  'AltGr',
  'CapsLock',
  'Fn',
  'FnLock',
  'NumLock',
  'ScrollLock',
};

// A press that can type a step of a sequence: not a held key repeating, and
// not a modifier or lock key alone, like Shift on its way to `?`.
bool _typesStep(ShortcutPress press) =>
    !press.repeat && !_modifierKeys.contains(press.key);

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

  /// Keys like `mod+k`. Several shortcuts for one action go in one string with
  /// a space between, like `mod+shift+z mod+y`; hints show the first. A
  /// sequence joins its steps with `then`, like `g then i`, each pressed
  /// within a second of the one before.
  final String keys;
  final void Function() handler;
  final String? scope, description;

  /// With no override, only Control, Meta or Alt shortcuts run in an editor.
  final bool? allowInInput;
  final bool repeat;
  final bool Function()? when;

  // Tells a binding that replaced a held one from an older one.
  int _id = 0;
  static int _lastId = 0;
}

/// A registry whose shortcuts may take a press while [available] allows it.
typedef ShortcutCandidate = ({
  SdkShortcutRegistry registry,
  bool Function()? available,
});

typedef _Found = ({
  ShortcutCandidate candidate,
  ShortcutBinding binding,
  String matched,
  int steps,
});

// A shortcut that waits while a sequence that starts with its keys may follow.
class _Held {
  _Held(this.found, this.press, this.before, this.source, this.apple);
  final _Found found;
  final ShortcutPress press;
  List<ShortcutPress> before;
  final ChangeSource source;
  final bool apple;
}

/// Sends presses to the shortcuts of one or more registries and follows the
/// sequences typed across them, like `g then i`. A shortcut on keys that a
/// sequence starts with, like `g`, waits until the sequence can't follow.
/// Renderers keep one for the registries that share their key presses.
class ShortcutDispatcher {
  /// How long a sequence waits for its next step.
  static const sequenceTimeout = Duration(seconds: 1);

  // The presses of a sequence typed so far, and the shortcuts held back while
  // a longer one may still follow, oldest first.
  var _earlier = <ShortcutPress>[];
  var _held = <_Held>[];
  Timer? _timeout;
  Object? _lastEvent;
  var _lastTaken = false;

  bool _runnable(ShortcutBinding binding, SdkShortcutRegistry registry) =>
      (binding.scope == null || registry._scopes.contains(binding.scope)) &&
      (binding.when?.call() ?? true);

  bool _allowed(ShortcutPress press, ShortcutBinding binding, String keys) =>
      !press.inInput || (binding.allowInInput ?? _hasCommandModifier(keys));

  _Found? _find(
    ShortcutPress press,
    Iterable<ShortcutCandidate> candidates,
    bool apple,
  ) {
    if (press.composing) return null;
    _Found? best;
    for (final candidate in candidates) {
      bool? available;
      for (final binding in candidate.registry._bindings.toList().reversed) {
        final matched = _matchedShortcut(press, binding.keys, apple, _earlier);
        if (matched == null) continue;
        // The longest sequence wins, then the newest binding.
        final steps = _stepsOf(matched).length;
        if (best != null && steps <= best.steps ||
            !_allowed(press, binding, matched) ||
            !_runnable(binding, candidate.registry)) {
          continue;
        }
        if (!(available ??= candidate.available?.call() ?? true)) break;
        best = (
          candidate: candidate,
          binding: binding,
          matched: matched,
          steps: steps,
        );
      }
    }
    return press.repeat && best?.binding.repeat == false ? null : best;
  }

  // Whether a press types the start of a sequence that may run, without
  // finishing it, as its step [least] or later.
  bool _starts(
    ShortcutPress press,
    Iterable<ShortcutCandidate> candidates,
    bool apple, [
    int least = 1,
  ]) {
    if (press.composing) return false;
    for (final candidate in candidates) {
      for (final binding in candidate.registry._bindings.toList().reversed) {
        final started = _startedSequence(
          press,
          binding.keys,
          apple,
          _earlier,
          least,
        );
        if (started == null ||
            !_allowed(press, binding, started) ||
            !_runnable(binding, candidate.registry)) {
          continue;
        }
        if (candidate.available?.call() ?? true) return true;
        break;
      }
    }
    return false;
  }

  /// Whether one of [candidates] would take this press, by running a shortcut
  /// or as a step held with Command, Control or Option.
  bool claims(
    ShortcutPress press,
    Iterable<ShortcutCandidate> candidates, {
    required bool apple,
  }) =>
      _find(press, candidates, apple) != null ||
      _typesStep(press) &&
          (press.control || press.meta || press.alt) &&
          _starts(press, candidates, apple);

  /// Offers a press to [candidates], the first of which wins a tie. Returns
  /// whether one took it. An event that comes a second time gets the same
  /// answer and runs nothing.
  bool dispatch(
    ShortcutPress press,
    Iterable<ShortcutCandidate> candidates, {
    required bool apple,
    ChangeSource source = ChangeSource.keyboard,
  }) {
    if (press.event != null && press.event == _lastEvent) return _lastTaken;
    _lastEvent = press.event;
    _lastTaken = false;
    return _lastTaken = _dispatch(
      press,
      candidates,
      apple,
      currentChangeSource == ChangeSource.agent ? ChangeSource.agent : source,
    );
  }

  bool _dispatch(
    ShortcutPress press,
    Iterable<ShortcutCandidate> candidates,
    bool apple,
    ChangeSource source,
  ) {
    final step = _typesStep(press);
    var found = _find(press, candidates, apple);
    // A held shortcut runs once the next press doesn't go on from it, even
    // when that press starts or finishes a sequence that began after it.
    if (step && _held.isNotEmpty) {
      final steps = found?.steps ?? 0;
      final left = [
        for (final held in _held)
          if (steps < _stepsFrom(held) &&
              !_starts(press, candidates, apple, _stepsFrom(held)))
            held,
      ];
      // What it typed goes with it, so a later press can't use it again.
      if (left.isNotEmpty) {
        final cut = left.last.before.length + 1;
        _held = _held.sublist(left.length);
        for (final held in _held) {
          held.before = held.before.skip(cut).toList();
        }
        _earlier = _earlier.skip(cut).toList();
        _run(left);
        found = _find(press, candidates, apple);
      }
    }
    if (found == null) {
      if (step && _starts(press, candidates, apple)) {
        _follow(press);
        // A step held with a modifier is the platform's too, like Control+K.
        return press.control || press.meta || press.alt;
      }
      if (step) _end();
      return false;
    }
    final from = found.steps;
    // `g` waits while `g then i` may follow, and so does `g then i` while
    // `g then i then x` may.
    if (step && _starts(press, candidates, apple, from)) {
      // A longer sequence takes the place of the shortcuts it began with.
      _held.removeWhere((held) => from >= _stepsFrom(held));
      _held.add(_Held(found, press, [..._earlier], source, apple));
      _follow(press);
      return true;
    }
    _end();
    found.candidate.registry._handle(found.binding, press, source);
    return true;
  }

  /// Tells the shortcuts that a press went elsewhere, like to a control that
  /// handles it itself. It ends the sequence typed so far, and a shortcut that
  /// waited for a longer one runs.
  void interrupt(ShortcutPress press) {
    if (press.event != null && press.event == _lastEvent) return;
    _lastEvent = press.event;
    _lastTaken = false;
    if (_typesStep(press)) _runHeld();
  }

  // How many steps a sequence that ends at the next press needs to have begun
  // at or before a held shortcut's first press, so it goes on from it.
  int _stepsFrom(_Held held) =>
      _earlier.length - held.before.length + held.found.steps;

  void _follow(ShortcutPress press) {
    _timeout?.cancel();
    _earlier.add(press);
    _timeout = Timer(sequenceTimeout, _runHeld);
  }

  void _end() {
    _timeout?.cancel();
    _earlier = [];
    _held = [];
  }

  void _runHeld() {
    final waiting = _held;
    _end();
    _run(waiting);
  }

  void _run(List<_Held> waiting) {
    for (final held in waiting) {
      final binding = _heldBinding(held);
      final (:registry, :available) = held.found.candidate;
      if (binding != null &&
          _runnable(binding, registry) &&
          (available?.call() ?? true)) {
        registry._handle(binding, held.press, held.source);
      }
    }
  }

  // A binding that replaced the held one, like after a rebuild, runs in its
  // place. One that only left doesn't.
  ShortcutBinding? _heldBinding(_Held held) {
    final (:candidate, :binding, :matched, steps: _) = held.found;
    final bindings = candidate.registry._bindings;
    if (bindings.contains(binding)) return binding;
    ShortcutBinding? found;
    for (final next in bindings) {
      if (next._id > (found ?? binding)._id &&
          _matchedShortcut(held.press, next.keys, held.apple, held.before) ==
              matched) {
        found = next;
      }
    }
    return found;
  }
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
          _stepsOf(one)
              .map(
                (step) => (_ariaKeys(step, true).split('+')..sort()).join('+'),
              )
              .join(' then '),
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
    binding._id = ++ShortcutBinding._lastId;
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

  // Follows the sequences typed into this registry on its own.
  late final _dispatcher = ShortcutDispatcher();

  /// The eligible binding that would receive this press in the current scope.
  /// A sequence receives its last step, once the ones before it are typed.
  ShortcutBinding? match(
    ShortcutPress press, {
    required bool apple,
    bool Function()? available,
  }) {
    return _dispatcher._find(press, [
      (registry: this, available: available),
    ], apple)?.binding;
  }

  /// Runs the shortcut that [press] matches and returns whether one took the
  /// press. A shortcut that a longer sequence starts with takes it at once and
  /// runs later, when the sequence can't follow anymore.
  bool dispatch(
    ShortcutPress press, {
    required bool apple,
    bool Function()? available,
    ChangeSource source = ChangeSource.keyboard,
  }) => _dispatcher.dispatch(
    press,
    [(registry: this, available: available)],
    apple: apple,
    source: source,
  );

  /// Tells the registry that a press went elsewhere, which ends a sequence.
  void interrupt(ShortcutPress press) => _dispatcher.interrupt(press);

  void _handle(
    ShortcutBinding binding,
    ShortcutPress press,
    ChangeSource source,
  ) {
    final previous = _currentPress;
    _currentPress = press;
    try {
      withChangeSource(source, binding.handler);
    } finally {
      _currentPress = previous;
    }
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
