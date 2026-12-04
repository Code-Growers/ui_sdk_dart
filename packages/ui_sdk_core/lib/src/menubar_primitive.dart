import 'menu.dart';
import 'menubar.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

class SdkMenubarOptions {
  /// Renders [controller]'s menus.
  const SdkMenubarOptions({
    required this.id,
    required MenubarController this.controller,
    this.label = 'Menubar',
  }) : entries = const [],
       vertical = false,
       loop = true,
       disabled = false,
       modality = MenuModality.pointer;

  /// Each entry pairs a trigger with its menu's controller.
  const SdkMenubarOptions.declarative({
    required this.id,
    required this.entries,
    this.label = 'Menubar',
    this.vertical = false,
    this.loop = true,
    this.disabled = false,
    this.modality = MenuModality.pointer,
  }) : controller = null;

  /// Prefixes the triggers' ids.
  final String id;
  final MenubarController? controller;
  final String label;
  final List<MenubarEntry> entries;
  final bool vertical, loop, disabled;
  final MenuModality modality;
}

typedef MenubarRootState = ({
  String label,
  bool vertical,
  bool disabled,
  String? open,
  String? active,
});
typedef MenubarParts = ({PrimitiveSlot<void, MenubarRootState> root});

class MenubarApi {
  MenubarApi._(this._context) {
    SdkMenubarOptions? previous;
    void bind(SdkMenubarOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          old.vertical != options.vertical ||
          old.loop != options.loop ||
          old.disabled != options.disabled ||
          old.modality != options.modality ||
          old.entries.length != options.entries.length ||
          [
            for (var i = 0; i < options.entries.length; i++)
              old.entries[i].id != options.entries[i].id ||
                  old.entries[i].menu != options.entries[i].menu ||
                  old.entries[i].disabled != options.entries[i].disabled ||
                  old.entries[i].label != options.entries[i].label ||
                  old.entries[i].shortcut != options.entries[i].shortcut,
          ].any((changed) => changed)) {
        _create();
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

  final PrimitiveContext<SdkMenubarOptions, String?> _context;
  late MenubarController _controller;
  void Function()? _detach;
  bool _owned = false;

  MenubarController get controller => _controller;
  SdkMenubarOptions get options => _context.options;

  /// Closes the open menu.
  bool close() {
    final entry = _controller.entries
        .where((e) => e.id == _controller.open)
        .firstOrNull;
    return _context.mounted && (entry?.menu.setOpen(false) ?? false);
  }

  void _use(MenubarController next, {bool owned = false}) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    if (_owned) _controller.dispose();
    _owned = owned;
    _controller = next;
    _detach = _context.listenTo(next, () {
      if (!_context.setState(next.open)) _context.notifyListeners();
    });
    _context.setState(next.open);
  }

  void _create() {
    final o = options;
    _use(
      MenubarController(
        o.entries,
        vertical: o.vertical,
        loop: o.loop,
        disabled: o.disabled,
        modality: o.modality,
      ),
      owned: true,
    );
  }
}

final menubarPrimitive =
    PrimitiveDefinition<SdkMenubarOptions, String?, MenubarApi, MenubarParts>(
      name: 'menubar',
      schema: primitiveSchemas['menubar']!,
      initial: (options) =>
          options.controller?.open ??
          [
            for (final entry in options.entries)
              if (entry.menu.open) entry.id,
          ].firstOrNull,
      api: MenubarApi._,
      observedKey: 'open',
      agentActions: (_, api) => api.controller.disabled
          ? const {}
          : {
              'close': (args) =>
                  args.isEmpty &&
                  (api.controller.open == null ||
                      api.close() && api.controller.open == null),
              'open': (args) {
                if (args.length != 1) return false;
                final entry = api.controller.entries
                    .where((e) => e.id == args.single || e.label == args.single)
                    .firstOrNull;
                if (entry == null || entry.disabled) return false;
                api.controller.activate(entry.id, openMenu: true);
                return api.controller.open == entry.id;
              },
            },
      parts: (_, api) => (
        root: PrimitiveSlot<void, MenubarRootState>(
          (_) => (
            label: api.options.label,
            vertical: api.controller.vertical,
            disabled: api.controller.disabled || api._context.formDisabled,
            open: api.controller.open,
            active: api.controller.active,
          ),
        ),
      ),
    );
