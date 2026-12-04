part of 'toggle_group.dart';

enum ToggleGroupOrientation { horizontal, vertical }

class ToggleGroupOptions {
  const ToggleGroupOptions({required this.controller, this.disabled = false});

  final ToggleGroupController controller;
  final bool disabled;
}

typedef ToggleGroupState = ({
  List<String> value,
  bool multiple,
  bool disabled,
  ToggleGroupOrientation orientation,
});
typedef ToggleGroupParts = ({PrimitiveSlot<void, ToggleGroupState> group});

class ToggleGroupApi {
  ToggleGroupApi._(this._context) {
    ToggleGroupController? bound;
    void Function()? detachForm;
    void sync() {
      if (!controller._sameValue(_context.state)) {
        _context.setState(controller.value);
      } else {
        _context.notifyListeners();
      }
    }

    void unbind() {
      bound?.removeListener(sync);
      detachForm?.call();
    }

    void bind(ToggleGroupOptions options) {
      if (!identical(bound, options.controller)) {
        unbind();
        bound = options.controller;
        detachForm = controller.bindFormDisabled(() => disabled);
        controller.addListener(sync);
      }
      sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(unbind);
  }

  final PrimitiveContext<ToggleGroupOptions, List<String>> _context;
  ToggleGroupController get controller => _context.options.controller;
  bool get disabled =>
      _context.options.disabled || controller.disabled || _context.formDisabled;
  List<String> get value => _context.state;
  bool isPressed(String key) => value.contains(key);
  bool setValue(
    Iterable<String> next, {
    ToggleGroupReason reason = ToggleGroupReason.imperative,
    Object? event,
  }) =>
      _context.mounted &&
      !(disabled && currentChangeSource == ChangeSource.agent) &&
      controller.setValue(next, reason: reason, event: event);
  bool toggle(
    String key, {
    ToggleGroupReason reason = ToggleGroupReason.imperative,
    Object? event,
  }) =>
      _context.mounted &&
      !disabled &&
      controller.toggle(key, reason: reason, event: event);
  void focus([String? key]) {
    if (_context.mounted) controller.focus(key);
  }
}

final toggleGroupPrimitive =
    PrimitiveDefinition<
      ToggleGroupOptions,
      List<String>,
      ToggleGroupApi,
      ToggleGroupParts
    >(
      name: 'toggle-group',
      schema: primitiveSchemas['toggleGroup']!,
      initial: (options) => options.controller.value,
      api: ToggleGroupApi._,
      observedKey: 'value',
      restore: (api, value) =>
          !api.disabled && api.controller._setAgentValue(value),
      agentActions: (_, api) =>
          api.disabled ? const {} : api.controller._agentActions(),
      agentItems: (_, api) => api.controller.items.map(
        (item) => AgentItem(
          item.value,
          item.label,
          disabled: api.disabled || item.disabled,
        ),
      ),
      secretOptions: (options) => options.controller.secret,
      canReplaceSecretSelection: (api) =>
          !api.controller.items.any((item) => item.disabled),
      parts: (context, api) => (
        group: PrimitiveSlot<void, ToggleGroupState>(
          (_) => (
            value: context.state,
            multiple: api.controller.multiple,
            disabled: api.disabled,
            orientation: api.controller.roving.vertical
                ? ToggleGroupOrientation.vertical
                : ToggleGroupOrientation.horizontal,
          ),
        ),
      ),
    );
