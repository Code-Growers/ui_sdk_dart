import 'controller.dart';
import 'primitive.dart';

enum DisclosureReason { triggerPress, findInPage, imperative }

class CollapsibleOptions {
  const CollapsibleOptions({
    this.open,
    this.defaultOpen = false,
    this.disabled = false,
    this.onChange,
    this.controller,
    this.onFocus,
  });
  final CollapsibleController? controller;
  final void Function()? onFocus;
  final bool? open;
  final bool defaultOpen, disabled;
  final void Function(ValueChange<bool, DisclosureReason>)? onChange;
}

class CollapsibleController {
  CollapsibleApi? _api;
  bool get isOpen => _api?.isOpen ?? false;
  bool setOpen(bool value) => _api?.setOpen(value) ?? false;
  bool open() => setOpen(true);
  bool close() => setOpen(false);
  bool toggle() => _api?.setOpen(!isOpen) ?? false;
  void focus() => _api?.focus();
}

class CollapsibleApi {
  CollapsibleApi(this._context) {
    CollapsibleController? attached;
    void bind(CollapsibleOptions options) {
      if (identical(options.controller, attached)) return;
      if (attached?._api == this) attached?._api = null;
      attached = options.controller;
      attached?._api = this;
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      if (attached?._api == this) attached?._api = null;
    });
  }
  bool get isOpen => _context.state;
  void focus() => _context.options.onFocus?.call();
  final PrimitiveContext<CollapsibleOptions, bool> _context;
  bool setOpen(
    bool next, {
    DisclosureReason reason = DisclosureReason.imperative,
  }) {
    final options = _context.options;
    if (options.disabled && reason == DisclosureReason.triggerPress)
      return false;
    return _context.change(
      next,
      reason,
      controlled: options.open != null,
      onChange: options.onChange,
    );
  }

  bool press() =>
      setOpen(!_context.state, reason: DisclosureReason.triggerPress);
}

typedef CollapsibleRoot = ({bool open, bool disabled, bool Function() press});
typedef CollapsibleParts = ({PrimitiveSlot<void, CollapsibleRoot> root});
final collapsiblePrimitive =
    PrimitiveDefinition<
      CollapsibleOptions,
      bool,
      CollapsibleApi,
      CollapsibleParts
    >(
      name: 'collapsible',
      agentActions: (options, api) => options.disabled
          ? const {}
          : {
              'setOpen': (args) =>
                  args.length == 1 &&
                  args.first is bool &&
                  (api.isOpen == args.first ||
                      api.setOpen(args.first as bool) &&
                          api.isOpen == args.first),
            },
      restore: (api, value) => api.setOpen(value),
      observedKey: 'open',
      initial: (options) => options.open ?? options.defaultOpen,
      sync: (options, previous) => options.open ?? previous,
      api: CollapsibleApi.new,
      parts: (context, api) => (
        root: PrimitiveSlot<void, CollapsibleRoot>(
          (_) => (
            open: context.state,
            disabled: context.options.disabled,
            press: api.press,
          ),
        ),
      ),
    );
