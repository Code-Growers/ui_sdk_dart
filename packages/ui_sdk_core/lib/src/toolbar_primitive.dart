part of 'toolbar.dart';

enum ToolbarOrientation { horizontal, vertical }

class SdkToolbarOptions {
  /// Renders [controller]'s orientation, looping and disabled state.
  const SdkToolbarOptions({
    required ToolbarController this.controller,
    this.disabled = false,
  }) : orientation = null,
       loop = null;

  /// Creates a toolbar for each mount from these settings.
  const SdkToolbarOptions.declarative({
    ToolbarOrientation this.orientation = ToolbarOrientation.horizontal,
    bool this.loop = true,
    this.disabled = false,
  }) : controller = null;

  final ToolbarController? controller;
  final ToolbarOrientation? orientation;
  final bool? loop;
  final bool disabled;
}

/// A mounted button, link or input part. Rebuilding the part updates it.
class _ToolbarPartItem {
  _ToolbarPartItem(this.kind, this._props);
  final ToolbarKind kind;
  Map<String, Object?> _props;
  Map<String, Object?> get props => _props;
  ToolbarItem? _item;

  /// Returns whether the change affects the toolbar's traversal.
  bool update(Map<String, Object?> next) {
    final changed =
        next['disabled'] != _props['disabled'] ||
        next['focusableWhenDisabled'] != _props['focusableWhenDisabled'] ||
        next['groupDisabled'] != _props['groupDisabled'];
    _props = next;
    if (changed) _item = null;
    return changed;
  }

  String get id => props['id'] as String;
  bool get disabled => kind != ToolbarKind.link && props['disabled'] == true;
  bool get focusableWhenDisabled =>
      kind == ToolbarKind.link || props['focusableWhenDisabled'] != false;
  bool get groupDisabled => props['groupDisabled'] == true;
  // The same instance lets an unchanged composition skip its update.
  ToolbarItem get item => _item ??= switch (kind) {
    ToolbarKind.button => ToolbarItem.button(
      id,
      id,
      disabled: disabled,
      focusableWhenDisabled: focusableWhenDisabled,
    ),
    ToolbarKind.link => ToolbarItem.link(id, id, href: ''),
    ToolbarKind.input => ToolbarItem.input(
      id,
      id,
      disabled: disabled,
      focusableWhenDisabled: focusableWhenDisabled,
    ),
  };
}

typedef ToolbarRootState = ({ToolbarOrientation orientation, bool disabled});

/// One button, link or input. Call [didFocus] when the element receives
/// focus and [navigate] for each unmodified key press.
typedef ToolbarItemState = ({
  bool tabStop,
  bool disabled,
  bool focusable,
  ToolbarOrientation orientation,
  void Function() didFocus,
  bool Function(
    String key, {
    bool rtl,
    bool modified,
    ToolbarSelection? selection,
  })
  navigate,
});
typedef ToolbarGroupState = ({bool disabled, ToolbarOrientation orientation});

/// A separator lies across the toolbar, so its orientation is perpendicular.
typedef ToolbarSeparatorState = ({ToolbarOrientation orientation});
typedef ToolbarParts = ({
  PrimitiveSlot<void, ToolbarRootState> root,
  PrimitiveSlot<String, ToolbarItemState> button,
  PrimitiveSlot<String, ToolbarItemState> link,
  PrimitiveSlot<String, ToolbarItemState> input,
  PrimitiveSlot<bool, ToolbarGroupState> group,
  PrimitiveSlot<void, ToolbarSeparatorState> separator,
});

class _DeclaredToolbar extends ToolbarController {
  _DeclaredToolbar(this.api) : super(const []);
  final ToolbarApi api;
  SdkToolbarOptions get _options => api._context.options;
  @override
  bool get vertical => _options.orientation == ToolbarOrientation.vertical;
  @override
  bool get loop => _options.loop ?? true;
  @override
  bool get disabled => _options.disabled;
}

class ToolbarApi {
  ToolbarApi._(this._context) {
    SdkToolbarOptions? previous;
    var request = 0;
    void changed() {
      if (request != controller.focusRequest) {
        request = controller.focusRequest;
        final active = controller.active;
        if (active != null && controller.ownsFocusRequest(_layout)) {
          final joined = _joined[active];
          joined != null ? joined() : _focus?.call(active);
        }
      }
      if (!_context.setState(controller.active)) _context.notifyListeners();
    }

    late void Function() release;
    void unbind() {
      controller.removeListener(changed);
      release();
      _layout?.dispose();
      _layout = null;
    }

    void bind(SdkToolbarOptions options) {
      final old = previous;
      previous = options;
      if (old != null && identical(old.controller, options.controller)) {
        if (old.disabled != options.disabled ||
            old.orientation != options.orientation ||
            old.loop != options.loop) {
          _context.notifyListeners();
        }
        return;
      }
      if (old != null) unbind();
      _controller = options.controller ?? _DeclaredToolbar(this);
      request = controller.focusRequest;
      controller.addListener(changed);
      release = controller.bindFormDisabled(
        () => _context.options.disabled || _context.formDisabled,
      );
      if (_items.isNotEmpty) _scheduleSync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      unbind();
      _items.clear();
      _joined.clear();
      _order = null;
      _hides = null;
      _focus = null;
    });
  }

  final PrimitiveContext<SdkToolbarOptions, String?> _context;
  late ToolbarController _controller;
  ToolbarController get controller => _controller;
  ToolbarComposition? _layout;
  final _items = <String, _ToolbarPartItem>{};
  final _joined = <String, void Function()>{};
  Iterable<String> Function()? _order;
  bool Function(String id)? _hides;
  void Function(String id)? _focus;

  ToolbarOrientation get orientation => controller.vertical
      ? ToolbarOrientation.vertical
      : ToolbarOrientation.horizontal;
  bool get disabled =>
      _context.options.disabled || controller.disabled || _context.formDisabled;

  Map<String, String> Function()? _readAliases;
  Map<String, String> _aliases = const {};

  /// Maps authored parts to the joined control sharing their rendered element.
  void bindItemAliases(Map<String, String> Function() read) {
    _readAliases = read;
    _scheduleSync();
  }

  /// Tells which mounted parts the page hides, which the arrows skip.
  void bindHidden(bool Function(String id) hides) {
    if (_context.mounted) _hides = hides;
  }

  /// The renderer supplies the mounted parts' ids in rendered order.
  void bindItemOrder(Iterable<String> Function() read) {
    if (_context.mounted) _order = read;
  }

  /// The renderer focuses the mounted part with this id.
  void bindFocusHandler(void Function(String id) focus) {
    if (_context.mounted) _focus = focus;
  }

  /// Updates the inherited state of the rendered root when its fieldset changes.
  void setFormDisabled(bool disabled) => _context.setFormDisabled(disabled);

  PrimitivePartBinding _bind(ToolbarKind kind, Map<String, Object?> props) {
    if (!_context.mounted) throw StateError('The toolbar is disposed.');
    final part = _ToolbarPartItem(kind, props);
    if (part.id.isEmpty || _items.containsKey(part.id)) {
      throw ArgumentError('Toolbar part ids must be unique and nonempty.');
    }
    _items[part.id] = part;
    _scheduleSync();
    return (
      // A part with a new id is bound again, so its id stays fixed here.
      update: (next) {
        if (!_context.mounted || _items[part.id] != part) return;
        if (part.update(next)) _scheduleSync();
      },
      dispose: () {
        if (!_context.mounted || _items[part.id] != part) return;
        _items.remove(part.id);
        _scheduleSync();
      },
    );
  }

  /// Ids of the buttons that other components render through [join].
  Iterable<String> get joinedIds => _joined.keys;

  /// The shared focus state of a joined control.
  ToolbarItemState joinedItem(String id) => _item(id);

  /// Observes toolbar availability and the shared tab stop.
  void Function() watchJoinedItems(void Function() listener) {
    _context.addListener(listener);
    return () => _context.removeListener(listener);
  }

  /// Re-reads the order after a renderer places its joined controls.
  void refreshJoinedOrder() => _scheduleSync();

  /// Gives a stop to a button that another component renders, such as a
  /// toggle. Calling it again updates the button. The renderer includes the
  /// button in [bindItemOrder], and [focus] moves focus to it.
  void join(
    String id, {
    required void Function() focus,
    bool disabled = false,
    bool focusableWhenDisabled = true,
  }) {
    if (!_context.mounted) return;
    final props = {
      'id': id,
      'disabled': disabled,
      'focusableWhenDisabled': focusableWhenDisabled,
    };
    final part = _items[id];
    if (part != null && !_joined.containsKey(id)) {
      throw ArgumentError('Toolbar part ids must be unique and nonempty.');
    }
    _joined[id] = focus;
    if (part == null) {
      if (id.isEmpty) {
        throw ArgumentError('Toolbar part ids must be unique and nonempty.');
      }
      _items[id] = _ToolbarPartItem(ToolbarKind.button, props);
      _scheduleSync();
    } else if (part.update(props)) {
      _scheduleSync();
    }
  }

  /// Removes a button added through [join].
  void leave(String id) {
    if (!_context.mounted || _joined.remove(id) == null) return;
    _items.remove(id);
    _scheduleSync();
  }

  bool _syncPending = false;
  void _scheduleSync() {
    if (_syncPending) return;
    _syncPending = true;
    // Parts register while the renderer builds the toolbar.
    scheduleMicrotask(() {
      _syncPending = false;
      _sync();
    });
  }

  void _sync() {
    if (!_context.mounted) return;
    final aliases = _aliases = _readAliases?.call() ?? const <String, String>{};
    final ordered = <String>{
      for (final id in _order?.call() ?? const <String>[])
        if (_items.containsKey(id)) aliases[id] ?? id,
      for (final id in _items.keys)
        if (!aliases.containsKey(id)) id,
    };
    (_layout ??= ToolbarComposition(controller)).sync(
      [for (final id in ordered) _items[id]!.item],
      groupDisabled: {
        for (final part in _items.values)
          if (part.groupDisabled) part.id,
      },
    );
    // A change in order or availability notifies through the controller.
  }

  String? get _tabStop {
    final layout = _layout;
    if (layout != null && layout.order.isNotEmpty) return layout.tabStop;
    // Before the first sync, as during a server render, parts appear in the
    // order they were built. A later enabled part may still claim the stop,
    // so a disabled part never holds it here.
    return _items.values
        .where((part) => !part.disabled && !part.groupDisabled)
        .firstOrNull
        ?.id;
  }

  ToolbarItemState _item(String id) {
    id = _aliases[id] ?? id;
    final part = _items[id];
    final disabled =
        this.disabled ||
        part == null ||
        part.disabled ||
        part.groupDisabled ||
        controller.isDisabled(id);
    final focusable = !disabled || (part?.focusableWhenDisabled ?? false);
    return (
      // An item that can't take focus can't hold the stop, as when a disabled
      // toolbar leaves no item to focus. It returns when the item can again.
      tabStop: !_context.formDisabled && focusable && _tabStop == id,
      disabled: disabled,
      focusable: focusable,
      orientation: orientation,
      didFocus: () {
        if (!_context.mounted || !_items.containsKey(id)) return;
        _sync();
        controller.didFocus(id, layout: _layout);
      },
      navigate: (key, {rtl = false, modified = false, selection}) {
        if (!_context.mounted || !_items.containsKey(id)) return false;
        _sync();
        final hides = _hides;
        return controller.key(
          id,
          key,
          layout: _layout,
          renderedOrder: hides == null
              ? null
              : [
                  for (final item in _layout?.order ?? const <String>[])
                    if (item == id || !hides(item)) item,
                ],
          rtl: rtl,
          modified: modified,
          selection: selection,
        );
      },
    );
  }

  /// Moves focus to [id], or to the current tab stop.
  void focus([String? id]) {
    if (!_context.mounted) return;
    _sync();
    final target = id == null ? _tabStop : _aliases[id] ?? id;
    if (target != null && _items.containsKey(target)) controller.focus(target);
  }
}

final toolbarPrimitive =
    PrimitiveDefinition<SdkToolbarOptions, String?, ToolbarApi, ToolbarParts>(
      name: 'toolbar',
      schema: primitiveSchemas['toolbar']!,
      initial: (options) => options.controller?.active,
      api: ToolbarApi._,
      bindings: (api) => {
        'button': (props) => api._bind(ToolbarKind.button, props),
        'link': (props) => api._bind(ToolbarKind.link, props),
        'input': (props) => api._bind(ToolbarKind.input, props),
      },
      parts: (context, api) => (
        root: PrimitiveSlot<void, ToolbarRootState>(
          (_) => (orientation: api.orientation, disabled: api.disabled),
        ),
        button: PrimitiveSlot<String, ToolbarItemState>(api._item),
        link: PrimitiveSlot<String, ToolbarItemState>(api._item),
        input: PrimitiveSlot<String, ToolbarItemState>(api._item),
        group: PrimitiveSlot<bool, ToolbarGroupState>(
          (disabled) => (
            disabled: disabled || api.disabled,
            orientation: api.orientation,
          ),
        ),
        separator: PrimitiveSlot<void, ToolbarSeparatorState>(
          (_) => (
            orientation: api.orientation == ToolbarOrientation.horizontal
                ? ToolbarOrientation.vertical
                : ToolbarOrientation.horizontal,
          ),
        ),
      ),
    );
