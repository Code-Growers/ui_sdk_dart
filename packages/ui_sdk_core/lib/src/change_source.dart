import 'dart:async';

enum ChangeSource { mouse, touch, pen, keyboard, virtual, programmatic, agent }

final _sourceKey = Object();
// A native callback can re-enter Dart in the zone where its listener was
// registered. Keep the synchronous source until dispatch returns. The zone
// also carries that source into work the action schedules.
ChangeSource? _dispatchSource;
ChangeSource get currentChangeSource =>
    _dispatchSource ??
    Zone.current[_sourceKey] as ChangeSource? ??
    ChangeSource.programmatic;

final _givenKey = Object();

/// Attributes imperative controller calls to an explicit application source.
/// Internal dispatch scopes keep their input modality but clear this override
/// so a second controller changed from a callback remains programmatic.
T withSource<T>(ChangeSource source, T Function() run) =>
    _scope(source, run, given: true);

T withChangeSource<T>(ChangeSource source, T Function() run) =>
    _scope(source, run, given: false);

T _scope<T>(ChangeSource source, T Function() run, {required bool given}) {
  final previous = _dispatchSource;
  _dispatchSource = source;
  try {
    return runZoned(run, zoneValues: {_sourceKey: source, _givenKey: given});
  } finally {
    _dispatchSource = previous;
  }
}

bool _restoring = false;

/// Preserves the caller's source when history writes through imperative setters.
T withRestorationSource<T>(ChangeSource source, T Function() run) {
  final wasRestoring = _restoring;
  _restoring = true;
  try {
    return withChangeSource(source, run);
  } finally {
    _restoring = wasRestoring;
  }
}

ChangeSource resolveChangeSource({required bool programmatic}) {
  final cause = currentChangeSource;
  return programmatic &&
          !_restoring &&
          cause != ChangeSource.agent &&
          Zone.current[_givenKey] != true
      ? ChangeSource.programmatic
      : cause;
}

final _eventKey = Object();

/// The renderer event behind the change being made, if a caller passed one.
Object? get currentChangeEvent => Zone.current[_eventKey];

/// Runs [run] with [event] as the event behind the changes it makes, so each
/// [ValueChange] it reports carries it. A null [event] keeps the current one.
T withChangeEvent<T>(Object? event, T Function() run) =>
    event == null ? run() : runZoned(run, zoneValues: {_eventKey: event});

/// Counts the change requests made while a call runs, and whether one was
/// canceled, so an agent can tell a change its app turned down from one a
/// parent takes a moment later.
class ChangeWatch {
  int made = 0;
  bool cancelled = false;

  /// What they asked for.
  final requested = <Object?>[];
}

final _watchKey = Object();

/// The watch of the call running now, if any.
ChangeWatch? get currentChangeWatch => Zone.current[_watchKey] as ChangeWatch?;

/// Runs [run] with [watch] counting the change requests it makes.
T watchChanges<T>(ChangeWatch watch, T Function() run) =>
    runZoned(run, zoneValues: {_watchKey: watch});
