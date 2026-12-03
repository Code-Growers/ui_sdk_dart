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

T withChangeSource<T>(ChangeSource source, T Function() run) {
  final previous = _dispatchSource;
  _dispatchSource = source;
  try {
    return runZoned(run, zoneValues: {_sourceKey: source});
  } finally {
    _dispatchSource = previous;
  }
}

ChangeSource resolveChangeSource({required bool programmatic}) {
  final cause = currentChangeSource;
  return programmatic && cause != ChangeSource.agent
      ? ChangeSource.programmatic
      : cause;
}
