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

/// Tracks fieldset inheritance when a controller drives one or more views.
mixin MountedFieldsets {
  final _formDisabledReaders = <Object, bool Function()>{};

  void Function() bindFormDisabled(bool Function() read) {
    final binding = Object();
    _formDisabledReaders[binding] = read;
    return () => _formDisabledReaders.remove(binding);
  }

  /// A shared controller can still operate through any enabled view.
  bool get disabledByForm =>
      _formDisabledReaders.isNotEmpty &&
      _formDisabledReaders.values.every((read) => read());
}

class ValueChange<T, R> {
  ValueChange(this.value, this.reason)
    : event = currentChangeEvent,
      _watch = currentChangeWatch {
    if (_watch case final watch?) {
      watch.made++;
      watch.requested.add(value);
    }
  }
  final T value;
  final R reason;

  /// The renderer event behind the change, when one was handed to it.
  final Object? event;
  final ChangeWatch? _watch;
  bool _cancelled = false;
  bool get cancelled => _cancelled;
  void cancel() {
    _cancelled = true;
    _watch?.cancelled = true;
  }
}

/// The renderer event and modifier keys captured when an item was chosen.
class ActionInput {
  const ActionInput({
    this.event,
    this.control = false,
    this.alt = false,
    this.meta = false,
    this.shift = false,
  });
  final Object? event;
  final bool control, alt, meta, shift;
}

class ActionDetails {
  ActionDetails([this.input = const ActionInput()])
    : source = currentChangeSource;
  final ActionInput input;
  final ChangeSource source;
}

class ActionSelection<R> extends ValueChange<String, R> {
  ActionSelection(super.value, super.reason, this.details);
  final ActionDetails details;
  ChangeSource get source => details.source;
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
