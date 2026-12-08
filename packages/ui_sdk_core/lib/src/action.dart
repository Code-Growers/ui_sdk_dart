import 'dart:async';

final _popupResults = Expando<bool>();

Future<T> popupResultFuture<T>(Future<T> result) {
  _popupResults[result] = true;
  return result;
}

/// A one-shot cancellation signal for imperative popup openings.
class PopupOpenSignal {
  final _requests = <Object, void Function()>{};
  bool _cancelled = false;
  bool get cancelled => _cancelled;

  /// Requests a close from each opening still using this signal.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    final requests = _requests.values.toList();
    _requests.clear();
    for (final request in requests) {
      request();
    }
  }

  /// Listens while a caller is waiting to start an opening.
  void Function() onCancel(void Function() listener) {
    if (_cancelled) {
      listener();
      return () {};
    }
    final key = Object();
    _requests[key] = Zone.current.bindCallbackGuarded(listener);
    return () => _requests.remove(key);
  }

  void _watch<T>(Completer<T> session, void Function() requestClose) {
    if (_cancelled || session.isCompleted || _requests.containsKey(session)) {
      return;
    }
    _requests[session] = Zone.current.bindCallbackGuarded(() {
      if (!session.isCompleted) requestClose();
    });
    session.future.then<void>((_) => _requests.remove(session));
  }
}

/// Associates cancellation with the shared result of this particular opening.
Future<T> popupSessionResult<T>(
  Completer<T> session, {
  required PopupOpenSignal? signal,
  required void Function() requestClose,
}) {
  signal?._watch(session, requestClose);
  return popupResultFuture(session.future);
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
    if (work.isNotEmpty) {
      return Future.wait(work, eagerError: true).then<void>((_) {});
    }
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
      assert(() {
        // ignore: avoid_print
        print('ui-sdk: an action failed: $e');
        return true;
      }());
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
