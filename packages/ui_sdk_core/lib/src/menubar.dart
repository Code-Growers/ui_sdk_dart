import 'controller.dart';
import 'observation.dart';
import 'menu.dart';
import 'popover.dart';

class MenubarEntry {
  const MenubarEntry(
    this.id,
    this.label,
    this.menu, {
    this.disabled = false,
    this.shortcut,
  });
  final String id, label;
  final String? shortcut;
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
    // A menubar with no enabled trigger still keeps one tab stop, on its
    // first trigger.
    _active = _open ?? _enabled.firstOrNull?.id ?? this.entries.firstOrNull?.id;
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
  String? _active, _open, _held;
  String? get held => _held;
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
      _held = null;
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
      _held = null;
      _active = id;
      notifyListeners();
    }
  }

  /// True when the pointed-at disabled trigger should receive focus.
  bool pointAt(String id) {
    if (disabled || (_open == null && _held == null)) return false;
    final entry = entries.where((e) => e.id == id).firstOrNull;
    if (entry == null) return false;
    if (!entry.disabled) {
      entry.menu.setOpen(true, reason: MenuReason.triggerHover);
      return false;
    }
    final current = entries.where((e) => e.id == _open).firstOrNull;
    final previous = _held;
    _held = entry.id;
    if (current != null) {
      current.menu.setOpen(false);
      if (current.menu.open) {
        _held = previous;
        return false;
      }
    }
    _active = entry.id;
    notifyListeners();
    return true;
  }

  /// Escape or moving focus away ends pointer switching on a disabled trigger.
  void releasePointer(String id) {
    if (_held == id) _held = null;
  }

  void move(int delta) {
    final enabled = _enabled.toList();
    if (enabled.isEmpty) return;
    // A menu that closes gives focus back to its trigger, which activates it
    // while the next menu is already open.
    final from = _open ?? _active;
    var index = enabled.indexWhere((e) => e.id == from);
    if (index < 0 && from != null) {
      final current = entries.indexWhere((e) => e.id == from);
      index = entries.take(current).where((e) => !e.disabled).length;
      if (delta > 0) index--;
    }
    final i = index + delta;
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

/// Delays a trigger switch while the pointer is heading into the open menu.
class MenubarPointer {
  MenubarPointer(this.controller) {
    controller.addListener(_changed);
  }
  final MenubarController controller;
  final _bridge = PopupHoverBridge();
  String? _source, _pointed;
  void Function()? _switch;
  bool get crossing => _bridge.active;

  void _changed() {
    if (_source != controller.open) stop();
  }

  void leave(String id, PointerPosition position) {
    if (_pointed == id) {
      _pointed = null;
      _switch = null;
    }
    if (controller.open != id) return;
    _source = id;
    _bridge.start(position);
  }

  void point(
    String id,
    PointerPosition position,
    AnchorBox? panel,
    void Function() activate,
  ) {
    _pointed = id;
    if (controller.open == id) {
      stop();
      return;
    }
    _switch = activate;
    if (panel != null &&
        _bridge.move(
          position,
          panel,
          horizontal: controller.vertical,
          onRest: _rest,
        )) {
      return;
    }
    _rest();
  }

  void _rest() {
    final activate = _switch;
    stop();
    activate?.call();
  }

  void stop() {
    _bridge.stop();
    _source = _pointed = null;
    _switch = null;
  }

  void dispose() {
    stop();
    controller.removeListener(_changed);
  }
}
