import 'change_source.dart';
import 'controller.dart';
import 'observation.dart';
import 'primitive.dart';
import 'panel_opening.dart';

export 'panel_opening.dart' show PanelOpening;

enum DisclosureReason { triggerPress, findInPage, imperative }

/// An open or close request, including the interaction that caused it.
class CollapsibleChange extends ValueChange<bool, DisclosureReason> {
  CollapsibleChange(super.value, super.reason, {this.event})
    : source = resolveChangeSource(
        programmatic: reason == DisclosureReason.imperative,
      );
  final Object? event;
  final ChangeSource source;
}

class CollapsiblePanelProps {
  const CollapsiblePanelProps({
    this.keepMounted = false,
    this.hiddenUntilFound = false,
  });
  final bool keepMounted, hiddenUntilFound;
}

class CollapsibleOptions {
  const CollapsibleOptions({
    this.open,
    this.defaultOpen = false,
    this.disabled = false,
    this.onChange,
    this.controller,
    this.onFocus,
    this.onOpenChangeComplete,
  });
  final CollapsibleController? controller;
  final void Function()? onFocus;
  final void Function(bool open)? onOpenChangeComplete;
  final bool? open;
  final bool defaultOpen, disabled;
  final void Function(CollapsibleChange)? onChange;
}

class CollapsibleController {
  CollapsibleApi? _api;
  bool get isOpen => _api?.isOpen ?? false;
  bool setOpen(
    bool value, {
    DisclosureReason reason = DisclosureReason.imperative,
    Object? event,
  }) => _api?.setOpen(value, reason: reason, event: event) ?? false;
  bool open({
    DisclosureReason reason = DisclosureReason.imperative,
    Object? event,
  }) => setOpen(true, reason: reason, event: event);
  bool close({
    DisclosureReason reason = DisclosureReason.imperative,
    Object? event,
  }) => setOpen(false, reason: reason, event: event);
  bool toggle({
    DisclosureReason reason = DisclosureReason.imperative,
    Object? event,
  }) => _api?.toggle(reason: reason, event: event) ?? false;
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

    _context.watch((open) => open, (open) {
      _opening = open
          ? _request?.opening ?? PanelOpening.animate
          : PanelOpening.mount;
      _request = null;
      _exiting = !open && _panels > 0;
    });
    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      focusRenderedTrigger = null;
      if (attached?._api == this) attached?._api = null;
    });
  }
  int _panels = 0;
  bool _registered = false, _exiting = false;
  PanelOpening _opening = PanelOpening.mount;
  PanelOpeningRequest? _request;

  /// Call when an authored panel mounts and use the returned cleanup on removal.
  void Function() registerPanel() {
    if (!_context.mounted) return () {};
    _registered = true;
    if (++_panels == 1) _context.notifyListeners();
    var attached = true;
    return () {
      if (!attached || !_context.mounted) return;
      attached = false;
      if (--_panels == 0) {
        _exiting = false;
        _context.notifyListeners();
      }
    };
  }

  /// Releases the mounted panel once its exit animation finishes.
  void exited() {
    if (!_exiting || !_context.mounted) return;
    _exiting = false;
    _context.notifyListeners();
  }

  void settled(bool open) {
    if (!_context.mounted || open != isOpen) return;
    _opening = PanelOpening.mount;
    _context.options.onOpenChangeComplete?.call(open);
  }

  bool get isOpen => _context.state;
  bool get disabled => _context.formDisabled || _context.options.disabled;

  /// Focuses the mounted trigger when the author did not supply a focus callback.
  void Function()? focusRenderedTrigger;
  void focus() {
    if (_context.mounted) {
      (_context.options.onFocus ?? focusRenderedTrigger)?.call();
    }
  }

  final PrimitiveContext<CollapsibleOptions, bool> _context;
  bool setOpen(
    bool next, {
    DisclosureReason reason = DisclosureReason.imperative,
    Object? event,
  }) {
    final options = _context.options;
    if (!_context.mounted || next == _context.latest) return false;
    final request = _request = PanelOpeningRequest(
      findInPage: reason == DisclosureReason.findInPage,
    );
    final details = CollapsibleChange(next, reason, event: event);
    final changed = withChangeSource(
      details.source,
      () => _context.changeWithDetails(
        details,
        controlled: options.open != null,
        onChange: options.onChange,
      ),
    );
    if (!changed && identical(_request, request)) _request = null;
    return changed;
  }

  bool open({
    DisclosureReason reason = DisclosureReason.imperative,
    Object? event,
  }) => setOpen(true, reason: reason, event: event);
  bool close({
    DisclosureReason reason = DisclosureReason.imperative,
    Object? event,
  }) => setOpen(false, reason: reason, event: event);
  bool toggle({
    DisclosureReason reason = DisclosureReason.imperative,
    Object? event,
  }) => setOpen(!_context.latest, reason: reason, event: event);
  bool reveal([Object? event]) =>
      open(reason: DisclosureReason.findInPage, event: event);

  bool press([Object? event]) =>
      !disabled && toggle(reason: DisclosureReason.triggerPress, event: event);
}

typedef CollapsibleRoot = ({bool open, bool disabled, bool Function() press});
typedef CollapsibleTrigger = ({
  bool open,
  bool disabled,
  bool panelPresent,
  bool Function([Object? event]) press,
});
typedef CollapsiblePanel = ({
  bool open,
  bool disabled,
  bool present,
  bool exiting,
  PanelOpening opening,
  bool Function([Object? event]) reveal,
});
typedef CollapsibleParts = ({
  PrimitiveSlot<void, CollapsibleRoot> root,
  PrimitiveSlot<void, CollapsibleTrigger> trigger,
  PrimitiveSlot<CollapsiblePanelProps, CollapsiblePanel> panel,
});
final collapsiblePrimitive =
    PrimitiveDefinition<
      CollapsibleOptions,
      bool,
      CollapsibleApi,
      CollapsibleParts
    >(
      name: 'collapsible',
      agentActions: (_, api) => api.disabled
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
      agentPlaces: (_, api) => api.disabled
          ? null
          : AgentPlaces.disclosure(
              isOpen: () => api.isOpen,
              setOpen: (open) => api.setOpen(open),
            ),
      observedKey: 'open',
      initial: (options) => options.open ?? options.defaultOpen,
      sync: (options, previous) => options.open ?? previous,
      api: CollapsibleApi.new,
      parts: (context, api) => (
        root: PrimitiveSlot<void, CollapsibleRoot>(
          (_) =>
              (open: context.state, disabled: api.disabled, press: api.press),
        ),
        trigger: PrimitiveSlot<void, CollapsibleTrigger>(
          (_) => (
            open: context.state,
            disabled: api.disabled,
            panelPresent: api._registered ? api._panels > 0 : context.state,
            press: api.press,
          ),
        ),
        panel: PrimitiveSlot<CollapsiblePanelProps, CollapsiblePanel>(
          (props) => (
            open: context.state,
            disabled: api.disabled,
            present:
                context.state ||
                api._exiting ||
                props.keepMounted ||
                props.hiddenUntilFound,
            exiting: api._exiting,
            opening: api._opening,
            reveal: api.reveal,
          ),
        ),
      ),
    );
