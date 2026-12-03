import 'change_source.dart';

/// Synchronous change notifications for headless controllers on Dart or Flutter.
mixin ControllerNotifications {
  final _listeners = <void Function()>{};
  bool get hasListeners => _listeners.isNotEmpty;
  void addListener(void Function() callback) => _listeners.add(callback);
  void removeListener(void Function() callback) => _listeners.remove(callback);
  void notifyListeners() {
    for (final listener in _listeners.toList()) {
      if (_listeners.contains(listener)) listener();
    }
  }
}

class ValueChange<T, R> {
  ValueChange(this.value, this.reason);
  final T value;
  final R reason;
  bool _cancelled = false;
  bool get cancelled => _cancelled;
  void cancel() => _cancelled = true;
}

/// An open or close request, including the result a close would deliver.
class PopupOpenChange<Reason, Result> extends ValueChange<bool, Reason> {
  PopupOpenChange(
    super.value,
    super.reason, {
    this.returnValue,
    this.source = ChangeSource.programmatic,
  });

  final Result? returnValue;
  final ChangeSource source;
}
