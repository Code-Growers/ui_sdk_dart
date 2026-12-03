import 'dart:async';

enum ChangeSource { mouse, touch, pen, keyboard, virtual, programmatic, agent }

final _sourceKey = Object();
ChangeSource get currentChangeSource =>
    Zone.current[_sourceKey] as ChangeSource? ?? ChangeSource.programmatic;
T withChangeSource<T>(ChangeSource source, T Function() run) =>
    runZoned(run, zoneValues: {_sourceKey: source});

ChangeSource resolveChangeSource({required bool programmatic}) {
  final cause = currentChangeSource;
  return programmatic && cause != ChangeSource.agent
      ? ChangeSource.programmatic
      : cause;
}
