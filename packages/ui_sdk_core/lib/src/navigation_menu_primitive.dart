import 'controller.dart';
import 'navigation_menu.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

class SdkNavigationMenuOptions {
  /// Renders [controller]'s items.
  const SdkNavigationMenuOptions({
    required this.id,
    required NavigationMenuController this.controller,
    this.label = 'Main',
  }) : items = const [],
       value = null,
       defaultValue = null,
       onValueChange = null,
       vertical = false,
       openOnHover = true,
       closeOnSelect = true,
       delay = const Duration(milliseconds: 50),
       closeDelay = const Duration(milliseconds: 50);

  /// A non-null [value] gives ownership of the open item to the caller, with
  /// an empty string for none.
  const SdkNavigationMenuOptions.declarative({
    required this.id,
    required this.items,
    this.label = 'Main',
    this.value,
    this.defaultValue,
    this.onValueChange,
    this.vertical = false,
    this.openOnHover = true,
    this.closeOnSelect = true,
    this.delay = const Duration(milliseconds: 50),
    this.closeDelay = const Duration(milliseconds: 50),
  }) : controller = null;

  /// Prefixes the triggers' and panels' ids.
  final String id;
  final NavigationMenuController? controller;
  final String label;
  final List<NavigationItem> items;
  final String? value, defaultValue;
  final void Function(ValueChange<String?, NavigationReason> change)?
  onValueChange;
  final bool vertical, openOnHover, closeOnSelect;
  final Duration delay, closeDelay;
}

typedef NavigationMenuRootState = ({String label, bool vertical, String? open});
typedef NavigationMenuItemState = ({
  String id,
  String label,
  bool open,
  bool disabled,
  bool current,
  bool panel,
  String? href,
  void Function() press,
});
typedef NavigationMenuLinkState = ({
  String id,
  String label,
  String href,
  bool current,
  void Function() select,
});
typedef NavigationMenuParts = ({
  PrimitiveSlot<void, NavigationMenuRootState> root,
  PrimitiveSlot<void, ({bool vertical})> list,
  PrimitiveSlot<String, NavigationMenuItemState> item,
  PrimitiveSlot<String, NavigationMenuItemState> trigger,
  PrimitiveSlot<String, ({String id, bool open, String? motion})> content,
  PrimitiveSlot<String, NavigationMenuLinkState> link,
  PrimitiveSlot<void, ({String? open})> viewport,
  PrimitiveSlot<void, ({String? open, bool vertical})> indicator,
});

class NavigationMenuApi {
  NavigationMenuApi._(this._context) {
    SdkNavigationMenuOptions? previous;
    void bind(SdkNavigationMenuOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          !identical(old.items, options.items) ||
          (old.value == null) != (options.value == null) ||
          old.vertical != options.vertical ||
          old.openOnHover != options.openOnHover ||
          old.closeOnSelect != options.closeOnSelect ||
          old.delay != options.delay ||
          old.closeDelay != options.closeDelay) {
        _create(keep: old != null);
      } else if (options.value case final value?) {
        _controller.sync(value.isEmpty ? null : value);
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      _detach?.call();
      if (_owned) _controller.dispose();
    });
  }

  final PrimitiveContext<SdkNavigationMenuOptions, String?> _context;
  late NavigationMenuController _controller;
  void Function()? _detach;
  bool _owned = false;

  NavigationMenuController get controller => _controller;
  SdkNavigationMenuOptions get options => _context.options;

  bool setValue(String? value) =>
      _context.mounted && _controller.setValue(value);

  void _use(NavigationMenuController next, {bool owned = false}) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    if (_owned) _controller.dispose();
    _owned = owned;
    _controller = next;
    _detach = _context.listenTo(next, () {
      if (!_context.setState(next.value)) _context.notifyListeners();
    });
    _context.setState(next.value);
  }

  void _create({required bool keep}) {
    final o = options;
    final before = keep ? _controller : null;
    final wanted = o.value ?? before?.value ?? o.defaultValue;
    _use(
      NavigationMenuController(
        o.items,
        initial: wanted == null || wanted.isEmpty ? null : wanted,
        vertical: o.vertical,
        controlled: o.value != null,
        openOnHover: o.openOnHover,
        closeOnSelect: o.closeOnSelect,
        delay: o.delay,
        closeDelay: o.closeDelay,
        onChange: (change) => _context.options.onValueChange?.call(change),
      ),
      owned: true,
    );
  }

  String _id(String kind, String id) =>
      '${options.id}-$kind-${Uri.encodeComponent(id)}';

  NavigationMenuItemState _item(String id) {
    final item = _controller.item(id);
    if (item == null) throw ArgumentError.value(id, 'id');
    final panel = item.href == null;
    return (
      id: _id('trigger', id),
      label: item.label,
      open: _controller.value == id,
      disabled: item.disabled,
      current: item.current,
      panel: panel,
      href: item.href,
      press: () {
        if (!_context.mounted || item.disabled || !panel) return;
        _controller.setValue(
          _controller.value == id ? null : id,
          reason: NavigationReason.press,
        );
      },
    );
  }

  NavigationMenuLinkState _link(String id) {
    for (final item in _controller.items) {
      for (final link in item.links) {
        if (link.id != id) continue;
        return (
          id: _id('link', id),
          label: link.label,
          href: link.href,
          current: link.current,
          select: () {
            if (!_context.mounted) return;
            if (link.closeOnSelect ?? _controller.closeOnSelect) {
              _controller.setValue(null, reason: NavigationReason.link);
            }
          },
        );
      }
    }
    throw ArgumentError.value(id, 'id');
  }
}

final navigationMenuPrimitive =
    PrimitiveDefinition<
      SdkNavigationMenuOptions,
      String?,
      NavigationMenuApi,
      NavigationMenuParts
    >(
      name: 'navigationMenu',
      schema: primitiveSchemas['navigationMenu']!,
      initial: (options) =>
          options.controller?.value ??
          switch (options.value ?? options.defaultValue) {
            '' => null,
            final value => value,
          },
      api: NavigationMenuApi._,
      observedKey: 'value',
      restore: (api, value) => api.setValue(value),
      agentActions: (_, api) => {
        'setValue': (args) {
          if (args.length != 1) return false;
          final input = args.single;
          if (input == null) {
            return api.controller.value == null || api.setValue(null);
          }
          final item = api.controller.items
              .where((i) => i.id == input || i.label == input)
              .firstOrNull;
          if (item == null || item.disabled || item.href != null) return false;
          return api.controller.value == item.id ||
              api.setValue(item.id) && api.controller.value == item.id;
        },
      },
      parts: (_, api) => (
        root: PrimitiveSlot<void, NavigationMenuRootState>(
          (_) => (
            label: api.options.label,
            vertical: api.controller.vertical,
            open: api.controller.value,
          ),
        ),
        list: PrimitiveSlot<void, ({bool vertical})>(
          (_) => (vertical: api.controller.vertical),
        ),
        item: PrimitiveSlot<String, NavigationMenuItemState>(api._item),
        trigger: PrimitiveSlot<String, NavigationMenuItemState>(api._item),
        content:
            PrimitiveSlot<String, ({String id, bool open, String? motion})>(
              (id) => (
                id: api._id('content', id),
                open: api.controller.value == id,
                motion: api.controller.motion(id),
              ),
            ),
        link: PrimitiveSlot<String, NavigationMenuLinkState>(api._link),
        viewport: PrimitiveSlot<void, ({String? open})>(
          (_) => (open: api.controller.value),
        ),
        indicator: PrimitiveSlot<void, ({String? open, bool vertical})>(
          (_) =>
              (open: api.controller.value, vertical: api.controller.vertical),
        ),
      ),
    );
