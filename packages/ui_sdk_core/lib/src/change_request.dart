import 'dart:async';

/// Defers a synchronous owner update until all change callbacks can veto it.
class ChangeRequest {
  bool _requesting = false;
  bool get isRequesting => _requesting;
  void Function()? _pending;

  bool run(bool Function() request, void Function() accepted) {
    if (_requesting) return false;
    _requesting = true;
    void Function()? pending;
    try {
      if (!request()) return false;
      pending = _pending;
    } finally {
      _requesting = false;
      _pending = null;
    }
    accepted();
    pending?.call();
    return true;
  }

  void sync(void Function() update) {
    if (_requesting) {
      _pending = update;
    } else {
      update();
    }
  }
}

/// A value requested inside its own callback supersedes the outer request.
/// An echo of the in-flight value belongs to the original request and veto.
class SupersedingChangeRequest<T> {
  SupersedingChangeRequest(this.equals);
  final bool Function(T left, T right) equals;
  ({T value, ChangeRequest request})? _active;
  int _revision = 0;

  bool run(
    T value,
    bool Function() request,
    void Function() accepted, {
    required bool unchanged,
  }) {
    final parent = _active;
    if (parent != null && equals(parent.value, value)) return false;
    final revision = ++_revision;
    // Asking for the old value can still put back an outer request.
    if (unchanged) return false;
    final current = ChangeRequest();
    _active = (value: value, request: current);
    try {
      return current.run(request, () {
        if (_revision == revision) accepted();
      });
    } finally {
      _active = parent;
    }
  }

  void sync(void Function() update) {
    final active = _active;
    if (active == null) {
      update();
    } else {
      active.request.sync(update);
    }
  }
}

/// The value a command builds on: what a controlled change last asked for,
/// until the owner answers it, and the rendered value otherwise.
///
/// The owner of a controlled value renders later, so a second command in the
/// same tick would start from the old value and lose the first. An owner that
/// syncs, even with an equal value, answers the ask. One that keeps its value
/// without syncing answers it by the end of the tick.
class LatestValue<T> {
  LatestValue(this._rendered);
  final T Function() _rendered;
  T? _asked;
  bool _pending = false;
  int _revision = 0;

  /// Moves whenever a change asks or the owner answers.
  int get revision => _revision;

  /// Whether a controlled change still waits for its owner.
  bool get pending => _pending;
  T get value => _pending ? _asked as T : _rendered();

  /// Records what an accepted controlled change asked for.
  void ask(T next) {
    _asked = next;
    _pending = true;
    final revision = ++_revision;
    scheduleMicrotask(() {
      if (_revision == revision) clear();
    });
  }

  /// The owner answered, with whichever value.
  void clear() {
    _asked = null;
    _pending = false;
    _revision++;
  }
}
