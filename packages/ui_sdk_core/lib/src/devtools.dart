import 'dart:async';

import 'change_source.dart';

bool _assertsEnabled() {
  var on = false;
  assert(on = true);
  return on;
}

final bool _debugBuild = _assertsEnabled();

/// One thing the devtools hear: an instance made or destroyed (`instance`),
/// a change asked for (`change`), a committed value (`commit`) or a
/// development warning (`warn`).
class DevEvent {
  const DevEvent({
    required this.type,
    required this.component,
    this.id,
    this.action,
    this.key,
    this.value,
    this.reason,
    this.source,
    this.canceled = false,
    this.controlled = false,
    this.message,
  });
  final String type, component;
  final String? id, action, key, reason, message;
  final Object? value;
  final ChangeSource? source;
  final bool canceled, controlled;

  @override
  String toString() =>
      'DevEvent($type $component#$id ${action ?? key} $value $reason ${source?.name})';
}

/// Development-only devtools: a hook that hears instances and changes, a
/// console view of recent changes, and warnings. Every call is a no-op in a
/// release build (asserts off), the way upstream's production builds carry
/// no devtools hook, console view or warnings.
abstract final class SdkDevtools {
  /// Forces development (true) or production (false) behavior, for tests.
  static bool? debugBuildOverride;

  /// Whether devtools run: asserts are on, unless overridden.
  static bool get enabled => debugBuildOverride ?? _debugBuild;

  /// Hears every [DevEvent], like upstream's `ui-sdk.devtools@1` hook.
  static void Function(DevEvent event)? hook;

  /// Where warnings and debug lines go. Prints when null.
  static void Function(String message)? output;

  /// Throws warnings instead of printing them, as upstream's
  /// `__UI_SDK_STRICT__` does in tests.
  static bool strict = false;

  static final List<DevEvent> _changes = [];

  /// The console view: recent changes, filtered by component and id.
  static List<DevEvent> changes({String? component, String? id}) => [
    for (final event in _changes)
      if ((component == null || event.component == component) &&
          (id == null || event.id == id))
        event,
  ];

  static void emit(DevEvent event) {
    if (!enabled) return;
    if (event.type == 'change' || event.type == 'commit') {
      _changes.add(event);
      if (_changes.length > 500) _changes.removeAt(0);
    }
    hook?.call(event);
  }

  static void _print(String message) {
    final out = output;
    if (out != null) return out(message);
    // ignore: avoid_print
    print(message);
  }

  /// A development warning naming its instance: `[ui-sdk] popover#p1: ...`.
  static void warn(String message, {String? component, String? id}) {
    if (!enabled) return;
    emit(
      DevEvent(
        type: 'warn',
        component: component ?? '',
        id: id,
        message: message,
      ),
    );
    final name = component == null
        ? ''
        : '$component${id == null ? '' : '#$id'}: ';
    if (strict) throw StateError('[ui-sdk] $name$message');
    _print('[ui-sdk] $name$message');
  }

  /// Writes one `debug: true` line; nothing in a release build.
  static void debug(String line) {
    if (enabled) _print(line);
  }

  /// Reads whether a renderer event had its default prevented. Renderers
  /// install a reader for their event type; the default asks the object.
  static bool Function(Object event) defaultPrevented = _readPrevented;

  static bool _readPrevented(Object event) {
    try {
      return (event as dynamic).defaultPrevented == true;
    } catch (_) {
      return false;
    }
  }

  /// Whether a renderer event is an instance of a DOM event type, installed
  /// by a web renderer. Without one, events aren't checked.
  static bool Function(Object event, String type)? eventIs;

  /// A renderer event's constructor name and `type`, for warnings.
  static ({String name, String type}) Function(Object event)? describeEvent;

  static final Set<String> _checked = {};

  /// The DOM event types each change reason admits, as upstream's
  /// `ReasonVocabulary` lists them.
  static const Map<String, List<String>> reasonEvents = {
    'trigger-press': ['MouseEvent', 'KeyboardEvent', 'TouchEvent'],
    'trigger-hover': ['PointerEvent'],
    'trigger-focus': ['FocusEvent'],
    'item-press': ['MouseEvent', 'KeyboardEvent'],
    'close-press': ['MouseEvent', 'KeyboardEvent', 'SubmitEvent'],
    'press': ['MouseEvent', 'KeyboardEvent'],
    'list-navigation': ['KeyboardEvent'],
    'link-press': ['MouseEvent', 'KeyboardEvent'],
    'item-hover': ['PointerEvent'],
    'outside-press': ['MouseEvent'],
    'escape-key': ['KeyboardEvent'],
    'focus-out': ['FocusEvent', 'KeyboardEvent'],
    'window-blur': ['Event'],
    'submenu-switch': ['PointerEvent', 'KeyboardEvent'],
    'parent-close': [],
    'anchor-hidden': [],
    'trigger-release': ['PointerEvent'],
    'find-in-page': ['Event'],
    'item-removed': [],
    'reset': [],
    'restore': [],
    'storage-sync': ['StorageEvent'],
    'swipe': ['PointerEvent', 'TouchEvent'],
    'scroll': ['Event'],
    'focus-in': ['FocusEvent'],
    'handle-press': ['MouseEvent', 'KeyboardEvent'],
    'handle-key': ['KeyboardEvent'],
    'content-resize': [],
    'back': ['Event'],
    'imperative': [],
    'shortcut': ['KeyboardEvent'],
    'timeout': [],
    'action': ['MouseEvent', 'KeyboardEvent'],
    'unmount': [],
    'clear-press': ['MouseEvent', 'KeyboardEvent'],
    'input-change': ['Event'],
    'history-key': ['KeyboardEvent'],
    'remove-press': ['MouseEvent', 'KeyboardEvent'],
    'input-commit': ['FocusEvent', 'KeyboardEvent'],
    'step-key': ['KeyboardEvent'],
    'track-press': ['PointerEvent'],
    'drag': ['PointerEvent'],
    'move-key': ['KeyboardEvent'],
    'collapse': ['KeyboardEvent', 'MouseEvent'],
    'resize': [],
    'increment-press': ['PointerEvent', 'MouseEvent'],
    'decrement-press': ['PointerEvent', 'MouseEvent'],
    'wheel': ['WheelEvent'],
    'scrub': ['PointerEvent'],
    'accessibility-adjust': ['Event'],
    'drop': ['DragEvent'],
    'paste': ['ClipboardEvent'],
    'picker': ['Event'],
    'caret-move': ['Event'],
    'cut': ['ClipboardEvent'],
    'undo': ['KeyboardEvent', 'InputEvent'],
    'redo': ['KeyboardEvent', 'InputEvent'],
    'image-load': ['Event'],
    'image-error': ['Event'],
    'src-change': [],
    'toggle-press': ['MouseEvent', 'KeyboardEvent'],
    'form-submit': ['SubmitEvent'],
    'page-hide': ['PageTransitionEvent'],
    'previous-press': ['MouseEvent', 'KeyboardEvent'],
    'next-press': ['MouseEvent', 'KeyboardEvent'],
    'first-press': ['MouseEvent', 'KeyboardEvent'],
    'last-press': ['MouseEvent', 'KeyboardEvent'],
  };

  /// Warns once when a change's event isn't one its reason admits.
  static void checkEvent(
    String reason,
    Object? event, {
    required String component,
    String? id,
  }) {
    final isA = eventIs;
    if (!enabled || event == null || isA == null) return;
    final allowed = reasonEvents[reason];
    if (allowed == null || allowed.any((type) => isA(event, type))) return;
    final described =
        describeEvent?.call(event) ?? (name: '${event.runtimeType}', type: '');
    if (!_checked.add('$reason:${described.name}')) return;
    warn(
      'reported `$reason` with a ${described.name} (`${described.type}`), '
      "which the vocabulary doesn't list.",
      component: component,
      id: id,
    );
  }

  static final Set<String> _preventedOnce = {};

  /// Warns once per callback when its event's preventDefault() was called
  /// in it, expecting to refuse a change that went on anyway.
  static void checkPrevented(
    String callback,
    bool preventedBefore,
    Object? event,
    bool canceled, {
    required String component,
    String? id,
  }) {
    if (!enabled || preventedBefore || canceled || event == null) return;
    if (!defaultPrevented(event)) return;
    if (!_preventedOnce.add('$component:$callback')) return;
    warn(
      '`details.event.preventDefault()` in `$callback` stopped the browser\'s '
      'default, not the change. Call `details.cancel()` to stop the change.',
      component: component,
      id: id,
    );
  }

  static bool wasPrevented(Object? event) =>
      enabled && event != null && defaultPrevented(event);

  /// Clears what the devtools remember, for tests.
  static void reset() {
    _changes.clear();
    _preventedOnce.clear();
    _checked.clear();
  }
}

/// Waits for an owner to pass back a controlled value it was asked to
/// change, and warns when it still has the old value a second later.
class ControlledExpectation {
  final _waiting = <String, ({Timer timer, Object? before})>{};

  void expect({
    required String component,
    String? id,
    required String key,
    required Object? value,
    required String reason,
    required ChangeSource source,
    required Object? Function() current,
  }) {
    if (!SdkDevtools.enabled) return;
    _waiting.remove(key)?.timer.cancel();
    final before = current();
    final timer = Timer(const Duration(seconds: 1), () {
      _waiting.remove(key);
      if (current() != before || before == value) return;
      final asked = key == 'open'
          ? (value == true ? 'to open' : 'to close')
          : 'for `$key` $value';
      final callback = 'on${key[0].toUpperCase()}${key.substring(1)}Change';
      SdkDevtools.warn(
        'asked $asked (`$reason`, `${source.name}`), and `$key` stayed '
        '$before. Update it in `$callback`, right away even when a save or '
        'navigation follows, or call `details.cancel()` there to refuse.',
        component: component,
        id: id,
      );
    });
    _waiting[key] = (timer: timer, before: before);
  }

  /// The owner passed [value] for [key]: stop waiting if it moved.
  void heard(String key, Object? value) {
    final waiting = _waiting[key];
    if (waiting != null && waiting.before != value) {
      waiting.timer.cancel();
      _waiting.remove(key);
    }
  }

  void cancel(String key) => _waiting.remove(key)?.timer.cancel();

  void forget() {
    for (final w in _waiting.values) {
      w.timer.cancel();
    }
    _waiting.clear();
  }
}

/// An enum reason as upstream spells it: `closePress` becomes `close-press`.
String devReason(Object reason) {
  final name = reason is Enum ? reason.name : '$reason';
  return name.replaceAllMapped(
    RegExp('[A-Z]'),
    (m) => '-${m[0]!.toLowerCase()}',
  );
}
