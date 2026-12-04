part of 'accordion.dart';

/// Uses the same selection, cancellation, and item order as the controller.
class AccordionOptions {
  const AccordionOptions({
    required this.controller,
    this.disabled = false,
    this.keepMounted = false,
    this.hiddenUntilFound = false,
    this.onItemChangeComplete,
    this.choices,
  });

  final AccordionController controller;
  final bool disabled, keepMounted, hiddenUntilFound;
  final void Function(String value, bool open)? onItemChangeComplete;
  final Iterable<AgentItem> Function()? choices;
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
    AccordionOptions? previous;
    void bind(AccordionOptions options) {
      final old = previous;
      previous = options;
      if (!identical(old?.controller, options.controller)) {
        detach?.call();
        detach = _context.listenTo(controller, _sync);
        _sync();
      } else if (old!.keepMounted != options.keepMounted ||
          old.hiddenUntilFound != options.hiddenUntilFound ||
          old.disabled != options.disabled) {
        _context.notifyListeners();
      }
    }

    bind(_context.options);
    _context.onOptions(bind);
  }

  final PrimitiveContext<AccordionOptions, List<String>> _context;
  final _panels = <String, int>{};
  final _exiting = <String>{};

  AccordionController get controller => _context.options.controller;
  bool get _disabled => _context.options.disabled || controller.disabled;

  void _sync() {
    final next = controller.value;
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
    disabled: _context.options.disabled || controller.isDisabled(key),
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
          !_disabled &&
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

  Iterable<AgentItem> _choices() =>
      _context.options.choices?.call() ??
      controller._orderedItems.map(
        (key) => AgentItem(
          key,
          key,
          disabled: _disabled || controller.isDisabled(key),
        ),
      );

  Map<String, AgentMethod> _actions() => _disabled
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
              if (!controller._sameValue(next) && !controller.setValue(next))
                return false;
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
      initial: (options) => options.controller.value,
      api: AccordionApi._,
      observedKey: 'value',
      restore: (api, value) =>
          api.controller.setValue(value) && api.controller._sameValue(value),
      agentActions: (_, api) => api._actions(),
      agentItems: (_, api) => api._choices(),
      parts: (context, api) => (
        root: PrimitiveSlot<void, AccordionRoot>(
          (_) => (
            value: context.state,
            multiple: api.controller.multiple,
            disabled: api._disabled,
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
