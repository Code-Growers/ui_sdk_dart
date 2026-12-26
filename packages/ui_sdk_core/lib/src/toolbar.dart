import 'dart:async';

import 'controller.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

part 'toolbar_primitive.dart';

sealed class ToolbarPart {
  const ToolbarPart();
}

class ToolbarSeparator extends ToolbarPart {
  const ToolbarSeparator();
}

class ToolbarGroup extends ToolbarPart {
  ToolbarGroup(
    this.label,
    Iterable<ToolbarPart> children, {
    this.disabled = false,
    this.secret = false,
  }) : children = List.unmodifiable(children);
  final String label;
  final List<ToolbarPart> children;
  final bool disabled;

  /// Keeps what the group holds from agents, like which toggle is pressed.
  final bool secret;
}

enum ToolbarKind { button, link, input }

class ToolbarItem extends ToolbarPart {
  const ToolbarItem.button(
    this.value,
    this.label, {
    this.disabled = false,
    this.focusableWhenDisabled = true,
    this.onActivate,
    this.pressed,
    this.changes,
  }) : multiline = false,
       kind = ToolbarKind.button,
       href = null,
       initial = '',
       onInput = null;
  const ToolbarItem.link(
    this.value,
    this.label, {
    required String this.href,
    this.onActivate,
    this.disabled = false,
    this.focusableWhenDisabled = true,
  }) : multiline = false,
       pressed = null,
       changes = null,
       kind = ToolbarKind.link,
       initial = '',
       onInput = null;
  const ToolbarItem.input(
    this.value,
    this.label, {
    this.disabled = false,
    this.focusableWhenDisabled = true,
    this.initial = '',
    this.onInput,
    this.multiline = false,
  }) : pressed = null,
       changes = null,
       kind = ToolbarKind.input,
       href = null,
       onActivate = null;
  final bool multiline;
  final bool Function()? pressed;
  final ControllerNotifications? changes;
  final String value, label, initial;
  final ToolbarKind kind;
  final String? href;
  final bool disabled, focusableWhenDisabled;
  final void Function()? onActivate;
  final void Function(String)? onInput;

  bool _sameAppearance(ToolbarItem other) =>
      value == other.value &&
      kind == other.kind &&
      label == other.label &&
      disabled == other.disabled &&
      focusableWhenDisabled == other.focusableWhenDisabled &&
      multiline == other.multiline &&
      href == other.href &&
      (identical(pressed, other.pressed) ||
          pressed?.call() == other.pressed?.call());
}

typedef ToolbarSelection = ({int start, int end, int length});

class ToolbarController with ControllerNotifications {
  ToolbarController(
    Iterable<ToolbarPart> parts, {
    this.vertical = false,
    this.loop = true,
    this.disabled = false,
  }) {
    replaceParts(parts);
  }

  /// Replace the toolbar in render order. Surviving fields keep their edits.
  void replaceParts(Iterable<ToolbarPart> parts) {
    _indexParts(List<ToolbarPart>.unmodifiable(parts), _layouts);
  }

  final _layouts = <ToolbarComposition, List<ToolbarItem>>{};

  void _indexParts(
    List<ToolbarPart> next,
    Map<ToolbarComposition, List<ToolbarItem>> layouts, {
    bool notify = true,
  }) {
    final items = <String, ToolbarItem>{}, text = <String, String>{};
    final unavailable = <String>{}, sources = <ControllerNotifications>{};
    void index(
      Iterable<ToolbarPart> children,
      bool inherited, [
      Set<String> groupDisabled = const {},
    ]) {
      for (final part in children) {
        if (part is ToolbarGroup) {
          index(part.children, inherited || part.disabled, groupDisabled);
        }
        if (part is! ToolbarItem) continue;
        final id = part.value;
        if (id.isEmpty || items.containsKey(id)) {
          throw ArgumentError('Toolbar values must be unique and nonempty.');
        }
        items[id] = part;
        if (part.changes case final source?) sources.add(source);
        if (inherited || part.disabled || groupDisabled.contains(id)) {
          unavailable.add(id);
        }
        if (part.kind == ToolbarKind.input) {
          text[id] = _text[id] ?? part.initial;
        }
      }
    }

    index(next, disabled);
    // A controller may drive multiple views. Shared values describe the same
    // control, while each view supplies its own traversal order to key().
    for (final MapEntry(key: layout, value: members) in layouts.entries) {
      index(
        members.where((item) => !items.containsKey(item.value)),
        disabled,
        layout._groupDisabled,
      );
    }
    if (hasListeners) {
      for (final source in _sources.difference(sources)) {
        source.removeListener(notifyListeners);
      }
      for (final source in sources.difference(_sources)) {
        source.addListener(notifyListeners);
      }
    }
    if (!identical(_layouts, layouts)) {
      _layouts
        ..clear()
        ..addAll(layouts);
    }
    _parts = next;
    _items = items;
    _text = text;
    _disabled = unavailable;
    for (final source in _sources.difference(sources)) {
      _holders[source]?.remove(this);
    }
    for (final source in sources) {
      (_holders[source] ??= {}).add(this);
    }
    _sources = sources;
    if (_active == null || !focusable(_active!) || !_hasFocused) {
      _active =
          items.keys.where((id) => !isDisabled(id)).firstOrNull ??
          _stops.firstOrNull;
    }
    if (notify) notifyListeners();
  }

  Set<ControllerNotifications> _sources = {};

  final _mounts = <Object, bool Function()>{};

  /// A mounted toolbar tells whether it's disabled from outside this
  /// controller, like by a fieldset around it, until it calls what this returns.
  void Function() bindFormDisabled(bool Function() read) {
    final mount = Object();
    _mounts[mount] = read;
    return () => _mounts.remove(mount);
  }

  static final _holders = Expando<Set<ToolbarController>>('toolbars');

  /// Whether [source], like a toggle group whose toggles a toolbar lays out,
  /// can't be used there: each part that holds it is disabled, on its own, by
  /// its group or with the whole toolbar. Only mounted toolbars count. While
  /// none is, one that is disabled is enough.
  static bool disables(ControllerNotifications source) {
    final holders = _holders[source];
    if (holders == null) return false;
    bool locks(ToolbarController toolbar) =>
        toolbar.disabled ||
        toolbar._mounts.isNotEmpty &&
            toolbar._mounts.values.every((read) => read()) ||
        toolbar._items.values
            .where((item) => item.changes == source)
            .every((item) => toolbar.isDisabled(item.value));
    final mounted = holders.where((toolbar) => toolbar._mounts.isNotEmpty);
    return mounted.isEmpty ? holders.any(locks) : mounted.every(locks);
  }

  @override
  void addListener(void Function() listener) {
    if (!hasListeners) {
      for (final source in _sources) {
        source.addListener(notifyListeners);
      }
    }
    super.addListener(listener);
  }

  @override
  void removeListener(void Function() listener) {
    final wasListening = hasListeners;
    super.removeListener(listener);
    if (wasListening && !hasListeners) {
      for (final source in _sources) {
        source.removeListener(notifyListeners);
      }
    }
  }

  List<ToolbarPart> _parts = const [];
  List<ToolbarPart> get parts => _parts;
  final bool vertical, loop, disabled;
  Map<String, ToolbarItem> _items = {};
  Map<String, String> _text = {};
  Set<String> _disabled = {};
  bool _hasFocused = false;
  String? _active;
  String? get active => _active;
  bool isDisabled(String id) => _disabled.contains(id);
  bool focusable(String id) =>
      _items.containsKey(id) &&
      (!isDisabled(id) || _items[id]!.focusableWhenDisabled);
  List<String> get _stops => _items.keys.where(focusable).toList();
  Iterable<ToolbarItem> get items => _items.values;
  String text(String id) => _text[id]!;
  String? fieldText(String id) => _text[id];
  bool input(String id, String next) {
    if (!_text.containsKey(id) || isDisabled(id) || text(id) == next) {
      return false;
    }
    _text[id] = next;
    _items[id]!.onInput?.call(next);
    notifyListeners();
    return true;
  }

  bool activate(String id) {
    final item = _items[id];
    if (item == null || item.kind == ToolbarKind.input || isDisabled(id)) {
      return false;
    }
    item.onActivate?.call();
    return true;
  }

  void didFocus(String id, {ToolbarComposition? layout}) {
    if (!focusable(id)) return;
    _focusLayout = layout;
    _hasFocused = true;
    if (active != id) {
      _active = id;
      notifyListeners();
    }
  }

  ToolbarComposition? _focusLayout;
  bool ownsFocusRequest(ToolbarComposition? layout) =>
      identical(_focusLayout, layout);
  int _focusRequest = 0;
  int get focusRequest => _focusRequest;
  bool? _caretAtEnd;
  bool? get caretAtEnd => _caretAtEnd;
  void _focus(String id, bool? atEnd, ToolbarComposition? layout) {
    _focusLayout = layout;
    _hasFocused = true;
    _active = id;
    _caretAtEnd = atEnd;
    _focusRequest++;
    notifyListeners();
  }

  void focus([String? id]) {
    final target = id ?? active;
    if (target == null || !focusable(target)) return;
    final owner = _focusLayout;
    final layout = owner != null && owner.order.contains(target)
        ? owner
        : _layouts.keys
              .where((view) => view.order.contains(target))
              .firstOrNull;
    _focus(target, null, layout);
  }

  bool key(
    String from,
    String key, {
    bool rtl = false,
    bool modified = false,
    ToolbarSelection? selection,
    ToolbarComposition? layout,
    Iterable<String>? renderedOrder,
  }) {
    if (modified || !focusable(from)) return false;
    if (selection != null) {
      if (key == 'Home' || key == 'End') return false;
      if (_items[from]?.multiline == true &&
          (key == 'ArrowUp' || key == 'ArrowDown')) {
        return false;
      }
      if (key == 'ArrowLeft' || key == 'ArrowRight') {
        final backward = key == (rtl ? 'ArrowRight' : 'ArrowLeft');
        if (selection.start != selection.end ||
            (backward
                ? selection.start > 0
                : selection.end < selection.length)) {
          return false;
        }
      }
    }
    final delta = switch (key) {
      'Home' => -1,
      'End' => 1,
      'ArrowDown' when vertical => 1,
      'ArrowUp' when vertical => -1,
      'ArrowRight' when !vertical => rtl ? -1 : 1,
      'ArrowLeft' when !vertical => rtl ? 1 : -1,
      _ => 0,
    };
    if (delta == 0) return false;
    final order = renderedOrder ?? layout?.order;
    final stops = order?.where(focusable).toList() ?? _stops;
    final index = stops.indexOf(from);
    if (index < 0) return false;
    final raw = index + delta;
    final pos = switch (key) {
      'Home' => 0,
      'End' => stops.length - 1,
      _ => loop ? raw % stops.length : raw.clamp(0, stops.length - 1),
    };
    if (stops[pos] != from) _focus(stops[pos], delta > 0, layout);
    return true;
  }
}

/// Reconciles a composed toolbar's mounted members in traversal order.
class ToolbarComposition {
  ToolbarComposition(this.controller);
  final ToolbarController controller;
  List<ToolbarItem> get _members => controller._layouts[this] ?? const [];
  Set<String> _ids = {}, _groupDisabled = {};
  Iterable<String> get order => _ids;

  String? get tabStop {
    final active = controller.active;
    if (_ids.contains(active) && controller.focusable(active!)) return active;
    return order.where((id) => !controller.isDisabled(id)).firstOrNull ??
        order.where(controller.focusable).firstOrNull;
  }

  /// [groupDisabled] lists members inside a disabled toolbar group. They stay
  /// focusable when their item allows it, but cannot be activated or edited.
  void sync(List<ToolbarItem> members, {Set<String> groupDisabled = const {}}) {
    final current = _members;
    final groups = {
      for (final item in members)
        if (groupDisabled.contains(item.value)) item.value,
    };
    final sameGroups =
        groups.length == _groupDisabled.length &&
        _groupDisabled.containsAll(groups);
    if (sameGroups &&
        current.length == members.length &&
        members.indexed.every(
          (entry) => identical(current[entry.$1], entry.$2),
        )) {
      return;
    }
    final ids = members.map((item) => item.value).toSet();
    if (ids.contains('') || ids.length != members.length) {
      throw ArgumentError(
        'Toolbar values must be unique and nonempty within a layout.',
      );
    }
    _ids = Set.unmodifiable(ids);
    _groupDisabled = Set.unmodifiable(groups);
    // Rebuilding a member may supply a fresh callback. Keep it current without
    // triggering another rebuild when its appearance and order are unchanged.
    final changed =
        !sameGroups ||
        current.length != members.length ||
        members.indexed.any(
          (entry) => !entry.$2._sameAppearance(current[entry.$1]),
        );
    controller._indexParts(controller.parts, {
      ...controller._layouts,
      this: List.unmodifiable(members),
    }, notify: changed);
  }

  void dispose() {
    _ids = {};
    if (controller._focusLayout == this) controller._focusLayout = null;
    if (!controller._layouts.containsKey(this)) return;
    controller._indexParts(
      controller.parts,
      {...controller._layouts}..remove(this),
    );
  }
}
