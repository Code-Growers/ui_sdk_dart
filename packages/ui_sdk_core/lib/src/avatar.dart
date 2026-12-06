import 'dart:async';
import 'controller.dart';

enum AvatarStatus { idle, loading, loaded, error }

enum AvatarReason { sourceChanged, imageLoaded, imageFailed }

/// Owns the fallback timer and rejects completions from superseded requests.
class AvatarController with ControllerNotifications {
  AvatarController({Duration delay = Duration.zero, this.onStatus})
    : _delay = delay,
      _elapsed = delay <= Duration.zero;
  final void Function(AvatarStatus, AvatarReason)? onStatus;
  Duration _delay;
  Timer? _timer;
  bool _elapsed, _mounted = false, _disposed = false;
  AvatarStatus _status = AvatarStatus.idle;
  int _generation = 0;
  AvatarStatus get status => _status;
  bool get delayElapsed => _elapsed;
  bool get showFallback => status != AvatarStatus.loaded && _elapsed;
  void mount() {
    if (_disposed || _mounted) return;
    _mounted = true;
    _startTimer();
  }

  void setDelay(Duration delay) {
    if (_disposed || _delay == delay) return;
    _delay = delay;
    _timer?.cancel();
    _elapsed = delay <= Duration.zero;
    if (_mounted) _startTimer();
    notifyListeners();
  }

  void _startTimer() {
    if (!_elapsed) {
      _timer = Timer(_delay, () {
        _elapsed = true;
        notifyListeners();
      });
    }
  }

  int sourceChanged({required bool hasImage, bool? loaded}) {
    _generation++;
    if (!hasImage) {
      _report(AvatarStatus.idle, AvatarReason.sourceChanged);
    } else if (loaded != null) {
      _report(
        loaded ? AvatarStatus.loaded : AvatarStatus.error,
        loaded ? AvatarReason.imageLoaded : AvatarReason.imageFailed,
      );
    } else if (status != AvatarStatus.loaded) {
      _report(AvatarStatus.loading, AvatarReason.sourceChanged);
    }
    return _generation;
  }

  void settle(int generation, {required bool loaded}) {
    if (_disposed || generation != _generation || status == AvatarStatus.idle) {
      return;
    }
    _report(
      loaded ? AvatarStatus.loaded : AvatarStatus.error,
      loaded ? AvatarReason.imageLoaded : AvatarReason.imageFailed,
    );
  }

  void _report(AvatarStatus next, AvatarReason reason) {
    if (_disposed || _status == next) return;
    _status = next;
    onStatus?.call(next, reason);
    notifyListeners();
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
  }
}
