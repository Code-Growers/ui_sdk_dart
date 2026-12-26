part of 'accordion.dart';

/// Uses the same selection, cancellation, and item order as the controller.
class AccordionOptions {
  const AccordionOptions({
    required AccordionController this.controller,
    this.disabled = false,
    this.keepMounted = false,
    this.hiddenUntilFound = false,
    this.onItemChangeComplete,
    this.choices,
  }) : value = null,
       defaultValue = const [],
       multiple = false,
       collapsible = true,
       onValueChange = null;

  /// Creates a controller per mount. Items register as their authored parts mount.
  const AccordionOptions.declarative({
    this.value,
    this.defaultValue = const [],
    this.multiple = false,
    this.collapsible = true,
    this.disabled = false,
    this.keepMounted = false,
    this.hiddenUntilFound = false,
    this.onValueChange,
    this.onItemChangeComplete,
    this.choices,
  }) : controller = null;

  final AccordionController? controller;
  final List<String>? value;
  final List<String> defaultValue;
  final bool multiple, collapsible;
  final void Function(AccordionChange<List<String>>)? onValueChange;
  final bool disabled, keepMounted, hiddenUntilFound;
  final void Function(String value, bool open)? onItemChangeComplete;
  final Iterable<AgentItem> Function()? choices;
}

class AccordionItemProps {
  const AccordionItemProps(
    this.value, {
    this.disabled = false,
    this.onOpenChange,
    this.onOpenChangeComplete,
  });
  final String value;
  final bool disabled;
  final void Function(AccordionChange<bool>)? onOpenChange;
  final void Function(bool)? onOpenChangeComplete;
}

/// A mounted item's registration. Update its props as its owner rebuilds and
/// call the binding on unmount.
class AccordionItemBinding {
  AccordionItemBinding._(this._owner, this._props);
  AccordionApi? _owner;
  AccordionItemProps _props;
  void update(AccordionItemProps props) {
    final owner = _owner;
    if (owner == null || !owner._context.mounted) return;
    if (props.value != _props.value) {
      throw ArgumentError('An item registration keeps its value.');
    }
    final disabledChanged = props.disabled != _props.disabled;
    _props = props;
    if (disabledChanged) owner.controller._itemsChanged();
  }

  void call() {
    final owner = _owner;
    _owner = null;
    if (owner == null || !owner._context.mounted) return;
    final items = owner._items[_props.value]!;
    items.remove(this);
    if (items.isEmpty) owner._items.remove(_props.value);
    owner.controller._itemsChanged();
  }
}

class _OwnedAccordionController extends AccordionController {
  _OwnedAccordionController(this.owner, AccordionOptions options)
    : super(const [], initial: options.value ?? options.defaultValue);
  final AccordionApi owner;
  AccordionOptions get _options => owner._context.options;
  bool get _attached =>
      owner._context.mounted && identical(owner.controller, this);
  @override
  bool get multiple => _options.multiple;
  @override
  bool get collapsible => _options.collapsible;
  @override
  bool get disabled => _options.disabled;
  @override
  bool get controlled => _options.value != null;
  @override
  void Function(AccordionChange<List<String>>)? get onChange =>
      _options.onValueChange;
  // A controlled value can arrive before its keyed item mounts.
  @override
  bool _acceptsValue(String key) => key.isNotEmpty;
  @override
  bool setValue(
    Iterable<String> requested, {
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) => _attached && super.setValue(requested, reason: reason, event: event);
  @override
  void syncValue(Iterable<String> requested) {
    if (_attached) super.syncValue(requested);
  }
}

class AccordionTriggerProps {
  const AccordionTriggerProps(this.value, {this.disabled = false});
  final String value;
  final bool disabled;
}

class AccordionPanelProps {
  const AccordionPanelProps(
    this.value, {
    this.keepMounted,
    this.hiddenUntilFound,
  });
  final String value;
  final bool? keepMounted, hiddenUntilFound;
}

typedef AccordionRoot = ({List<String> value, bool multiple, bool disabled});
typedef AccordionItemState = ({int index, bool open, bool disabled});
typedef AccordionTrigger = ({
  int index,
  bool open,
  bool disabled,
  bool locked,
  bool panelPresent,
  bool Function([Object? event]) press,
});
typedef AccordionPanel = ({
  int index,
  bool open,
  bool disabled,
  bool present,
  bool exiting,
  bool findable,
  PanelOpening opening,
  bool Function([Object? event]) reveal,
});
typedef AccordionParts = ({
  PrimitiveSlot<void, AccordionRoot> root,
  PrimitiveSlot<String, AccordionItemState> item,
  PrimitiveSlot<String, AccordionItemState> header,
  PrimitiveSlot<AccordionTriggerProps, AccordionTrigger> trigger,
  PrimitiveSlot<AccordionPanelProps, AccordionPanel> panel,
});

class AccordionApi {
  AccordionApi._(this._context) {
    void Function()? detach;
    void Function()? detachForm;
    AccordionOptions? previous;
    void unbind() {
      detach?.call();
      detachForm?.call();
      _controller._itemSources.remove(_items);
      if (_items.isNotEmpty) _controller._itemsChanged();
    }

    void bind(AccordionOptions options) {
      final old = previous;
      previous = options;
      if (old == null || !identical(old.controller, options.controller)) {
        if (old != null) unbind();
        _controller =
            options.controller ?? _OwnedAccordionController(this, options);
        detachForm = controller.bindFormDisabled(() => disabled);
        _controller._itemSources.add(_items);
        if (_items.isNotEmpty) _controller._itemsChanged();
        detach = _context.listenTo(controller, _sync);
        _sync();
        return;
      }
      if (options.controller == null) {
        final next = controller._normalize(options.value ?? controller.value);
        if (!controller._sameValue(next)) {
          controller.syncValue(next);
          return;
        }
      }
      if (old.keepMounted != options.keepMounted ||
          old.hiddenUntilFound != options.hiddenUntilFound ||
          old.disabled != options.disabled ||
          old.multiple != options.multiple ||
          old.collapsible != options.collapsible) {
        _context.notifyListeners();
      }
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      unbind();
      renderedChoices = null;
      for (final items in _items.values) {
        for (final binding in items) {
          binding._owner = null;
        }
      }
      _items.clear();
    });
  }

  final PrimitiveContext<AccordionOptions, List<String>> _context;
  late AccordionController _controller;
  final _items = <String, List<AccordionItemBinding>>{};
  final _panels = <String, int>{};
  final _exiting = <String>{};

  AccordionController get controller => _controller;

  List<String> get value => _context.state;
  bool isOpen(String key) => value.contains(key);

  void focus([String? key]) {
    if (_context.mounted) controller.focus(key);
  }

  /// Keeps the renderer focus binding attached when the owner replaces its controller.
  void bindFocusHandler(
    void Function(String) focus, {
    void Function()? focusFirst,
    Iterable<String> Function()? itemOrder,
  }) {
    if (!_context.mounted) return;
    var bound = controller;
    void attach() => bound.addFocusHandler(
      focus,
      focusFirst: focusFirst,
      itemOrder: itemOrder,
    );
    attach();
    _context.onOptions((_) {
      if (identical(bound, controller)) return;
      bound.removeFocusHandler(focus);
      bound = controller;
      attach();
    });
    _context.onDispose(() => bound.removeFocusHandler(focus));
  }

  bool setValue(
    Iterable<String> next, {
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) =>
      _context.mounted &&
      controller.setValue(next, reason: reason, event: event);

  bool open(
    String key, {
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) => _context.mounted && controller.open(key, reason: reason, event: event);

  bool close(
    String key, {
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) => _context.mounted && controller.close(key, reason: reason, event: event);

  bool toggle(
    String key, {
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) =>
      _context.mounted && controller.toggle(key, reason: reason, event: event);

  bool openAll({
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) =>
      _context.mounted &&
      !disabled &&
      controller.openAll(reason: reason, event: event);

  bool closeAll({
    AccordionReason reason = AccordionReason.imperative,
    Object? event,
  }) =>
      _context.mounted &&
      !disabled &&
      controller.closeAll(reason: reason, event: event);

  PrimitivePartBinding _bindItem(Map<String, Object?> props) {
    AccordionItemProps read(Map<String, Object?> values) => AccordionItemProps(
      values['value'] as String,
      disabled: values['disabled'] as bool? ?? false,
      onOpenChange:
          values['onOpenChange'] as void Function(AccordionChange<bool>)?,
      onOpenChangeComplete:
          values['onOpenChangeComplete'] as void Function(bool)?,
    );
    final item = registerItem(read(props));
    return (update: (next) => item.update(read(next)), dispose: item.call);
  }

  AccordionItemBinding registerItem(AccordionItemProps props) {
    if (!_context.mounted) throw StateError('The accordion is disposed.');
    if (props.value.isEmpty) {
      throw ArgumentError('An accordion item needs a nonempty value.');
    }
    final binding = AccordionItemBinding._(this, props);
    (_items[props.value] ??= []).add(binding);
    controller._itemsChanged();
    return binding;
  }

  bool get disabled =>
      _context.formDisabled || _context.options.disabled || controller.disabled;

  /// Updates the inherited state of the rendered root when its fieldset changes.
  void setFormDisabled(bool disabled) => _context.setFormDisabled(disabled);

  void _sync() {
    final next = controller.value;
    if (controller._sameValue(_context.state)) {
      _context.notifyListeners();
      return;
    }
    _exiting.removeAll(next);
    _exiting.addAll(
      _context.state.where(
        (key) => _panels.containsKey(key) && !next.contains(key),
      ),
    );
    _context.setState(next);
  }

  AccordionItemState _item(String key) => (
    open: controller.isOpen(key),
    disabled: disabled || controller.isDisabled(key),
    index: controller._orderedItems.toList().indexOf(key),
  );

  /// Keep the trigger's panel reference until the authored panel unmounts.
  void Function() registerPanel(String key) {
    if (!_context.mounted) return () {};
    final count = _panels[key] ?? 0;
    _panels[key] = count + 1;
    if (count == 0) _context.notifyListeners();
    var attached = true;
    return () {
      if (!_context.mounted || !attached) return;
      attached = false;
      final count = _panels[key]!;
      if (count > 1) {
        _panels[key] = count - 1;
      } else {
        _panels.remove(key);
        _exiting.remove(key);
        _context.notifyListeners();
      }
    };
  }

  void exited(String key) {
    if (_context.mounted && _exiting.remove(key)) _context.notifyListeners();
  }

  void settled(String key, bool open) {
    if (!_context.mounted || controller.isOpen(key) != open) return;
    controller.settled(key, open);
    _context.options.onItemChangeComplete?.call(key, open);
  }

  AccordionTrigger _trigger(AccordionTriggerProps props) {
    final key = props.value;
    final item = _item(key);
    return (
      index: item.index,
      open: item.open,
      disabled: item.disabled || props.disabled,
      locked: item.open && !controller.multiple && !controller.collapsible,
      panelPresent: _panels.containsKey(key),
      press: ([event]) =>
          _context.mounted &&
          !props.disabled &&
          !disabled &&
          !controller.isDisabled(key) &&
          controller.toggle(
            key,
            reason: AccordionReason.triggerPress,
            event: event,
          ),
    );
  }

  AccordionPanel _panel(AccordionPanelProps props) {
    final key = props.value;
    final item = _item(key);
    final findable =
        props.hiddenUntilFound ?? _context.options.hiddenUntilFound;
    final exiting = _exiting.contains(key);
    return (
      index: item.index,
      open: item.open,
      disabled: item.disabled,
      findable: findable,
      present:
          item.open ||
          exiting ||
          findable ||
          (props.keepMounted ?? _context.options.keepMounted),
      exiting: exiting,
      opening: controller.opening(key),
      reveal: ([event]) =>
          _context.mounted &&
          controller.open(
            key,
            reason: AccordionReason.findInPage,
            event: event,
          ),
    );
  }

  /// Reads the current trigger labels and availability from the mounted view.
  Iterable<AgentItem> Function()? renderedChoices;

  Iterable<AgentItem> _choices() =>
      _context.options.choices?.call() ??
      renderedChoices?.call() ??
      controller._orderedItems.map(
        (key) => AgentItem(
          key,
          key,
          disabled: disabled || controller.isDisabled(key),
        ),
      );

  Map<String, AgentMethod> _actions() => disabled
      ? const {}
      : {
          ...controller.observationActions(choices: _choices),
          'setValue': (args) {
            if (args.length != 1) return false;
            try {
              final next = controller._resolveAgentValue(
                args.single,
                _choices().toList(),
              );
              if (!controller._sameValue(next) && !controller.setValue(next)) {
                return false;
              }
              return controller._sameValue(next);
            } on FormatException {
              return false;
            }
          },
        };
}

final accordionPrimitive =
    PrimitiveDefinition<
      AccordionOptions,
      List<String>,
      AccordionApi,
      AccordionParts
    >(
      name: 'accordion',
      bindings: (api) => {'item': api._bindItem},
      initial: (options) =>
          options.controller?.value ??
          AccordionController._selection(
            (options.value ?? options.defaultValue).where(
              (key) => key.isNotEmpty,
            ),
            options.multiple,
          ),
      api: AccordionApi._,
      observedKey: 'value',
      // A disabled section stays as it is for an agent.
      restore: (api, value) => currentChangeSource == ChangeSource.agent
          ? api._actions()['setValue']?.call([value]) == true
          : api.controller.setValue(value) && api.controller._sameValue(value),
      agentActions: (_, api) => api._actions(),
      agentItems: (_, api) => api._choices(),
      agentReads: (api) => {'multiple': () => api.controller.multiple},
      agentPlaces: (_, api) =>
          api.disabled ? null : api.controller._places(api._choices),
      parts: (context, api) => (
        root: PrimitiveSlot<void, AccordionRoot>(
          (_) => (
            value: context.state,
            multiple: api.controller.multiple,
            disabled: api.disabled,
          ),
        ),
        item: PrimitiveSlot<String, AccordionItemState>(api._item),
        header: PrimitiveSlot<String, AccordionItemState>(api._item),
        trigger: PrimitiveSlot<AccordionTriggerProps, AccordionTrigger>(
          api._trigger,
        ),
        panel: PrimitiveSlot<AccordionPanelProps, AccordionPanel>(api._panel),
      ),
    );
