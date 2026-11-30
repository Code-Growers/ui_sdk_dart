/// Defers a synchronous owner update until all change callbacks can veto it.
class ChangeRequest {
  bool _requesting = false;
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
