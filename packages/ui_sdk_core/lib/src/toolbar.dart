import 'controller.dart';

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
  }) : children = List.unmodifiable(children);
  final String label;
  final List<ToolbarPart> children;
  final bool disabled;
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
  }) : multiline = false,
       pressed = null,
       changes = null,
       kind = ToolbarKind.link,
       disabled = false,
       focusableWhenDisabled = true,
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
    final next = List<ToolbarPart>.unmodifiable(parts);
    final items = <String, ToolbarItem>{}, text = <String, String>{};
    final unavailable = <String>{}, sources = <ControllerNotifications>{};
    void index(Iterable<ToolbarPart> children, bool inherited) {
      for (final part in children) {
        if (part is ToolbarGroup)
          index(part.children, inherited || part.disabled);
        if (part is! ToolbarItem) continue;
        final id = part.value;
        if (id.isEmpty || items.containsKey(id)) {
          throw ArgumentError('Toolbar values must be unique and nonempty.');
        }
        items[id] = part;
        if (part.changes case final source?) sources.add(source);
        if (inherited || part.disabled) unavailable.add(id);
        if (part.kind == ToolbarKind.input)
          text[id] = _text[id] ?? part.initial;
      }
    }

    index(next, disabled);
    if (hasListeners) {
      for (final source in _sources.difference(sources)) {
        source.removeListener(notifyListeners);
      }
      for (final source in sources.difference(_sources)) {
        source.addListener(notifyListeners);
      }
    }
    _parts = next;
    _items = items;
    _text = text;
    _disabled = unavailable;
    _sources = sources;
    if (_active == null || !focusable(_active!) || !_hasFocused) {
      _active =
          items.keys.where((id) => !isDisabled(id)).firstOrNull ??
          _stops.firstOrNull;
    }
    notifyListeners();
  }

  Set<ControllerNotifications> _sources = {};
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
  bool input(String id, String next) {
    if (!_text.containsKey(id) || isDisabled(id) || text(id) == next)
      return false;
    _text[id] = next;
    _items[id]!.onInput?.call(next);
    notifyListeners();
    return true;
  }

  bool activate(String id) {
    final item = _items[id];
    if (item == null || item.kind == ToolbarKind.input || isDisabled(id))
      return false;
    item.onActivate?.call();
    return true;
  }

  void didFocus(String id) {
    if (!focusable(id)) return;
    _hasFocused = true;
    if (active != id) {
      _active = id;
      notifyListeners();
    }
  }

  int _focusRequest = 0;
  int get focusRequest => _focusRequest;
  bool? _caretAtEnd;
  bool? get caretAtEnd => _caretAtEnd;
  void _focus(String id, bool? atEnd) {
    _hasFocused = true;
    _active = id;
    _caretAtEnd = atEnd;
    _focusRequest++;
    notifyListeners();
  }

  void focus([String? id]) {
    final target = id ?? active;
    if (target != null && focusable(target)) _focus(target, null);
  }

  bool key(
    String from,
    String key, {
    bool rtl = false,
    bool modified = false,
    ToolbarSelection? selection,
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
            (backward ? selection.start > 0 : selection.end < selection.length))
          return false;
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
    final stops = _stops, raw = stops.indexOf(from) + delta;
    final pos = switch (key) {
      'Home' => 0,
      'End' => stops.length - 1,
      _ => loop ? raw % stops.length : raw.clamp(0, stops.length - 1),
    };
    if (stops[pos] != from) _focus(stops[pos], delta > 0);
    return true;
  }
}
