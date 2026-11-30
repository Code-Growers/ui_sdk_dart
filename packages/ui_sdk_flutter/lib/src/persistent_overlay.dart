import 'package:flutter/widgets.dart';

/// Entries that stay in front when a UI SDK modal route opens later.
class PersistentOverlay {
  static final _overlays = <OverlayState, Set<OverlayEntry>>{};

  static void Function() attach(OverlayState host, OverlayEntry entry) {
    host.insert(entry);
    _overlays.putIfAbsent(host, () => {}).add(entry);
    return () {
      final entries = _overlays[host];
      if (entries?.remove(entry) != true) return;
      if (entries!.isEmpty) _overlays.remove(host);
      entry.remove();
      entry.dispose();
    };
  }

  static void raise(OverlayState host) {
    for (final entry in _overlays[host] ?? const <OverlayEntry>{}) {
      entry.remove();
      host.insert(entry);
    }
  }
}
