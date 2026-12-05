import 'controller.dart';
import 'dialog.dart';
import 'toast.dart';

class SdkOverlayEntry {
  const SdkOverlayEntry._(this.id, this.type, this.data);
  final String id, type;
  final Object? data;
}

/// A registry of overlays opened by code. Each renderer supplies its own host.
class SdkOverlays with ControllerNotifications {
  List<SdkOverlayEntry> _entries = const [];
  int _sequence = 0, _hosts = 0;
  List<SdkOverlayEntry> get entries => _entries;
  bool get hasHost => _hosts > 0;

  String mount(String type, Object? data) {
    if (type.isEmpty) throw ArgumentError.value(type, 'type');
    final id = '$type-${++_sequence}';
    _entries = List.unmodifiable([
      ..._entries,
      SdkOverlayEntry._(id, type, data),
    ]);
    notifyListeners();
    return id;
  }

  void unmount(String id) {
    final entry = _entries.where((entry) => entry.id == id).firstOrNull;
    if (entry == null) return;
    _entries = List.unmodifiable(_entries.where((entry) => entry.id != id));
    if (entry.data case final ConfirmQueue<ConfirmOptions> queue) {
      queue.controller.unmount();
    }
    notifyListeners();
  }

  void Function() attachHost() {
    _hosts++;
    var attached = true;
    return () {
      if (!attached) return;
      attached = false;
      _hosts--;
    };
  }

  Toaster? _toaster;
  ConfirmQueue<ConfirmOptions>? _confirm;

  /// The shared toaster. Its first toast asks the host for a region, unless
  /// the app placed one for it.
  Toaster get toaster => _toaster ??= Toaster()
    ..needsRegion = () {
      final current = _toaster!;
      if (!_entries.any((entry) => identical(entry.data, current))) {
        mount('toaster', current);
      }
    };

  Future<bool> confirm(ConfirmOptions options) {
    final queue = _confirm ??= ConfirmQueue<ConfirmOptions>();
    if (!_entries.any((entry) => identical(entry.data, queue))) {
      mount('confirm', queue);
    }
    return queue(options);
  }
}

SdkOverlays createOverlays() => SdkOverlays();
final sharedSdkOverlays = createOverlays();
