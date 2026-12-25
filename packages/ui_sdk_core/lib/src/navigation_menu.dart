import 'dart:async';
import 'controller.dart';
import 'change_request.dart';
import 'observation.dart';

class NavigationLink {
  const NavigationLink(
    this.id,
    this.label,
    this.href, {
    this.current = false,
    this.closeOnSelect,
  });
  final String id, label, href;
  final bool current;
  final bool? closeOnSelect;
}

class NavigationItem {
  const NavigationItem(
    this.id,
    this.label, {
    this.links = const [],
    this.href,
    this.submenu,
    this.disabled = false,
    this.current = false,
  });
  final String id, label;
  final String? href;
  final NavigationMenuController? submenu;
  final bool disabled, current;
  final List<NavigationLink> links;
}

enum NavigationReason {
  hover,
  press,
  escape,
  outside,
  focusOut,
  anchorHidden,
  findInPage,
  link,
  imperative,
}

class NavigationMenuController with ControllerNotifications {
  NavigationMenuController(
    List<NavigationItem> items, {
    String? initial,
    this.vertical = false,
    this.controlled = false,
    this.openOnHover = true,
    this.closeOnSelect = true,
    this.delay = const Duration(milliseconds: 50),
    this.closeDelay = const Duration(milliseconds: 50),
    this.onChange,
  }) : _items = List.unmodifiable(items) {
    _checkIds(items);
    if (initial != null && !_panel(initial)) throw ArgumentError.value(initial);
    for (final item in items) {
      if (item.submenu case final child?) {
        if (child._parent != null || item.href != null) {
          throw ArgumentError('A submenu requires its own disclosure item');
        }
      }
    }
    for (final item in items) {
      item.submenu?._parent = this;
    }
    _value = initial;
  }
  List<NavigationItem> _items;
  List<NavigationItem> get items => _items;

  static void _checkIds(Iterable<NavigationItem> items) {
    final ids = <String>{};
    for (final i in items) {
      for (final id in [i.id, ...i.links.map((l) => l.id)]) {
        if (id.isEmpty || !ids.add(id)) {
          throw ArgumentError('Expected unique navigation ids');
        }
      }
    }
  }

  /// Replaces the items, as an owner does when one becomes disabled. A pending
  /// hover opening still checks the item when its delay ends, and an open
  /// panel whose item can't open any more closes.
  void replaceItems(Iterable<NavigationItem> next) {
    final list = List<NavigationItem>.unmodifiable(next);
    _checkIds(list);
    for (final item in list) {
      if (item.submenu case final child?) {
        if (child._parent != null && child._parent != this ||
            item.href != null) {
          throw ArgumentError('A submenu requires its own disclosure item');
        }
      }
    }
    _items = list;
    for (final item in list) {
      item.submenu?._parent = this;
    }
    if (_value case final open? when !_panel(open)) _value = null;
    notifyListeners();
  }

  final bool vertical, controlled, openOnHover, closeOnSelect;
  final Duration delay, closeDelay;
  final void Function(ValueChange<String?, NavigationReason>)? onChange;
  NavigationMenuController? _parent;
  String? _value, previous, focusTarget;

  /// The item an arrow key asked to enter while its open awaited a
  /// controlled value; focus moves into its panel once that value arrives.
  String? _entering;
  String? get value => _value;
  int focusRequest = 0;
  Timer? _timer;
  NavigationItem? item(String? id) =>
      items.where((i) => i.id == id).firstOrNull;
  bool _panel(String id) {
    final i = item(id);
    return i != null && !i.disabled && i.href == null;
  }

  final _request = ChangeRequest();
  late final _latest = LatestValue<String?>(() => _value);
  void sync(String? id) => _request.sync(() {
    _latest.clear();
    if (id == _value || id != null && !_panel(id)) return;
    previous = _value;
    _value = id;
    item(previous)?.submenu?.setValue(null);
    final entering = _entering;
    _entering = null;
    if (id != null && id == entering) {
      _enter(id);
    } else {
      notifyListeners();
    }
  });

  void _enter(String id) {
    final opened = item(id)!;
    if (opened.links.isNotEmpty) {
      focus(opened.links.first.id);
    } else {
      opened.submenu?.focus();
      notifyListeners();
    }
  }

  String? motion(String id) {
    if (previous == null || value == null) return null;
    final forward =
        items.indexWhere((i) => i.id == value) >
        items.indexWhere((i) => i.id == previous);
    if (id == value) return forward ? 'from-end' : 'from-start';
    if (id == previous) return forward ? 'to-start' : 'to-end';
    return null;
  }

  bool setValue(
    String? id, {
    NavigationReason reason = NavigationReason.imperative,
  }) {
    cancelHover();
    _entering = null;
    if (id == _latest.value || id != null && !_panel(id)) return false;
    return _request.run(
      () {
        final change = ValueChange(id, reason);
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlled) {
          _latest.ask(id);
        } else {
          sync(id);
        }
      },
    );
  }

  void focus([String? id]) {
    _entering = null;
    id ??= value ?? items.where((i) => !i.disabled).firstOrNull?.id;
    if (id == null) return;
    focusTarget = id;
    focusRequest++;
    notifyListeners();
  }

  void toggle(String id) =>
      setValue(_latest.value == id ? null : id, reason: NavigationReason.press);
  void selectLink(NavigationLink? link, {bool modified = false}) {
    if (modified || !(link?.closeOnSelect ?? closeOnSelect)) return;
    for (
      NavigationMenuController? menu = this;
      menu != null;
      menu = menu._parent
    ) {
      if (menu._latest.value != null &&
          !menu.setValue(null, reason: NavigationReason.link)) {
        break;
      }
    }
  }

  void cancelHover() => _timer?.cancel();
  void hover(String id) {
    cancelHover();
    if (!openOnHover || !_panel(id)) return;
    if (_latest.value != null) {
      setValue(id, reason: NavigationReason.hover);
      return;
    }
    _timer = Timer(delay, () => setValue(id, reason: NavigationReason.hover));
  }

  void leave() {
    cancelHover();
    if (openOnHover && _latest.value != null) {
      _timer = Timer(
        closeDelay,
        () => setValue(null, reason: NavigationReason.hover),
      );
    }
  }

  /// Handles [key] pressed on the item or link [id]. Arrows step over
  /// top-level items for which [hidden] is true, like ones the page hides.
  bool key(
    String id,
    String key, {
    bool rtl = false,
    bool Function(String id)? hidden,
  }) {
    final end = rtl ? 'ArrowLeft' : 'ArrowRight',
        start = rtl ? 'ArrowRight' : 'ArrowLeft',
        top = item(id) != null;
    if (key == 'Escape') {
      final old = _latest.value;
      if (old == null || !setValue(null, reason: NavigationReason.escape)) {
        return false;
      }
      focus(old);
      return true;
    }
    if (top && key == (vertical ? end : 'ArrowDown') && _panel(id)) {
      if (_latest.value != id &&
          !setValue(id, reason: NavigationReason.press)) {
        return false;
      }
      if (value == id) {
        final opened = item(id)!;
        if (opened.links.isNotEmpty) {
          focus(opened.links.first.id);
        } else {
          opened.submenu?.focus();
        }
      } else {
        _entering = id;
      }
      return true;
    }
    final ids = top
        ? items
              .where(
                (i) =>
                    !i.disabled &&
                    (i.id == id || !(hidden?.call(i.id) ?? false)),
              )
              .map((i) => i.id)
              .toList()
        : item(value)?.links.map((l) => l.id).toList() ?? [];
    final at = ids.indexOf(id);
    if (at < 0) return false;
    int next;
    if (key == 'Home') {
      next = 0;
    } else if (key == 'End') {
      next = ids.length - 1;
    } else if (key == (top && vertical ? 'ArrowDown' : end) ||
        !top && key == 'ArrowDown') {
      next = at + 1;
    } else if (key == (top && vertical ? 'ArrowUp' : start) ||
        !top && key == 'ArrowUp') {
      next = at - 1;
    } else {
      return false;
    }
    focus(ids[next.clamp(0, ids.length - 1)]);
    return true;
  }

  void bindObservation(
    ValueObservationBinding<String?> binding,
    ObservationRegistry? registry, {
    required String label,
    List<String> Function()? resolveSections,
    Iterable<AgentItem> Function()? choices,
  }) {
    Iterable<AgentItem> panels() =>
        choices?.call() ??
        [
          for (final item in items)
            if (item.href == null)
              AgentItem(item.id, item.label, disabled: item.disabled),
        ];
    binding.bind(
      registry,
      this,
      component: 'navigation-menu',
      key: 'value',
      items: panels,
      read: () => value,
      label: label,
      resolveSections: resolveSections,
      action: 'setValue',
      normalizeValue: (input) {
        if (input == null) return null;
        final panel = input is String
            ? AgentItem.resolve(panels(), input)
            : null;
        if (panel == null ||
            panel.disabled ||
            (input is String && panel.value != input && item(input) != null)) {
          throw const FormatException(
            'Expected an available navigation panel.',
          );
        }
        return panel.value;
      },
      write: setValue,
      locked: () => false,
      // Closing takes out the open panel, like setValue(null).
      stepItems: (step) => step.action == 'close' ? [?value] : const [],
      extraActions: () => {
        'close': agentCommand(() => value, () => setValue(null)),
      },
    );
  }

  void dispose() {
    cancelHover();
    for (final item in items) {
      if (item.submenu?._parent == this) item.submenu?._parent = null;
    }
  }
}
