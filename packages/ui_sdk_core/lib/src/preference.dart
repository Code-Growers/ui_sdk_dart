import 'dart:async';

import 'change_source.dart';
import 'controller.dart';
import 'storage.dart';

/// Why a preference changed.
enum PreferenceReason {
  /// The app called `set`.
  imperative,

  /// Someone chose it, like from a menu item.
  itemPress,

  /// The saved value was read back once something subscribed.
  restore,

  /// Another storage with the same ID, or another tab, wrote it.
  storageSync,
}

/// A preference's change, which `cancel` keeps from happening.
class PreferenceChange<V> extends ValueChange<V, PreferenceReason> {
  PreferenceChange(super.value, super.reason)
    : source = resolveChangeSource(
        programmatic: reason != PreferenceReason.itemPress,
      );

  /// What caused it: programmatic unless someone chose it.
  final ChangeSource source;
}

/// A state with `get` and `set`, like a primitive's key, that `follow` keeps
/// in step.
typedef FollowStore<T> = ({T Function() get, void Function(T value) set});

/// Keeps [store] set to [source]'s state, from a part's binding: the store
/// starts where the server's did, catches up a microtask later, once
/// hydration is done, and follows every change after that. Returns the
/// cleanup.
void Function() followIn<T>(
  T Function() get,
  void Function() Function(void Function() listener) subscribe,
  FollowStore<T> store,
) {
  void write() {
    final next = get();
    if (!identical(store.get(), next)) store.set(next);
  }

  var stopped = false;
  void Function()? unsubscribe;
  // A microtask later, so every part hydrated in this pass renders what the
  // server did first.
  scheduleMicrotask(() {
    if (stopped) return;
    unsubscribe = subscribe(write);
    write();
  });
  return () {
    stopped = true;
    unsubscribe?.call();
  };
}

/// What [preferencesScript] takes: a [Preference] or a [ColorSchemePreference].
abstract interface class PreferenceLike {
  /// The attribute that shows the value.
  String get attribute;

  /// Whether the attribute goes on `<html>`.
  bool get global;

  /// Every value it allows.
  List<String> get values;

  /// The value when nothing allowed is saved.
  String get defaultValue;

  /// Where the value is kept.
  ValueStorage? get storage;
}

/// A preference's state: the same object until the value changes.
final class PreferenceState {
  const PreferenceState(this.value);
  final String value;

  @override
  bool operator ==(Object other) =>
      other is PreferenceState && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'PreferenceState($value)';
}

void _checkAttribute(String attribute) {
  if (!isDataAttribute(attribute)) {
    throw ArgumentError.value(
      attribute,
      'attribute',
      'A preference only shows itself on data-* attributes',
    );
  }
}

/// A value people choose from a list, like an emoji skin tone, kept between
/// visits in [storage] and shown on [attribute], so CSS styles by it.
/// Upstream's `createPreference`.
///
/// A cookie is read as the preference is created, on the server and in the
/// browser alike, so hydration matches. localStorage and sessionStorage are
/// read back once something subscribes, after hydration.
final class Preference implements PreferenceLike {
  Preference({
    required this.values,
    required this.defaultValue,
    required this.attribute,
    this.global = false,
    this.storage,
    this.onValueChange,
  }) {
    _checkAttribute(attribute);
    if (!values.contains(defaultValue)) {
      throw ArgumentError.value(
        defaultValue,
        'defaultValue',
        "isn't one of the preference's values",
      );
    }
    final storage = this.storage;
    _synced = storage != null && storage.readsOnServer ? storage.get() : null;
    _read = storage != null && storage.readsOnServer;
    // A storage the server reads too starts the value on both sides.
    final start = _isValue(_synced) ? _synced! : defaultValue;
    _value = start;
    initialState = PreferenceState(start);
    _state = initialState;
  }

  /// Every value people can choose. A saved value outside it is ignored.
  @override
  final List<String> values;

  /// The value before anything is saved, and after a saved value is removed.
  @override
  final String defaultValue;

  /// The attribute that shows the value, like `data-skin-tone`.
  @override
  final String attribute;

  /// Whether the attribute goes on `<html>`, for a preference the whole page
  /// styles by. Otherwise it goes on the element around the script.
  @override
  final bool global;

  /// Where the value is kept between visits.
  @override
  final ValueStorage? storage;

  /// Called before the value changes. `cancel()` keeps the current one.
  final void Function(PreferenceChange<String> change)? onValueChange;

  /// What the server and the first render show: [defaultValue], or the
  /// value a cookie keeps.
  late final PreferenceState initialState;

  late String _value;
  late PreferenceState _state;
  // What the storage held when this last read or wrote it, so subscribing
  // again catches up with whatever changed in between, removals too.
  String? _synced;
  // Whether the storage was read yet ([_synced] is valid).
  bool _read = false;
  String? _peeked;
  bool _hasPeeked = false;
  bool _changed = false;
  final _listeners = <void Function(PreferenceState)>[];
  void Function()? _unwatch;

  bool _isValue(String? value) => value != null && values.contains(value);

  // What a read shows before anything subscribes: the saved value, read
  // once, so a render in the browser only starts with it.
  String _shown() {
    final storage = this.storage;
    if (_read || _changed || storage == null || storage.readsOnServer) {
      return _value;
    }
    if (!_hasPeeked) {
      _peeked = storage.get();
      _hasPeeked = true;
    }
    return _isValue(_peeked) ? _peeked! : _value;
  }

  /// The current state, the same object until the value changes. Before
  /// anything subscribes it's the saved value, for a render in the browser
  /// only. Hydrate from [initialState].
  PreferenceState get() {
    final current = _shown();
    if (_state.value != current) _state = PreferenceState(current);
    return _state;
  }

  /// Changes the value, through [onValueChange], which can cancel it, and
  /// saves it. Returns whether it changed.
  bool set(
    String next, {
    PreferenceReason reason = PreferenceReason.imperative,
    Object? event,
  }) {
    if (next == _shown() || !_isValue(next)) return false;
    final change = withChangeEvent(
      event,
      () => PreferenceChange<String>(next, reason),
    );
    onValueChange?.call(change);
    if (change.cancelled) return false;
    _value = next;
    _changed = true;
    // A value read from storage is already there.
    if (reason != PreferenceReason.restore &&
        reason != PreferenceReason.storageSync &&
        (storage?.set(next) ?? false)) {
      _synced = next;
      _read = true;
    }
    final current = get();
    for (final listener in [..._listeners]) {
      listener(current);
    }
    return true;
  }

  /// Hears every change. The first subscriber reads back the saved value.
  /// Returns the function that stops it.
  void Function() subscribe(void Function(PreferenceState state) listener) {
    // A wrapper per subscription, so the same listener subscribed twice
    // stops once per call.
    void entry(PreferenceState state) => listener(state);
    _listeners.add(entry);
    final storage = this.storage;
    if (_listeners.length == 1 && storage != null) {
      // Read back what was saved, now that hydration is done, then hear
      // other tabs.
      final current = storage.get();
      if (!_read || current != _synced) {
        final first = !_read;
        _synced = current;
        _read = true;
        // Nothing saved the first time keeps the starting value. A value
        // removed since the last read goes back to the default.
        if (_isValue(current)) {
          set(current!, reason: PreferenceReason.restore);
        } else if (!first) {
          set(defaultValue, reason: PreferenceReason.restore);
        }
      }
      _unwatch = storage.subscribe((next) {
        _synced = next;
        _read = true;
        set(
          _isValue(next) ? next! : defaultValue,
          reason: PreferenceReason.storageSync,
        );
      });
    }
    var stopped = false;
    return () {
      if (stopped) return;
      stopped = true;
      if (!_listeners.remove(entry) || _listeners.isNotEmpty) return;
      _unwatch?.call();
      _unwatch = null;
    };
  }

  /// Keeps [store] set to the preference's state. Call it from a part's
  /// binding: the store starts at [initialState], catches up a microtask
  /// later, and follows every change after that. Returns the cleanup.
  void Function() follow(FollowStore<PreferenceState> store) =>
      followIn(get, (listener) => subscribe((_) => listener()), store);
}

/// The inline script that a preferences element renders as its first child.
/// As the page loads, before any bundle, it puts each preference's saved
/// value, or its default, on its attribute: on `<html>` for a global one,
/// and on the element around the script for the rest. Every preference with
/// the same storage reads it once. A value that isn't one of a preference's
/// values is never written.
String preferencesScript(List<PreferenceLike> preferences) {
  final list = [
    for (final preference in preferences)
      () {
        _checkAttribute(preference.attribute);
        final storage = preference.storage;
        return [
          storage?.kind.name,
          storage?.id,
          preference.attribute,
          preference.global,
          preference.values,
          preference.defaultValue,
        ];
      }(),
  ];
  return '(function(r,p){var t=document.currentScript,e=t&&t.parentElement;'
      'for(var j=0;j<p.length;j++){try{var x=p[j],s=x[0]?r(x[0],x[1]):null;'
      'if(x[4].indexOf(s)<0)s=x[5];var o=x[3]?document.documentElement:e;'
      'if(o)o.setAttribute(x[2],s)}catch(n){}}})'
      '($readSavedScript,${scriptLiteral(list)})';
}
