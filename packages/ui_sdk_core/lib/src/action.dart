import 'dart:async';

final _popupResults = Expando<bool>();

Future<T> popupResultFuture<T>(Future<T> result) {
  _popupResults[result] = true;
  return result;
}

/// A popup result settles when the user closes a surface opened by the
/// action. A button stays available while that surface is open.
bool awaitsAction(Object? result) =>
    result is Future && _popupResults[result] != true;

/// Tracks actions that have been pending long enough to announce.
class PendingAnnouncements {
  final _timers = <String, Timer>{};
  final _announced = <String>{};
  bool get active => _announced.isNotEmpty;

  void update(String key, bool pending, void Function() changed) {
    if (pending) {
      _timers[key] ??= Timer(const Duration(seconds: 1), () {
        _announced.add(key);
        changed();
      });
    } else {
      _timers.remove(key)?.cancel();
      _announced.remove(key);
    }
  }

  void clear() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _announced.clear();
  }
}

/// Lifecycle of one action. Re-entrant presses are ignored until it settles.
class ButtonAction {
  bool _running = false;
  bool get running => _running;
  bool pending = false;
  Object? error;

  /// Runs callbacks synchronously in order and observes all returned work.
  /// The first failure releases the action, even if another callback is pending.
  Future<void> pressAll(
    void Function(void Function(FutureOr<void>) track) actions, {
    required void Function() changed,
  }) => press(() {
    final work = <Future<void>>[];
    void track(FutureOr<void> result) {
      if (result is Future<void> && awaitsAction(result)) work.add(result);
    }

    try {
      actions(track);
    } catch (error, stack) {
      if (work.isEmpty) rethrow;
      // Keep observing earlier futures if a later callback throws.
      work.add(Future<void>.error(error, stack));
    }
    if (work.length == 1) return work.single;
    if (work.isNotEmpty)
      return Future.wait(work, eagerError: true).then<void>((_) {});
  }, changed: changed);

  Future<void> press(
    FutureOr<void> Function() action, {
    required void Function() changed,
  }) async {
    if (_running) return;
    _running = true;
    final hadError = error != null;
    error = null;
    try {
      final result = action();
      if (result is Future<void> && awaitsAction(result)) {
        pending = true;
        changed();
        await result;
      } else if (hadError) {
        changed();
      }
    } catch (e) {
      error = e;
      if (!pending) changed();
    } finally {
      _running = false;
      if (pending) {
        pending = false;
        changed();
      }
    }
  }
}
