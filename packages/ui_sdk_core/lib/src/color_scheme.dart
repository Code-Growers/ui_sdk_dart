import 'pointer_kind.dart' show MediaQueryView, MediaQueryWatch;
import 'preference.dart';
import 'storage.dart';

/// A color scheme the app can choose: [light], [dark], or [system], which
/// follows the browser's preference.
enum ColorSchemeValue { system, light, dark }

/// A scheme as the browser knows it: [light], [dark], or [unknown] on the
/// server, before hydration, and in browsers without `prefers-color-scheme`.
enum SystemColorScheme { light, dark, unknown }

/// Everything a color scheme knows. The same object until something changes.
final class ColorSchemeState {
  const ColorSchemeState({required this.value, required this.system})
    : resolved = value == ColorSchemeValue.system
          ? system
          : value == ColorSchemeValue.light
          ? SystemColorScheme.light
          : SystemColorScheme.dark;

  /// What the app chose. [ColorSchemeValue.system] follows the browser.
  final ColorSchemeValue value;

  /// What the browser prefers.
  final SystemColorScheme system;

  /// What shows: [value], or [system] when [value] is `system`.
  final SystemColorScheme resolved;

  @override
  bool operator ==(Object other) =>
      other is ColorSchemeState &&
      other.value == value &&
      other.system == system;

  @override
  int get hashCode => Object.hash(value, system);

  @override
  String toString() =>
      'ColorSchemeState(value: ${value.name}, system: ${system.name}, '
      'resolved: ${resolved.name})';
}

final class _Shared {
  _Shared(MediaQueryView view)
    : query = view.matchMedia('(prefers-color-scheme: dark)') {
    // A browser that doesn't know the feature reports the query as "not all".
    supported = query.media != 'not all';
  }

  final MediaQueryWatch query;
  late final bool supported;
  final listeners = <void Function()>{};
  void Function()? stop;

  void notify() {
    for (final listener in [...listeners]) {
      listener();
    }
  }
}

final _sharedByView = Expando<_Shared>('color scheme query');

// The view's one query and its listeners, made the first time a color scheme
// reads it.
_Shared? _sharedOf(MediaQueryView? view) =>
    view == null ? null : _sharedByView[view] ??= _Shared(view);

/// The app's color scheme: a choice of system, light or dark, the browser's
/// preference, and what shows. Upstream's `createColorScheme`.
///
/// Create one per scope, like the page or a dark sidebar. Every color scheme
/// on a [view] shares one `prefers-color-scheme` query and one listener.
/// Without a view, like on a server, the browser's preference stays at
/// [initial]. It's a preference on `data-color-scheme`, so pass it to
/// [preferencesScript] with any others.
final class ColorSchemePreference implements PreferenceLike {
  ColorSchemePreference({
    ColorSchemeValue defaultValue = ColorSchemeValue.system,
    this.initial = SystemColorScheme.unknown,
    void Function(PreferenceChange<ColorSchemeValue> change)? onValueChange,
    this.onSystemValueChange,
    ValueStorage? storage,
    bool global = false,
    MediaQueryView? view,
  }) : _view = view,
       _choice = Preference(
         values: [for (final value in ColorSchemeValue.values) value.name],
         defaultValue: defaultValue.name,
         attribute: 'data-color-scheme',
         global: global,
         storage: storage,
         onValueChange: onValueChange == null
             ? null
             : (change) {
                 final mine = PreferenceChange(
                   ColorSchemeValue.values.byName(change.value),
                   change.reason,
                 );
                 onValueChange(mine);
                 if (mine.cancelled) change.cancel();
               },
       ) {
    initialState = ColorSchemeState(
      value: ColorSchemeValue.values.byName(_choice.initialState.value),
      system: initial,
    );
    _state = initialState;
  }

  final MediaQueryView? _view;
  final Preference _choice;

  /// The browser's preference the server and the first render assume, like
  /// [colorSchemeOf] a request's hint.
  final SystemColorScheme initial;

  /// Called when the browser's preference changes, while something
  /// subscribes or follows.
  final void Function(SystemColorScheme value)? onSystemValueChange;

  /// What the server and the first render show.
  late final ColorSchemeState initialState;
  late ColorSchemeState _state;
  final _listeners = <void Function(ColorSchemeState)>[];
  SystemColorScheme? _lastSystem;
  void Function()? _unwatchChoice;

  @override
  String get attribute => _choice.attribute;
  @override
  bool get global => _choice.global;
  @override
  List<String> get values => _choice.values;
  @override
  String get defaultValue => _choice.defaultValue;
  @override
  ValueStorage? get storage => _choice.storage;

  SystemColorScheme _systemNow() {
    final shared = _sharedOf(_view);
    if (shared == null || !shared.supported) return initial;
    return shared.query.matches
        ? SystemColorScheme.dark
        : SystemColorScheme.light;
  }

  /// What the color scheme knows now. The same object until something
  /// changes.
  ColorSchemeState get() {
    final value = ColorSchemeValue.values.byName(_choice.get().value);
    final system = _systemNow();
    if (_state.value != value || _state.system != system) {
      _state = ColorSchemeState(value: value, system: system);
    }
    return _state;
  }

  /// Changes the app's scheme, through `onValueChange`, which can cancel it.
  /// Returns whether it changed.
  bool set(
    ColorSchemeValue value, {
    PreferenceReason reason = PreferenceReason.imperative,
    Object? event,
  }) => _choice.set(value.name, reason: reason, event: event);

  void _notify() {
    final next = get();
    for (final listener in [..._listeners]) {
      listener(next);
    }
  }

  void _onSystem() {
    final system = _systemNow();
    if (system == _lastSystem) return;
    _lastSystem = system;
    if (system != SystemColorScheme.unknown) {
      onSystemValueChange?.call(system);
    }
    _notify();
  }

  /// Hears every change, to the app's scheme or the browser's preference.
  /// Returns the function that stops it.
  void Function() subscribe(void Function(ColorSchemeState state) listener) {
    // A wrapper per subscription, so the same listener subscribed twice
    // stops once per call.
    void entry(ColorSchemeState state) => listener(state);
    _listeners.add(entry);
    final shared = _sharedOf(_view);
    if (_listeners.length == 1) {
      if (shared != null && shared.supported) {
        _lastSystem = _systemNow();
        if (shared.listeners.isEmpty) {
          shared.stop = shared.query.listen(shared.notify);
        }
        shared.listeners.add(_onSystem);
      }
      // The choice's first subscriber reads back what was saved.
      _unwatchChoice = _choice.subscribe((_) => _notify());
    }
    var stopped = false;
    return () {
      if (stopped) return;
      stopped = true;
      if (!_listeners.remove(entry) || _listeners.isNotEmpty) return;
      _unwatchChoice?.call();
      _unwatchChoice = null;
      if (shared == null || !shared.listeners.remove(_onSystem)) return;
      if (shared.listeners.isEmpty) {
        shared.stop?.call();
        shared.stop = null;
      }
    };
  }

  /// Keeps [store] set to the color scheme's state. Call it from a part's
  /// binding: the store starts at [initialState], catches up a microtask
  /// later, and follows every change after that. Returns the cleanup.
  void Function() follow(FollowStore<ColorSchemeState> store) =>
      followIn(get, (listener) => subscribe((_) => listener()), store);
}

final _quoted = RegExp(r'^"(.*)"$');

/// The browser's preference a `Sec-CH-Prefers-Color-Scheme` request header
/// reports, for [ColorSchemePreference]'s `initial`: unknown when it's missing or
/// unknown.
SystemColorScheme colorSchemeOf(String? hint) {
  final value = hint?.trim().replaceFirstMapped(_quoted, (m) => m[1]!);
  return switch (value) {
    'light' => SystemColorScheme.light,
    'dark' => SystemColorScheme.dark,
    _ => SystemColorScheme.unknown,
  };
}
