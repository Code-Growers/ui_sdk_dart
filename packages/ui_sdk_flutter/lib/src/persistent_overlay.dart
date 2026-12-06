import 'package:flutter/widgets.dart';

/// Entries that stay in front when a UI SDK modal route opens later.
class PersistentOverlay {
  static final _overlays = <OverlayState, Set<OverlayEntry>>{};
  static final _onTop = <OverlayEntry>{};

  /// Inserts [entry] into [host] and keeps it in front of modal routes. With
  /// [onTop], like the toast region, it also stays above the other persistent
  /// entries, including those attached after it.
  static void Function() attach(
    OverlayState host,
    OverlayEntry entry, {
    bool onTop = false,
  }) {
    final entries = _overlays.putIfAbsent(host, () => {});
    final above = onTop ? null : entries.where(_onTop.contains).firstOrNull;
    host.insert(entry, below: above);
    entries.add(entry);
    if (onTop) _onTop.add(entry);
    return () {
      _onTop.remove(entry);
      final entries = _overlays[host];
      if (entries?.remove(entry) != true) return;
      if (entries!.isEmpty) _overlays.remove(host);
      entry.remove();
      entry.dispose();
    };
  }

  /// Puts the persistent entries back in front in [host], as SDK modal
  /// routes do when they open.
  static void raise(OverlayState host) {
    final entries = _overlays[host] ?? const <OverlayEntry>{};
    // Those kept on top go last, so they stay above the others.
    for (final entry in [
      ...entries.where((e) => !_onTop.contains(e)),
      ...entries.where(_onTop.contains),
    ]) {
      entry.remove();
      host.insert(entry);
    }
  }
}
