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
