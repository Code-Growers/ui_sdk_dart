import 'package:flutter/widgets.dart';

/// Shares one route Back handler across popups, so one request reaches only
/// the last popup opened on that route.
class PopupBackScope extends StatefulWidget {
  const PopupBackScope({
    this.route,
    this.open = true,
    required this.onBack,
    required this.child,
  });

  final ModalRoute<dynamic>? route;
  final bool open;
  final VoidCallback onBack;
  final Widget child;

  static ModalRoute<dynamic>? routeOf(BuildContext context) =>
      ModalRoute.of(context) ??
      context.dependOnInheritedWidgetOfExactType<_PopupRoute>()?.route;

  @override
  State<PopupBackScope> createState() => _PopupBackState();
}

class _PopupRoute extends InheritedWidget {
  const _PopupRoute({required this.route, required super.child});
  final ModalRoute<dynamic>? route;

  @override
  bool updateShouldNotify(_PopupRoute old) => route != old.route;
}

class _PopupBackState extends State<PopupBackScope> {
  static final _entries = <ModalRoute<dynamic>, _PopupBackEntry>{};
  ModalRoute<dynamic>? _route, _registered;

  void sync() {
    _route = widget.route ?? PopupBackScope.routeOf(context);
    final next = widget.open ? _route : null;
    if (_registered == next) return;
    remove();
    if (next != null) {
      final entry = _entries.putIfAbsent(next, () {
        final entry = _PopupBackEntry();
        next.registerPopEntry(entry);
        return entry;
      });
      entry.popups.add(this);
      _registered = next;
    }
  }

  void remove() {
    final route = _registered;
    if (route == null) return;
    _registered = null;
    final entry = _entries[route]!;
    entry.popups.remove(this);
    if (entry.popups.isEmpty) {
      route.unregisterPopEntry(entry);
      _entries.remove(route);
      entry.canPopNotifier.dispose();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(PopupBackScope old) {
    super.didUpdateWidget(old);
    sync();
  }

  @override
  void dispose() {
    remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _PopupRoute(route: _route, child: widget.child);
}

class _PopupBackEntry extends PopEntry<dynamic> {
  final popups = <_PopupBackState>[];
  @override
  final ValueNotifier<bool> canPopNotifier = ValueNotifier(false);

  @override
  void onPopInvokedWithResult(bool didPop, dynamic result) {
    if (!didPop) popups.lastOrNull?.widget.onBack();
  }
}
