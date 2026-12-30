import 'dart:async';

import '../ui_sdk_core.dart'
    show TabChangeReason, TabsActivation, TabsController, TabsOrientation;
import 'controller.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

class SdkTabsOptions {
  /// Renders [controller]'s selection, orientation, activation and looping.
  /// The rendered tabs replace its tabs, in rendered order.
  const SdkTabsOptions({required TabsController this.controller, this.id})
    : value = null,
      defaultValue = null,
      onValueChange = null,
      orientation = TabsOrientation.horizontal,
      activation = TabsActivation.automatic,
      loop = true,
      hiddenUntilFound = false;

  /// Creates tabs for each mount. A non-null [value] gives ownership of the
  /// selection to the caller.
  const SdkTabsOptions.declarative({
    this.value,
    this.defaultValue,
    this.onValueChange,
    this.orientation = TabsOrientation.horizontal,
    this.activation = TabsActivation.automatic,
    this.loop = true,
    this.hiddenUntilFound = false,
    this.id,
  }) : controller = null;

  final TabsController? controller;
  final String? value, defaultValue;
  final void Function(ValueChange<String?, TabChangeReason>)? onValueChange;
  final TabsOrientation orientation;
  final TabsActivation activation;
  final bool loop;

  /// Whether closed panels stay searchable and open when the browser finds
  /// text in them. A panel can override it.
  final bool hiddenUntilFound;

  /// The prefix of the ids that link each tab to its panel.
  final String? id;
}

/// A tab panel. It is present while its tab is selected, or always when it
/// is kept mounted or hidden until found.
class TabPanelProps {
  const TabPanelProps(
    this.value, {
    this.keepMounted = false,
    this.hiddenUntilFound,
  });
  final String value;
  final bool keepMounted;
  final bool? hiddenUntilFound;
}

typedef TabsRootState = ({String? value, TabsOrientation orientation});
typedef TabListState = ({
  TabsOrientation orientation,
  TabsActivation activation,
});

/// One tab. Call [press] for a click, [navigate] for arrow, Home and End
/// keys, and [didFocus] when the tab receives focus. Disabled tabs stay
/// focusable but cannot be selected.
typedef TabState = ({
  bool selected,
  bool disabled,
  bool tabStop,
  String? id,
  String? controls,
  bool Function([Object? event]) press,
  bool Function(String key, {bool rtl}) navigate,
  void Function() didFocus,
});
typedef TabIconState = ({bool mirror});
typedef TabIndicatorState = ({
  String? value,
  TabsOrientation orientation,
  bool followHover,
});

/// A panel. [reveal] selects it, for example when the browser finds text in
/// a panel that is hidden until found.
typedef TabPanelState = ({
  bool selected,
  bool present,
  bool hiddenUntilFound,
  String? id,
  String? labelledBy,
  bool Function() reveal,
});

typedef TabsParts = ({
  PrimitiveSlot<void, TabsRootState> root,
  PrimitiveSlot<void, TabListState> list,
  PrimitiveSlot<String, TabState> tab,
  PrimitiveSlot<bool, TabIconState> tabIcon,
  PrimitiveSlot<bool, TabIndicatorState> indicator,
  PrimitiveSlot<TabPanelProps, TabPanelState> panel,
});

class TabsApi {
  TabsApi._(this._context) {
    SdkTabsOptions? previous;
    void Function()? detach;
    void sync() {
      final now = value, from = _seen;
      _seen = now;
      // A change from outside select, like an arrow key or a supplied
      // controller, is handled as select would handle it.
      if (now != from && !_selecting && from != null) {
        if (currentChangeSource == ChangeSource.agent) {
          if (from != _agentOn) _kept.add(from);
          _agentOn = now;
        } else {
          _kept.remove(from);
          _agentOn = null;
        }
      }
      if (!_context.setState(value)) _context.notifyListeners();
    }

    void bind(SdkTabsOptions options) {
      final old = previous;
      previous = options;
      final supplied = options.controller;
      final replace =
          old == null ||
          !identical(old.controller, supplied) ||
          supplied == null &&
              ((old.value == null) != (options.value == null) ||
                  old.orientation != options.orientation ||
                  old.activation != options.activation ||
                  old.loop != options.loop);
      if (replace) {
        detach?.call();
        final selected = old == null ? null : value;
        _controller =
            supplied ??
            TabsController(
              const [],
              orientation: options.orientation,
              activation: options.activation,
              loop: options.loop,
              controlled: options.value != null,
              onChange: (change) =>
                  _context.options.onValueChange?.call(change),
            );
        _synced = supplied != null;
        detach = _context.listenTo(controller, sync);
        if (supplied == null) {
          _syncTabs(keep: options.value ?? selected);
        }
      } else if (supplied == null) {
        if (options.value case final next?) {
          final left = value;
          if (next != left) {
            // Any value but the one an agent asked for is the app's or a
            // person's, so the panel it leaves is no longer kept.
            if (next != _agentOn) {
              if (left != null) _kept.remove(left);
              _agentOn = null;
            }
            _selecting = true;
            try {
              controller.syncSelection(next);
            } finally {
              _selecting = false;
            }
          }
        }
      }
      sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      detach?.call();
      _items.clear();
      _confirms.clear();
      _kept.clear();
      _order = null;
      _focus = null;
      _label = null;
    });
  }

  final PrimitiveContext<SdkTabsOptions, String?> _context;
  late TabsController _controller;
  TabsController get controller => _controller;

  /// Whether the controller holds the rendered tabs yet.
  bool _synced = false;
  final _items = <String, bool>{};

  /// What a person must approve before an agent selects a tab, from the
  /// tab's `confirm` property, like a tab inside `data-agent-confirm`.
  final _confirms = <String, String>{};

  /// Panels an agent's change left. They stay present, so what a person
  /// typed there survives until a person leaves the tab.
  final _kept = <String>{};
  String? _agentOn, _seen;
  bool _selecting = false;

  /// The panels an agent's change left, which stay present.
  Iterable<String> get kept => List.unmodifiable(_kept);
  Iterable<String> Function()? _order;
  void Function(String value)? _focus;
  String? Function(String value)? _label;

  /// The renderer supplies the mounted tabs' values in rendered order.
  void bindItemOrder(Iterable<String> Function() read) {
    if (_context.mounted) _order = read;
  }

  /// The renderer focuses the tab with this value.
  void bindFocusHandler(void Function(String value) focus) {
    if (_context.mounted) _focus = focus;
  }

  void Function(String value)? _follow;
  String? _following;

  /// The renderer clicks the tab with this value when it is a link, so a
  /// router sees the navigation.
  void bindFollowHandler(void Function(String value) follow) {
    if (_context.mounted) _follow = follow;
  }

  // An agent follows a link tab once its change went through: a refused one
  // clicks nothing.
  bool _agentSelect(String next) {
    if (!setValue(next)) return false;
    if (currentChangeSource == ChangeSource.agent) {
      _following = next;
      try {
        _follow?.call(next);
      } finally {
        _following = null;
      }
    }
    return true;
  }

  bool Function(String value)? _hiddenItem;
  String? Function(String value)? _itemMark;

  /// Leaves out the tabs agents may not see, by the renderer's marks. [confirm]
  /// reads what a person must approve before a step takes one out.
  void bindItemPrivacy(
    bool Function(String value) isPrivate, {
    String? Function(String value)? confirm,
  }) {
    if (!_context.mounted) return;
    _hiddenItem = isPrivate;
    _itemMark = confirm;
  }

  bool Function(String value)? _inertItem;

  /// The renderer says which tabs take no input on the page, like one in an
  /// inert tab list. An agent can't select those.
  void bindItemInert(bool Function(String value) isInert) {
    if (_context.mounted) _inertItem = isInert;
  }

  bool _isPrivate(String value) => _hiddenItem?.call(value) == true;

  /// What the selected item needs approved as a [step] replaces it, when
  /// [_choices] leaves it out.
  Iterable<String?> _stepConfirms(AgentStep step) sync* {
    final held = value;
    if (step.action != 'setValue' ||
        held == null ||
        step.arguments.firstOrNull == held ||
        !_isPrivate(held)) {
      return;
    }
    yield _itemMark?.call(held) ?? _confirms[held];
  }

  /// Supplies each tab's visible name for agents.
  void bindItemLabels(String? Function(String value) label) {
    if (_context.mounted) _label = label;
  }

  List<String> _rendered = const [];
  void _readOrder() {
    if (_order case final read?) _rendered = List.unmodifiable(read());
  }

  /// The mounted tabs in rendered order, as of the last change or key press.
  List<String> get items {
    final ordered = <String>[
      for (final value in _rendered)
        if (_items.containsKey(value)) value,
    ];
    final seen = ordered.toSet();
    return [...ordered, ..._items.keys.where(seen.add)];
  }

  bool isEnabled(String value) =>
      _items[value] == false && !controller.disabled.contains(value);

  /// The selected tab. Before the tabs register, as in a server render, the
  /// default or the first enabled tab that has registered so far, so panels
  /// should resolve in parts built after the tabs.
  String? get value {
    if (_synced) return controller.selected;
    final options = _context.options;
    final wanted = options.value ?? options.defaultValue;
    if (wanted != null && isEnabled(wanted)) return wanted;
    return options.value != null ? null : items.where(isEnabled).firstOrNull;
  }

  /// The tab that takes focus when the list is entered.
  String? get tabStop {
    if (_synced && items.contains(controller.focused)) {
      return controller.focused;
    }
    return value ?? items.where(isEnabled).firstOrNull;
  }

  String? tabId(String value) => switch (_context.options.id) {
    final id? => '$id-tab-${Uri.encodeComponent(value)}',
    null => null,
  };
  String? panelId(String value) => switch (_context.options.id) {
    final id? => '$id-panel-${Uri.encodeComponent(value)}',
    null => null,
  };

  /// Moves focus to the tab stop.
  void focus() {
    if (!_context.mounted) return;
    _readOrder();
    _syncTabs();
    if (tabStop case final stop?) _focus?.call(stop);
  }

  bool setValue(
    String? next, {
    TabChangeReason reason = TabChangeReason.imperative,
  }) {
    if (!_context.mounted) return false;
    _syncTabs();
    final from = value;
    final leaves = from != null && from != next;
    final agent = currentChangeSource == ChangeSource.agent;
    final was = _agentOn;
    // Kept before the change, so the panel is never absent in between.
    final keeps = leaves && agent && from != was && _kept.add(from);
    _agentOn = agent ? next : null;
    bool accepted;
    _selecting = true;
    try {
      accepted = controller.select(next, reason: reason);
    } finally {
      _selecting = false;
    }
    _seen = value;
    if (!accepted) {
      _agentOn = was;
      if (keeps) {
        _kept.remove(from);
        _context.notifyListeners();
      }
      return false;
    }
    if (leaves && !agent) _kept.remove(from);
    return true;
  }

  /// Puts the rendered tabs into the controller and repairs its selection.
  void _syncTabs({String? keep}) {
    if (!_context.mounted) return;
    final tabs = items;
    final disabled = {
      for (final entry in _items.entries)
        if (entry.value) entry.key,
    };
    final owned = _context.options.controller == null;
    // An empty list waits for the first tabs to register.
    if (tabs.isEmpty && (!owned || !_synced)) return;
    final same =
        _synced &&
        tabs.length == controller.values.length &&
        tabs.indexed.every((e) => controller.values[e.$1] == e.$2) &&
        (!owned ||
            controller.disabled.length == disabled.length &&
                controller.disabled.containsAll(disabled));
    if (same) return;
    final wanted = keep ?? value;
    controller.replaceTabs(
      tabs,
      disabled: owned
          ? disabled
          : {...disabled, ...controller.disabled.where(tabs.contains)},
    );
    _synced = true;
    if (owned) {
      final options = _context.options;
      if (options.value case final value?) {
        controller.syncSelection(value);
      } else if (controller.selected == null) {
        final first = controller.values
            .where((v) => !controller.disabled.contains(v))
            .firstOrNull;
        controller.syncSelection(
          wanted != null && isEnabled(wanted) ? wanted : first,
        );
      }
    }
  }

  bool _navigate(String from, String key, {bool rtl = false}) {
    if (!_context.mounted) return false;
    _readOrder();
    _syncTabs();
    final move = controller.movementForKey(key, rtl: rtl);
    if (move == null) return false;
    controller.didFocus(from);
    if (controller.move(move) case final next?) _focus?.call(next);
    return true;
  }

  bool _pending = false;
  void _itemsChanged() {
    if (_pending) return;
    _pending = true;
    // Tabs register while the renderer builds the list.
    scheduleMicrotask(() {
      _pending = false;
      if (!_context.mounted) return;
      _readOrder();
      _syncTabs();
      if (!_context.setState(value)) _context.notifyListeners();
    });
  }

  PrimitivePartBinding _bindTab(Map<String, Object?> props) {
    if (!_context.mounted) throw StateError('The tabs are disposed.');
    String read(Map<String, Object?> values) {
      final value = values['value'];
      if (value is! String || value.isEmpty) {
        throw ArgumentError('A tab needs a nonempty value.');
      }
      return value;
    }

    var key = read(props);
    if (_items.containsKey(key)) {
      throw ArgumentError('Tab values must be unique: $key.');
    }
    _items[key] = props['disabled'] == true;
    if (props['confirm'] case final String confirm) _confirms[key] = confirm;
    _itemsChanged();
    return (
      update: (next) {
        if (!_context.mounted || !_items.containsKey(key)) return;
        final value = read(next), off = next['disabled'] == true;
        final confirm = next['confirm'];
        _confirms.remove(key);
        if (confirm is String) _confirms[value] = confirm;
        if (value == key && _items[key] == off) return;
        if (value != key && _items.containsKey(value)) {
          throw ArgumentError('Tab values must be unique: $value.');
        }
        _items.remove(key);
        key = value;
        _items[key] = off;
        _itemsChanged();
      },
      dispose: () {
        _confirms.remove(key);
        if (!_context.mounted || _items.remove(key) == null) return;
        _itemsChanged();
      },
    );
  }

  TabState _tab(String item) => (
    selected: value == item,
    disabled: !isEnabled(item),
    tabStop: tabStop == item,
    id: tabId(item),
    controls: panelId(item),
    press: ([_]) =>
        _context.mounted &&
        isEnabled(item) &&
        // The link's own click, while an agent's change follows it.
        (_following == item ||
            setValue(item, reason: TabChangeReason.itemPress)),
    navigate: (key, {rtl = false}) => _navigate(item, key, rtl: rtl),
    didFocus: () {
      if (_context.mounted && _synced) controller.didFocus(item);
    },
  );

  TabPanelState _panel(TabPanelProps props) {
    final selected = value == props.value;
    final untilFound =
        props.hiddenUntilFound ?? _context.options.hiddenUntilFound;
    return (
      selected: selected,
      present:
          selected ||
          props.keepMounted ||
          untilFound ||
          _kept.contains(props.value),
      hiddenUntilFound: untilFound,
      id: panelId(props.value),
      labelledBy: tabId(props.value),
      reveal: () =>
          _context.mounted &&
          (value == props.value ||
              setValue(props.value, reason: TabChangeReason.findInPage)),
    );
  }

  Iterable<AgentItem> _choices() => [
    for (final item in items)
      if (!_isPrivate(item))
        AgentItem(
          item,
          _label?.call(item) ?? item,
          disabled: !isEnabled(item) || _inertItem?.call(item) == true,
          confirm: _confirms[item],
        ),
  ];

  AgentPlaces _places() => AgentPlaces.choices(
    items: _choices(),
    read: () => value,
    open: setValue,
    restore: (saved) => saved is String && (value == saved || setValue(saved)),
  );

  Map<String, AgentMethod> _actions() => {
    'setValue': (args) {
      if (args.length != 1 || args.single is! String) return false;
      final item = AgentItem.resolve(_choices(), args.single as String);
      if (item == null || item.disabled) return false;
      return value == item.value ||
          _agentSelect(item.value) && value == item.value;
    },
  };
}

final tabsPrimitive =
    PrimitiveDefinition<SdkTabsOptions, String?, TabsApi, TabsParts>(
      name: 'tabs',
      schema: primitiveSchemas['tabs']!,
      controlled: (options) => {'value': (options.value, options.defaultValue)},
      initial: (options) =>
          options.controller?.selected ?? options.value ?? options.defaultValue,
      api: TabsApi._,
      bindings: (api) => {'tab': api._bindTab},
      observedKey: 'value',
      restore: (api, value) =>
          value is String &&
          // The app and a person can undo what an agent may not see.
          !(currentChangeSource == ChangeSource.agent &&
              api._isPrivate(value)) &&
          api.isEnabled(value) &&
          api._agentSelect(value),
      agentActions: (_, api) => api._actions(),
      agentItems: (_, api) => api._choices(),
      agentStepConfirms: (api, step) => api._stepConfirms(step),
      agentPlaces: (_, api) => api._places(),
      parts: (context, api) => (
        root: PrimitiveSlot<void, TabsRootState>(
          (_) => (value: api.value, orientation: api.controller.orientation),
        ),
        list: PrimitiveSlot<void, TabListState>(
          (_) => (
            orientation: api.controller.orientation,
            activation: api.controller.activation,
          ),
        ),
        tab: PrimitiveSlot<String, TabState>(api._tab),
        tabIcon: PrimitiveSlot<bool, TabIconState>(
          (mirror) => (mirror: mirror),
        ),
        indicator: PrimitiveSlot<bool, TabIndicatorState>(
          (followHover) => (
            value: api.value,
            orientation: api.controller.orientation,
            followHover: followHover,
          ),
        ),
        panel: PrimitiveSlot<TabPanelProps, TabPanelState>(api._panel),
      ),
    );
