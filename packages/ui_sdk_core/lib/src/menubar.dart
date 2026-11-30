import 'controller.dart';
import 'observation.dart';
import 'menu.dart';

class MenubarEntry {
  const MenubarEntry(this.id, this.label, this.menu, {this.disabled = false});
  final String id, label;
  final SdkMenuController menu;
  final bool disabled;
}

class MenubarController with ControllerNotifications {
  MenubarController(
    List<MenubarEntry> entries, {
    this.vertical = false,
    this.loop = true,
    this.disabled = false,
    this.modality = MenuModality.pointer,
  }) : entries = List.unmodifiable(entries) {
    final ids = <String>{}, menus = <SdkMenuController>{};
    final opened = this.entries.where((entry) => entry.menu.open).toList();
    if (opened.length > 1 ||
        opened.any((entry) => disabled || entry.disabled)) {
      throw ArgumentError('A menubar can start with one enabled open menu');
    }
    for (final entry in this.entries) {
      if (!ids.add(entry.id) || !menus.add(entry.menu)) {
        throw ArgumentError('Menubar entries require distinct ids and menus');
      }
    }
    _open = opened.firstOrNull?.id;
    _active = _open ?? _enabled.firstOrNull?.id;
    for (final entry in this.entries) {
      void listener() => _changed(entry);
      entry.menu.addListener(listener);
      final release = entry.menu.guardOpening(() => _canOpen(entry));
      _detach.add(() {
        entry.menu.removeListener(listener);
        release();
      });
    }
  }
  final List<MenubarEntry> entries;
  final bool vertical, loop, disabled;
  final MenuModality modality;
  final _detach = <void Function()>[];
  String? _active, _open;
  String? get active => _active;
  String? get open => _open;
  Iterable<MenubarEntry> get _enabled =>
      entries.where((e) => !disabled && !e.disabled);

  bool _switching = false;
  bool _canOpen(MenubarEntry next) {
    if (_switching || disabled || next.disabled) return false;
    final previous = entries
        .where((entry) => entry.id == _open)
        .firstOrNull
        ?.menu;
    if (previous == null || previous == next.menu) return true;
    _switching = true;
    try {
      previous.setOpen(false);
      return !previous.open;
    } finally {
      _switching = false;
    }
  }

  void _changed(MenubarEntry entry) {
    if (entry.menu.open && _open != entry.id) {
      _active = _open = entry.id;
    } else if (!entry.menu.open && _open == entry.id) {
      _open = null;
    } else {
      return;
    }
    notifyListeners();
  }

  void activate(String id, {bool openMenu = false, bool last = false}) {
    final next = _enabled.where((e) => e.id == id).firstOrNull;
    if (next == null) return;
    if (openMenu) {
      next.menu.setOpen(true, reason: MenuReason.trigger, last: last);
    } else if (_active != id) {
      _active = id;
      notifyListeners();
    }
  }

  void move(int delta) {
    final enabled = _enabled.toList();
    if (enabled.isEmpty) return;
    final i = enabled.indexWhere((e) => e.id == _active) + delta;
    activate(
      enabled[loop ? i % enabled.length : i.clamp(0, enabled.length - 1)].id,
      openMenu: open != null,
    );
  }

  void edge(bool last) {
    final entry = last ? _enabled.lastOrNull : _enabled.firstOrNull;
    if (entry != null) activate(entry.id, openMenu: open != null);
  }

  void bindObservation(
    ValueObservationBinding<String?> binding,
    ObservationRegistry? registry, {
    required String label,
  }) {
    binding.bind(
      registry,
      this,
      component: 'menubar',
      key: 'open',
      read: () => open,
      label: label,
      write: (_) => false,
      locked: () => disabled,
      extraActions: () => {
        'close': agentCommand(() => open, () {
          final entry = entries.where((e) => e.id == open).firstOrNull;
          return entry?.menu.setOpen(false) ?? false;
        }),
      },
    );
  }

  void dispose() {
    for (final detach in _detach) {
      detach();
    }
    _detach.clear();
  }
}
