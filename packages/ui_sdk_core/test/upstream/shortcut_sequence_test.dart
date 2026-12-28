import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream shortcut-sequence.test.ts: shortcuts typed as sequences,
/// like `g then i`. `dispatch` returns whether a shortcut took the press (the
/// renderer prevents its default then).
void main() {
  String plain(String text) => text.replaceAll(RegExp('[\u2066\u2069]'), '');
  const second = Duration(seconds: 1);

  ShortcutPress key(
    String key, {
    bool control = false,
    bool shift = false,
    bool inInput = false,
    bool repeat = false,
  }) => ShortcutPress(
    key,
    code: RegExp(r'^[a-z]$').hasMatch(key) ? 'Key${key.toUpperCase()}' : '',
    event: Object(),
    control: control,
    shift: shift,
    inInput: inInput,
    repeat: repeat,
  );

  late SdkShortcutRegistry set;
  late List<String> ran;
  setUp(() {
    set = SdkShortcutRegistry();
    ran = [];
  });
  bool press(
    String name, {
    bool control = false,
    bool shift = false,
    bool inInput = false,
  }) => set.dispatch(
    key(name, control: control, shift: shift, inInput: inInput),
    apple: false,
  );
  void Function() add(String keys, [String? name]) =>
      set.register(ShortcutBinding(keys, () => ran.add(name ?? keys)));

  // Every test runs on fake time and lets the last sequence end.
  void sequence(String name, void Function(FakeAsync time) body) => test(
    name,
    () => fakeAsync((time) {
      body(time);
      time.elapse(second);
      expect(time.pendingTimers, isEmpty);
    }),
  );

  sequence('a sequence runs when its steps are pressed one after the other', (
    _,
  ) {
    add('g then i');
    expect(press('g'), isFalse);
    expect(press('i'), isTrue);
    expect(ran, ['g then i']);
  });

  sequence('a sequence waits a second for its next step', (time) {
    add('g then i');
    press('g');
    time.elapse(second);
    press('i');
    expect(ran, isEmpty);
  });

  sequence('another key between the steps breaks the sequence', (_) {
    add('g then i');
    press('g');
    press('x');
    press('i');
    expect(ran, isEmpty);
    press('g');
    press('i');
    expect(ran, ['g then i']);
  });

  sequence('a modifier pressed between the steps leaves the sequence going', (
    _,
  ) {
    add('g then ?');
    press('g');
    press('Shift', shift: true);
    press('?', shift: true);
    expect(ran, ['g then ?']);
  });

  sequence('a sequence can have more than two steps', (_) {
    add('d then e then v');
    press('d');
    press('e');
    expect(ran, isEmpty);
    press('v');
    expect(ran, ['d then e then v']);
  });

  sequence(
    "a shortcut on the first step of a sequence waits until the sequence can't follow",
    (time) {
      add('f');
      add('f then h');
      expect(press('f'), isTrue);
      expect(ran, isEmpty);
      press('h');
      expect(ran, ['f then h']);
      press('f');
      time.elapse(second);
      expect(ran, ['f then h', 'f']);
    },
  );

  sequence(
    'a held shortcut runs as soon as the next press goes on to something else',
    (_) {
      add('f');
      add('f then h');
      add('j');
      press('f');
      press('j');
      expect(ran, ['f', 'j']);
    },
  );

  sequence("a held shortcut that was unregistered meanwhile doesn't run", (
    time,
  ) {
    final off = add('f');
    add('f then h');
    press('f');
    off();
    time.elapse(second);
    expect(ran, isEmpty);
  });

  sequence(
    'a sequence of plain keys waits while someone types in a text field',
    (_) {
      add('g then i');
      press('g', inInput: true);
      press('i', inInput: true);
      expect(ran, isEmpty);
    },
  );

  sequence(
    'a sequence with Command, Control or Option at every step runs in a text field',
    (_) {
      add('ctrl+k then ctrl+s');
      add('ctrl+j then i');
      press('k', control: true, inInput: true);
      press('s', control: true, inInput: true);
      expect(ran, ['ctrl+k then ctrl+s']);
      press('j', control: true, inInput: true);
      press('i', inInput: true);
      expect(ran, ['ctrl+k then ctrl+s']);
    },
  );

  sequence('a sequence sits beside other shortcuts for the same action', (_) {
    add('g then i mod+i', 'inbox');
    press('i', control: true);
    press('g');
    press('i');
    expect(ran, ['inbox', 'inbox']);
  });

  test(
    "a hint shows a sequence's steps with a space between, and aria-keyshortcuts leaves it out",
    () {
      expect(plain(formatShortcut('g then i', apple: false)), 'G I');
      expect(plain(formatShortcut('mod+k then mod+s', apple: true)), '⌘K ⌘S');
      expect(plain(formatShortcut('  g   then  i ', apple: false)), 'G I');
      expect(ariaKeyshortcuts('g then i', apple: false), '');
      expect(ariaKeyshortcuts('g then i mod+i', apple: false), 'Control+I');
    },
  );

  test('a sequence never matches a single press', () {
    for (final name in ['g', 'i']) {
      expect(matchesShortcut(key(name), 'g then i', apple: false), isFalse);
    }
  });

  sequence(
    "a sequence in progress goes on when the page's only shortcut registers again",
    (_) {
      final off = add('g then i', 'first');
      press('g');
      off();
      add('g then i', 'again');
      press('i');
      expect(ran, ['again']);
    },
  );

  sequence(
    "a held shortcut runs when the page's only shortcut registers again",
    (time) {
      final off = add('g g then i', 'first');
      press('g');
      off();
      add('g g then i', 'again');
      time.elapse(second);
      expect(ran, ['again']);
    },
  );

  sequence(
    'a sequence in progress ends a second after its last shortcut left',
    (time) {
      final off = add('g then i');
      press('g');
      off();
      time.elapse(second);
      add('g then i');
      press('i');
      expect(ran, isEmpty);
    },
  );

  sequence('a finished sequence wins over a shortcut on its last key', (_) {
    add('g then i');
    add('i');
    press('g');
    press('i');
    expect(ran, ['g then i']);
    press('i');
    expect(ran, ['g then i', 'i']);
  });

  sequence(
    'a sequence that a longer one starts with waits for the longer one',
    (time) {
      add('g then i');
      add('g then i then x');
      press('g');
      press('i');
      expect(ran, isEmpty);
      press('x');
      expect(ran, ['g then i then x']);
      press('g');
      press('i');
      time.elapse(second);
      expect(ran, ['g then i then x', 'g then i']);
    },
  );

  sequence('a held shortcut runs when the next press starts another sequence', (
    _,
  ) {
    add('g');
    add('g then i');
    add('h then k');
    press('g');
    press('h');
    expect(ran, ['g']);
    press('k');
    expect(ran, ['g', 'h then k']);
  });

  sequence('a held shortcut gets its press and its source', (time) {
    ShortcutPress? heard;
    ChangeSource? source;
    set.register(
      ShortcutBinding('g', () {
        heard = set.currentPress;
        source = currentChangeSource;
      }),
    );
    add('g then i');
    final held = key('g');
    set.dispatch(held, apple: false, source: ChangeSource.virtual);
    time.elapse(second);
    expect(heard, same(held));
    expect(source, ChangeSource.virtual);
    expect(set.currentPress, isNull);
  });

  sequence('a held shortcut registered again while it waits still runs', (
    time,
  ) {
    final off = add('g then i', 'first');
    add('g then i then x');
    press('g');
    press('i');
    off();
    add('g then i', 'again');
    time.elapse(second);
    expect(ran, ['again']);
  });

  sequence(
    'the first step of a sequence held with a modifier is claimed from the platform',
    (_) {
      add('mod+k then mod+s');
      expect(press('k', control: true), isTrue);
      expect(press('s', control: true), isTrue);
      expect(ran, ['mod+k then mod+s']);
    },
  );

  sequence('two held shortcuts both run, in the order they were pressed', (
    time,
  ) {
    add('g');
    add('i');
    add('g then i then x', 'long');
    press('g');
    press('i');
    expect(ran, isEmpty);
    time.elapse(second);
    expect(ran, ['g', 'i']);
    press('g');
    press('i');
    press('x');
    expect(ran, ['g', 'i', 'long']);
  });

  sequence(
    'a held shortcut runs before a sequence that began after it finishes',
    (_) {
      add('g');
      add('g then i then x', 'long');
      add('i then k');
      press('g');
      press('i');
      press('k');
      expect(ran, ['g', 'i then k']);
    },
  );

  sequence(
    'a lock or AltGr key pressed between the steps leaves the sequence going',
    (_) {
      add('g then i');
      for (final name in ['AltGraph', 'CapsLock', 'Fn', 'NumLock']) {
        ran.clear();
        press('g');
        press(name);
        press('i');
        expect(ran, ['g then i'], reason: name);
      }
    },
  );

  sequence(
    "a held shortcut that leaves doesn't hand its press to an older one",
    (time) {
      add('g', 'page');
      add('g then i');
      final off = add('g', 'panel');
      press('g');
      off();
      time.elapse(second);
      expect(ran, isEmpty);
    },
  );

  sequence(
    'a finished sequence wins over other keys for the same action on its last key',
    (time) {
      add('i g then i', 'inbox');
      add('g');
      press('g');
      press('i');
      time.elapse(second);
      expect(ran, ['inbox']);
    },
  );

  sequence('a held shortcut checks its scope and condition again', (time) {
    var allowed = true;
    set.setScope('list', true);
    set.register(ShortcutBinding('g', () => ran.add('scoped'), scope: 'list'));
    set.register(
      ShortcutBinding('h', () => ran.add('when'), when: () => allowed),
    );
    add('g then i');
    add('h then i');
    press('g');
    set.setScope('list', false);
    time.elapse(second);
    press('h');
    allowed = false;
    time.elapse(second);
    expect(ran, isEmpty);
  });

  sequence('a held key repeating leaves the sequence going', (_) {
    add('g then i');
    press('g');
    set.dispatch(key('g', repeat: true), apple: false);
    press('i');
    expect(ran, ['g then i']);
  });

  sequence('an event that comes a second time is one press', (_) {
    add('g then g');
    final first = key('g');
    expect(set.dispatch(first, apple: false), isFalse);
    expect(set.dispatch(first, apple: false), isFalse);
    expect(ran, isEmpty);
    press('g');
    expect(ran, ['g then g']);
  });

  sequence('a press that went elsewhere ends the sequence', (_) {
    add('g');
    add('g then i');
    press('g');
    set.interrupt(key('i'));
    expect(ran, ['g']);
    press('i');
    expect(ran, ['g']);
  });

  sequence('registries that share a dispatcher share its sequences', (time) {
    final other = SdkShortcutRegistry()
      ..register(ShortcutBinding('g', () => ran.add('other g')))
      ..register(ShortcutBinding('i', () => ran.add('other i')));
    add('g then i');
    final dispatcher = ShortcutDispatcher();
    var open = true;
    bool send(String name) => dispatcher.dispatch(key(name), [
      (registry: other, available: () => open),
      (registry: set, available: null),
    ], apple: false);
    expect(send('g'), isTrue);
    expect(ran, isEmpty);
    send('i');
    expect(ran, ['g then i']);
    send('g');
    send('x');
    expect(ran, ['g then i', 'other g']);
    // A registry that became unavailable no longer runs what it held.
    send('g');
    open = false;
    time.elapse(second);
    expect(ran, ['g then i', 'other g']);
  });
}
