import 'dart:async';

import 'controller.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'resizable.dart';

class SdkResizableOptions {
  /// Renders [controller]'s panels and layout.
  const SdkResizableOptions({required ResizableController this.controller})
    : layout = null,
      defaultLayout = null,
      onLayoutChange = null,
      onLayoutCommit = null,
      vertical = false,
      disabled = false,
      step = 1,
      largeStep = 10,
      autoSaveId = null,
      storage = null;

  /// The panel parts are the panels. A non-null [layout] gives ownership of
  /// the sizes, in percent, to the caller.
  const SdkResizableOptions.declarative({
    this.layout,
    this.defaultLayout,
    this.onLayoutChange,
    this.onLayoutCommit,
    this.vertical = false,
    this.disabled = false,
    this.step = 1,
    this.largeStep = 10,
    this.autoSaveId,
    this.storage,
  }) : controller = null;

  final ResizableController? controller;
  final List<double>? layout, defaultLayout;
  final void Function(
    ValueChange<List<double>, ResizeReason> change,
  )? onLayoutChange,
      onLayoutCommit;
  final bool vertical, disabled;
  final double step, largeStep;

  /// Saves the layout under this id, in [storage] or the renderer's.
  final String? autoSaveId;
  final ResizableStorage? storage;
}

class ResizablePanelProps {
  const ResizablePanelProps(
    this.id, {
    this.defaultSize,
    this.minSize,
    this.maxSize,
    this.collapsible = false,
    this.collapsedSize,
  });
  final String id;
  final PanelSize? defaultSize, minSize, maxSize, collapsedSize;
  final bool collapsible;
}

/// A panel's size in percent once the group has a layout, or its default
/// basis before.
typedef ResizablePanelState = ({
  String id,
  int index,
  double? size,
  PanelSize? basis,
  bool collapsed,
});

/// The separator after panel [index]. Drags report the pointer's travel
/// in pixels from where it started.
typedef ResizableHandleState = ({
  int index,
  bool vertical,
  bool disabled,
  bool dragging,
  String? controls,
  double value,
  double min,
  double max,
  bool Function() start,
  bool Function(double offset, {bool rtl}) drag,
  void Function() end,
  bool Function(String key, {bool shift, bool rtl}) key,
  bool Function() toggle,
});
typedef ResizableRootState = ({
  bool vertical,
  bool disabled,
  bool hasLayout,

  /// Reports the space for panels, excluding handles, in pixels.
  void Function(double space, {double rem}) measure,
});
typedef ResizableParts = ({
  PrimitiveSlot<void, ResizableRootState> root,
  PrimitiveSlot<ResizablePanelProps, ResizablePanelState> panel,
  PrimitiveSlot<int, ResizableHandleState> handle,
});

class _Registered {
  _Registered(this.panel);
  ResizablePanel panel;
}

PanelSize? _size(Object? value) => switch (value) {
  final PanelSize size => size,
  final num n => PanelSize(n.toDouble()),
  final String text when text.endsWith('px') => switch (double.tryParse(
    text.substring(0, text.length - 2),
  )) {
    final n? => PanelSize.pixels(n),
    _ => null,
  },
  final String text when text.endsWith('rem') => switch (double.tryParse(
    text.substring(0, text.length - 3),
  )) {
    final n? => PanelSize.rem(n),
    _ => null,
  },
  final String text => switch (double.tryParse(text.replaceAll('%', ''))) {
    final n? => PanelSize(n),
    _ => null,
  },
  _ => null,
};

bool _samePanel(ResizablePanel a, ResizablePanel b) {
  bool same(PanelSize? x, PanelSize? y) =>
      x?.value == y?.value && x?.unit == y?.unit;
  return a.id == b.id &&
      a.collapsible == b.collapsible &&
      same(a.initial, b.initial) &&
      same(a.min, b.min) &&
      same(a.max, b.max) &&
      same(a.collapsed, b.collapsed);
}

class ResizableApi {
  ResizableApi._(this._context) {
    SdkResizableOptions? previous;
    void bind(SdkResizableOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old != null &&
          (old.controller != null ||
              (old.layout == null) != (options.layout == null) ||
              old.vertical != options.vertical ||
              old.disabled != options.disabled ||
              old.step != options.step ||
              old.largeStep != options.largeStep ||
              old.autoSaveId != options.autoSaveId ||
              !identical(old.storage, options.storage))) {
        _owned = null;
        _create();
      } else if (options.layout case final layout? when _owned != null) {
        _owned!.syncLayout(layout);
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      _detach?.call();
      _controller?.end();
    });
  }

  final PrimitiveContext<SdkResizableOptions, List<double>> _context;
  ResizableController? _controller, _owned;
  void Function()? _detach;
  final _registered = <_Registered>[];
  bool _syncing = false;
  List<String> Function()? _order;
  void Function(ResizableController)? _attached;

  /// The controller, once a supplied one is bound or panels have mounted.
  ResizableController? get controller => _controller;
  SdkResizableOptions get options => _context.options;

  /// Reads the ids of the rendered panels in display order.
  void bindOrder(List<String> Function() order) => _order = order;

  ({double space, double rem})? Function()? _space;

  /// Reads the space the panels share, excluding handles, as the group
  /// applies changed panel props. A renderer binds this so a pixel bound that
  /// changes with the group's size resolves against the new size, not the
  /// last one it reported through the root's `measure`.
  void bindSpace(({double space, double rem})? Function()? read) =>
      _space = read;

  /// Hears of each controller the group starts using, to bind storage.
  void bindAttached(void Function(ResizableController controller) attached) {
    _attached = attached;
    if (_controller case final c?) attached(c);
  }

  void _use(ResizableController next) {
    if (identical(next, _controller)) return;
    _detach?.call();
    _controller?.end();
    _controller = next;
    _detach = _context.listenTo(next, () {
      if (!_context.setState(next.layout)) _context.notifyListeners();
    });
    _context.setState(next.layout);
    _attached?.call(next);
  }

  List<ResizablePanel> _panels() {
    final byId = {for (final r in _registered) r.panel.id: r.panel};
    final order = _order?.call().where(byId.containsKey).toList();
    return [
      for (final id in order ?? const <String>[]) byId[id]!,
      for (final r in _registered)
        if (order == null || !order.contains(r.panel.id)) r.panel,
    ];
  }

  void _create() {
    if (options.controller != null) return;
    final panels = _panels();
    if (panels.isEmpty ||
        panels.map((p) => p.id).toSet().length != panels.length) {
      return;
    }
    final before = _controller;
    final o = options;
    final created = ResizableController(
      panels,
      initial:
          o.layout ??
          (before != null && before.layout.length == panels.length
              ? before.layout
              : o.defaultLayout?.length == panels.length
              ? o.defaultLayout
              : null),
      vertical: o.vertical,
      disabled: o.disabled,
      step: o.step,
      largeStep: o.largeStep,
      controlled: o.layout != null,
      autoSaveId: o.autoSaveId,
      storage: o.storage,
      onChange: (change) => _context.options.onLayoutChange?.call(change),
      onCommit: (change) => _context.options.onLayoutCommit?.call(change),
    );
    _owned = created;
    _use(created);
  }

  /// Rebuilds an owned controller's panels from the mounted panel parts.
  void syncPanels() {
    if (!_context.mounted || options.controller != null) return;
    final panels = _panels();
    final owned = _owned;
    if (owned == null) {
      _create();
      return;
    }
    final current = owned.panels;
    if (current.length == panels.length &&
        [
          for (var i = 0; i < panels.length; i++)
            _samePanel(current[i], panels[i]),
        ].every((same) => same)) {
      return;
    }
    if (panels.isEmpty ||
        panels.map((p) => p.id).toSet().length != panels.length) {
      return;
    }
    final measured = _space?.call();
    owned.replacePanels(
      panels,
      layout: options.layout?.length == panels.length ? options.layout : null,
      space: measured?.space,
      rem: measured?.rem,
    );
  }

  void _schedule() {
    if (_syncing) return;
    _syncing = true;
    scheduleMicrotask(() {
      _syncing = false;
      syncPanels();
    });
  }

  ResizablePanel _panelOf(Map<String, Object?> props) => ResizablePanel(
    props['id'] as String? ?? '',
    initial: _size(props['defaultSize']),
    min: _size(props['minSize']),
    max: _size(props['maxSize']),
    collapsible: props['collapsible'] == true,
    collapsed: _size(props['collapsedSize']),
  );

  PrimitivePartBinding _bindPanel(Map<String, Object?> props) {
    final entry = _Registered(_panelOf(props));
    _registered.add(entry);
    _schedule();
    var bound = true;
    return (
      update: (props) {
        final next = _panelOf(props);
        if (_samePanel(next, entry.panel)) return;
        entry.panel = next;
        _schedule();
      },
      dispose: () {
        if (!bound) return;
        bound = false;
        _registered.remove(entry);
        _schedule();
      },
    );
  }

  ResizablePanelState _panel(ResizablePanelProps props) {
    final c = _controller;
    final index = c?.panels.indexWhere((p) => p.id == props.id) ?? -1;
    final laid = c != null && index >= 0 && c.hasLayout;
    return (
      id: props.id,
      index: index,
      size: laid ? c.layout[index] : null,
      basis: props.defaultSize,
      collapsed: c != null && index >= 0 && c.isCollapsed(index),
    );
  }

  ResizableHandleState _handle(int index) {
    final c = _controller;
    final usable = c != null && index >= 0 && index < c.panels.length - 1;
    final bounds = usable ? c.bounds(index) : (min: 0.0, max: 0.0);
    final disabled = !usable || c.locked(index) || _context.formDisabled;
    return (
      index: index,
      vertical: c?.vertical ?? options.vertical,
      disabled: disabled,
      dragging: c?.dragging == index,
      controls: usable ? c.panels[index].id : null,
      value: usable ? c.layout[index] : 0,
      min: bounds.min,
      max: bounds.max,
      start: () => !disabled && _context.mounted && c.beginDrag(index),
      drag: (offset, {rtl = false}) =>
          _context.mounted && c != null && c.drag(offset, rtl: rtl),
      end: () => c?.end(),
      key: (key, {shift = false, rtl = false}) =>
          !disabled &&
          _context.mounted &&
          c.key(index, key, shift: shift, rtl: rtl),
      toggle: () => !disabled && _context.mounted && c.toggle(index),
    );
  }
}

final resizablePrimitive =
    PrimitiveDefinition<
      SdkResizableOptions,
      List<double>,
      ResizableApi,
      ResizableParts
    >(
      name: 'resizable',
      schema: primitiveSchemas['resizable']!,
      initial: (options) =>
          options.controller?.layout ??
          options.layout ??
          options.defaultLayout ??
          const [],
      api: ResizableApi._,
      bindings: (api) => {'panel': api._bindPanel},
      parts: (context, api) => (
        root: PrimitiveSlot<void, ResizableRootState>(
          (_) => (
            vertical: api.controller?.vertical ?? api.options.vertical,
            disabled:
                (api.controller?.disabled ?? api.options.disabled) ||
                context.formDisabled,
            hasLayout: api.controller?.hasLayout ?? false,
            measure: (space, {rem = 16}) =>
                api.controller?.measure(space, rem: rem),
          ),
        ),
        panel: PrimitiveSlot<ResizablePanelProps, ResizablePanelState>(
          api._panel,
        ),
        handle: PrimitiveSlot<int, ResizableHandleState>(api._handle),
      ),
    );
