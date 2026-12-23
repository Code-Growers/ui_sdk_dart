import 'dart:async';
import 'dart:math' as math;

import 'attrs.dart' show idPart;
import 'list_data.dart';
import 'list_input_step.dart';
import 'primitive.dart';
import 'text_match.dart';
import 'typeahead.dart';

/// Where `createListbox` keeps focus. [real] moves focus to the highlighted
/// option. [virtual] keeps it where it is, like in an input that points
/// `aria-activedescendant` at [ListboxBehavior.activeId].
enum ListboxFocus { real, virtual }

/// The first or last option, for [ListboxBehavior.moveTo].
enum ListboxEdge { first, last }

/// What `onHighlight` receives besides the key: the option's [index] among
/// those that match, for a virtualizer to scroll to, -1 when nothing is
/// highlighted, and the [event] behind it, if any.
typedef ListHighlightDetails = ({int index, Object? event});

/// How a query narrows a list. Mirrors upstream's `ListFilter`: a mode,
/// `false` ([ListFilter.none]) for results a server already filtered, or a
/// function whose score above 0 keeps and ranks an item, best first.
final class ListFilter<T> {
  /// Keeps items whose label or keywords contain the query.
  const ListFilter.contains() : mode = ListFilterMode.contains, score = null;

  /// Keeps items whose label or keywords start with the query.
  const ListFilter.startsWith()
    : mode = ListFilterMode.startsWith,
      score = null;

  /// Keeps every item.
  const ListFilter.none() : mode = null, score = null;

  /// Decides for itself: 0 hides an item, and a higher score ranks it first.
  const ListFilter.score(
    num Function(ListItem<T> item, String query) this.score,
  ) : mode = null;

  final ListFilterMode? mode;
  final num Function(ListItem<T> item, String query)? score;

  /// How well [item] matches [query]: 0 hides it.
  num scoreOf(ListItem<T> item, String query) {
    if (query.trim().isEmpty) return 1;
    if (score case final score?) return math.max(0, score(item, query));
    final mode = this.mode;
    if (mode == null) return 1;
    final needle = foldText(query.trim());
    return needle.isEmpty ||
            itemMatchesNeedle(
              item.label,
              item.keywords,
              needle,
              startsWith: mode == ListFilterMode.startsWith,
            )
        ? 1
        : 0;
  }
}

/// An option as `createListbox` sees it: its [key] and what its part's
/// newest render describes. Without `items`, [label], [keywords] and
/// [disabled] describe the option.
final class ListboxOption {
  const ListboxOption(
    this.key, {
    this.value,
    this.label,
    this.keywords = const [],
    this.disabled = false,
  });

  /// Reads a part's props: its key is its `id`, else its `value`.
  factory ListboxOption.fromProps(Map<String, Object?> props) {
    final value = props['value'];
    return ListboxOption(
      (props['id'] ?? value ?? '').toString(),
      value: value,
      label: props['label'] as String?,
      keywords: switch (props['keywords']) {
        final List<Object?> words => [for (final word in words) '$word'],
        _ => const [],
      },
      disabled: props['disabled'] == true,
    );
  }

  final String key;
  final Object? value;
  final String? label;
  final List<String> keywords;
  final bool disabled;
}

/// An option's state, for renderers that don't write DOM attributes.
typedef ListboxOptionState = ({
  String id,
  bool highlighted,
  bool disabled,
  int? tabIndex,
});

/// The id of an option's element: an item's from its key, or a built-in
/// option's, like a select-all option, from its name.
String listboxOptionId(String id, String key) {
  if (!key.startsWith('\u0000')) return '$id-option-${idPart(key)}';
  return '$id-${key.substring(1).replaceAll(RegExp(r'[^\w-]'), '-')}';
}

/// Best first, keeping the order of equal scores.
int _byScore(num aScore, int aIndex, num bScore, int bIndex) =>
    aScore == bScore ? aIndex.compareTo(bIndex) : bScore.compareTo(aScore);

/// Data filtered by a scoring function, best first. Groups keep their items
/// together, ranked within, at the place of their best item. Separators stay
/// only while nothing moved out of the sections they divide.
List<ListEntry<T>> rankListData<T>(
  List<ListEntry<T>> data,
  String query,
  num Function(ListItem<T> item, String query) score,
) {
  if (query.trim().isEmpty) return data;
  num scoreOf(ListItem<T> item) => math.max(0, score(item, query));
  final ranked =
      <({ListEntry<T> entry, num score, int index, ListEntry<T>? separator})>[];
  var ordered = true;
  num previous = double.infinity;
  ListEntry<T>? separator;
  void keep(ListEntry<T> entry, num score) {
    if (score > previous) ordered = false;
    previous = score;
    ranked.add((
      entry: entry,
      score: score,
      index: ranked.length,
      separator: ranked.isEmpty ? null : separator,
    ));
    separator = null;
  }

  for (final entry in data) {
    switch (entry) {
      case ListSeparator<T>():
        separator = entry;
      case ListGroup<T>(:final label, :final items):
        final scored = <({ListItem<T> item, num score, int index})>[];
        var groupOrdered = true;
        num groupPrevious = double.infinity;
        for (final item in items) {
          final s = scoreOf(item);
          if (s <= 0) continue;
          if (s > groupPrevious) groupOrdered = false;
          groupPrevious = s;
          scored.add((item: item, score: s, index: scored.length));
        }
        if (scored.isEmpty) continue;
        if (!groupOrdered) {
          scored.sort((a, b) => _byScore(a.score, a.index, b.score, b.index));
        }
        keep(
          ListGroup<T>(label, [for (final row in scored) row.item]),
          scored.first.score,
        );
      case ListItem<T>():
        final s = scoreOf(entry);
        if (s > 0) keep(entry, s);
    }
  }
  if (!ordered) {
    ranked.sort((a, b) => _byScore(a.score, a.index, b.score, b.index));
    return [for (final row in ranked) row.entry];
  }
  return [
    for (final row in ranked) ...[
      if (row.separator case final separator?) separator,
      row.entry,
    ],
  ];
}

class _Registered {
  _Registered(this.option);
  ListboxOption option;
}

/// A highlight that moves through options with the keys, the way the
/// WAI-ARIA listbox and combobox patterns ask, and options filtered and
/// ranked by a query. Port of upstream's `createListbox`.
///
/// Call [createListbox] once in a primitive's `api`, keep the behavior on the
/// api, and wire the option slot: [shows] for its presence, [attrs] or
/// [optionState] for its render, [keydown] for its keys, and [bind] as the
/// option slot's part binder, so mounted options register.
///
/// With [ListboxFocus.virtual], the element that keeps focus calls [keydown]
/// and sets `aria-activedescendant` to [activeId]. Choosing an option is the
/// host's.
class ListboxBehavior<S, T> {
  ListboxBehavior._(
    this._context, {
    required String Function() id,
    required String? Function(S state) read,
    required S Function(S state, String? key) write,
    required this.focus,
    List<ListEntry<T>> Function()? items,
    String Function()? query,
    ListFilter<T> Function()? filter,
    bool Function()? loop,
    void Function(String? key, ListHighlightDetails details)? onHighlight,
    void Function()? onEnd,
  }) : _id = id,
       _read = read,
       _write = write,
       _items = items,
       _query = query ?? (() => ''),
       _filter = filter,
       _onHighlight = onHighlight,
       _onEnd = onEnd {
    _navigator = ListNavigator<T>(
      data: () => _reachable(highlighted()),
      mode: null,
      loop: loop ?? () => true,
      skipDisabled: true,
    );
  }

  final PrimitiveContext<dynamic, S> _context;
  final String Function() _id;
  final String? Function(S state) _read;
  final S Function(S state, String? key) _write;
  final ListboxFocus focus;
  final List<ListEntry<T>> Function()? _items;
  final String Function() _query;
  final ListFilter<T> Function()? _filter;
  final _contains = ListFilter<T>.contains();
  ListFilter<T> _filterNow() => _filter?.call() ?? _contains;
  final void Function(String? key, ListHighlightDetails details)? _onHighlight;
  final void Function()? _onEnd;
  late final ListNavigator<T> _navigator;
  final _typeahead = Typeahead();

  /// Mounted options by key, in the order they registered.
  final _registry = <String, _Registered>{};
  List<String> Function()? _order;
  void Function(String key)? _focusOption;
  void Function()? _focusList;

  /// The end [moveTo] placed the highlight at, which it keeps while options
  /// mount after a query change, until anything else moves it.
  ListboxEdge? _placed;
  bool _queued = false;

  ({
    List<ListEntry<T>> data,
    String query,
    ListFilter<T> filter,
    List<ListEntry<T>> list,
  })?
  _visibleMemo;

  bool get _real => focus == ListboxFocus.real;

  /// The highlighted option's key.
  String? highlighted([S? state]) => _read(state ?? _context.state);

  /// Reads the keys of the mounted options in display order, the way the DOM
  /// orders upstream's registry. Without it, options keep the order they
  /// registered in.
  void bindOrder(List<String> Function() order) => _order = order;

  /// Moves focus for [ListboxFocus.real]: [option] to the element of an
  /// option the highlight reached, and [list] back to the list when the
  /// focused option left it. [list] runs only when the highlighted option
  /// left for good, and should check that focus fell to the page. Focus the
  /// option without scrolling; [bindReveal] scrolls.
  void bindFocus({void Function(String key)? option, void Function()? list}) {
    _focusOption = option;
    _focusList = list;
  }

  /// Scrolls the element of an option the highlight reached into the list's
  /// view. A highlight from the pointer leaves the list's scroll where it is:
  /// the pointer is already on the option, and scrolling would fight a wheel
  /// that moves options under it.
  void bindReveal(void Function(String key)? reveal) => _reveal = reveal;
  void Function(String key)? _reveal;

  void _set(String? key) {
    if (!_context.mounted) return;
    _context.setState(_write(_context.state, key));
  }

  List<ListEntry<T>>? _visibleData() {
    final data = _items?.call();
    if (data == null) return null;
    final query = _query();
    final filter = _filterNow();
    final memo = _visibleMemo;
    if (memo != null &&
        identical(memo.data, data) &&
        memo.query == query &&
        identical(memo.filter, filter)) {
      return memo.list;
    }
    final list = switch (filter) {
      ListFilter(score: final score?) => rankListData(data, query, score),
      ListFilter(mode: final mode?) => filterListData(data, query, mode: mode),
      _ => data,
    };
    _visibleMemo = (data: data, query: query, filter: filter, list: list);
    return list;
  }

  List<_Registered> _ordered() {
    final registered = _registry.values.toList();
    final order = _order?.call();
    if (order == null) return registered;
    final position = {for (final (i, key) in order.indexed) key: i};
    final indexed = registered.indexed.toList()
      ..sort((a, b) {
        final pa = position[a.$2.option.key] ?? order.length + a.$1;
        final pb = position[b.$2.option.key] ?? order.length + b.$1;
        return pa.compareTo(pb);
      });
    return [for (final (_, entry) in indexed) entry];
  }

  ListItem<T> _composedItem(ListboxOption option) => ListItem<T>(
    option.key,
    option.label ?? (option.value is String ? option.value as String : ''),
    value: option.value is T ? option.value as T : null,
    keywords: option.keywords,
    disabled: option.disabled,
  );

  /// The options a user can move through, in order: data items that match,
  /// or mounted options that match.
  List<ListItem<T>> _entries() {
    final visible = _visibleData();
    if (visible != null) {
      return [
        for (final (:item, group: _) in flattenListData(visible))
          // A data item is disabled by its data, or by its rendered option.
          _registry[item.key]?.option.disabled == true && !item.disabled
              ? ListItem<T>(
                  item.key,
                  item.label,
                  value: item.value,
                  keywords: item.keywords,
                  disabled: true,
                )
              : item,
      ];
    }
    final query = _query();
    final filter = _filterNow();
    return [
      for (final entry in _ordered())
        if (_composedItem(entry.option) case final item
            when filter.scoreOf(item, query) > 0)
          item,
    ];
  }

  bool Function(String key)? _hides;

  /// Tells which mounted options the page hides, which the keys skip. A list
  /// that isn't showing, like a closed popup's, should hide none.
  void bindHidden(bool Function(String key)? hides) => _hides = hides;

  List<ListItem<T>> _reachable(String? from) {
    final hides = _hides;
    if (hides == null) return _entries();
    return [
      for (final item in _entries())
        if (item.key == from || !hides(item.key)) item,
    ];
  }

  bool _inData(String key) => switch (_items?.call()) {
    final data? => flattenListData(data).any((flat) => flat.item.key == key),
    null => false,
  };

  String? _stepKey(int step, {ListboxEdge? edge}) {
    _navigator.highlighted = highlighted();
    return _navigator.stepKey(
      step,
      first: edge == ListboxEdge.first,
      last: edge == ListboxEdge.last,
    );
  }

  void _highlight(
    String? key, {
    bool moveFocus = true,
    Object? event,
    bool pointer = false,
  }) {
    if (!_context.mounted) return;
    _set(key);
    if (_onHighlight != null || _onEnd != null) {
      final list = _entries();
      final index = key == null
          ? -1
          : list.indexWhere((item) => item.key == key);
      _onHighlight?.call(key, (index: index, event: event));
      if (_onEnd case final onEnd? when index != -1) {
        // Skipped options at the end can't be reached, so the last one left counts.
        var last = list.length - 1;
        while (last > 0 &&
            (list[last].disabled || (_hides?.call(list[last].key) ?? false))) {
          last--;
        }
        if (index == last) onEnd();
      }
    }
    if (key != null && moveFocus && _registry.containsKey(key)) {
      if (_real) _focusOption?.call(key);
      if (!pointer) _reveal?.call(key);
    }
  }

  // An empty list highlights nothing, so Enter and aria-activedescendant
  // never reach an option the query hid.
  void _place(int step, {ListboxEdge? edge, Object? event}) {
    final key = _stepKey(step, edge: edge);
    if (key != highlighted()) _highlight(key, event: event);
  }

  void _registered() {
    if (_placed == null || _queued) return;
    _queued = true;
    scheduleMicrotask(() {
      _queued = false;
      if (_placed case final edge? when _context.mounted) {
        _place(0, edge: edge);
      }
    });
  }

  void Function() _register(_Registered entry) {
    final key = entry.option.key;
    _registry.remove(key);
    _registry[key] = entry;
    _registered();
    // A highlighted option that mounts late, like in a virtualized list, takes focus.
    if (_real && highlighted() == key) {
      scheduleMicrotask(() {
        if (_context.mounted &&
            highlighted() == key &&
            identical(_registry[key], entry)) {
          _focusOption?.call(key);
        }
      });
    }
    return () {
      if (!identical(_registry[key], entry)) return;
      _registry.remove(key);
      _registered();
      scheduleMicrotask(() => _left(key));
    };
  }

  // An option that left the list for good takes the highlight with it. Focus
  // that went with it returns to the list, so the keys keep working. An
  // option still in the data only scrolled out of a virtualized list.
  void _left(String key) {
    if (!_context.mounted ||
        _registry.containsKey(key) ||
        _inData(key) ||
        highlighted() != key) {
      return;
    }
    _set(null);
    _onHighlight?.call(null, (index: -1, event: null));
    if (_real) _focusList?.call();
  }

  /// Joins a mounted option. Use it as the option slot's part binder: it
  /// registers the option with its props and follows their changes.
  PrimitivePartBinding bind(Map<String, Object?> props) {
    final entry = _Registered(ListboxOption.fromProps(props));
    var unregister = _register(entry);
    var bound = true;
    return (
      update: (props) {
        if (!bound) return;
        final next = ListboxOption.fromProps(props);
        final rekeyed = next.key != entry.option.key;
        if (rekeyed) unregister();
        entry.option = next;
        if (rekeyed) unregister = _register(entry);
      },
      dispose: () {
        if (!bound) return;
        bound = false;
        unregister();
      },
    );
  }

  /// Focus that lands on an option another way, like Tab or a press, moves
  /// the highlight there. Renderers call it from the option's focus event.
  void focused(String key) {
    if (!_real || !_context.mounted || highlighted() == key) return;
    _placed = null;
    _highlight(key, moveFocus: false);
  }

  /// An option's attributes: its `id`, `data-highlighted` and
  /// `aria-disabled`, with `tabindex` for real focus.
  Map<String, String> attrs(ListboxOption option, [S? state]) => {
    'id': listboxOptionId(_id(), option.key),
    if (_real) 'tabindex': '-1',
    if (highlighted(state) == option.key) 'data-highlighted': '',
    if (option.disabled) 'aria-disabled': 'true',
  };

  /// What [attrs] says, typed.
  ListboxOptionState optionState(ListboxOption option, [S? state]) => (
    id: listboxOptionId(_id(), option.key),
    highlighted: highlighted(state) == option.key,
    disabled: option.disabled,
    tabIndex: _real ? -1 : null,
  );

  /// The id of the highlighted option, for `aria-activedescendant` with
  /// virtual focus.
  String? activeId([S? state]) => switch (highlighted(state)) {
    final key? => listboxOptionId(_id(), key),
    null => null,
  };

  /// Moves the highlight for the arrows, PageUp and PageDown, and with real
  /// focus also Home, End and typing an option's name. Returns whether it
  /// handled the key, so the renderer prevents its default.
  bool keydown(
    String key, {
    bool meta = false,
    bool control = false,
    bool alt = false,
    bool shift = false,
    bool apple = false,
    Object? event,
  }) {
    if (!_context.mounted) return false;
    final current = highlighted();
    String? to;
    if (_real && (key == 'Home' || key == 'End')) {
      to = _stepKey(
        0,
        edge: key == 'Home' ? ListboxEdge.first : ListboxEdge.last,
      );
    } else if (_real &&
        key.length == 1 &&
        !control &&
        !meta &&
        !alt &&
        (key != ' ' || _typeahead.active(_typeahead.time(null)))) {
      final list = _reachable(current);
      final found = _typeahead.search<ListItem<T>>(
        key,
        list,
        list.indexWhere((item) => item.key == current),
        (item) => item.disabled ? '' : item.label,
        _typeahead.time(null),
      );
      if (found == null) return false;
      to = found.key;
    } else {
      final step = listInputStep(
        key,
        apple: apple,
        control: control,
        meta: meta,
        alt: alt,
        shift: shift,
      );
      if (step == null) return false;
      to = step.edge
          ? _stepKey(
              0,
              edge: step.delta > 0 ? ListboxEdge.last : ListboxEdge.first,
            )
          : _stepKey(step.delta);
    }
    _placed = null;
    _highlight(to, event: event);
    return true;
  }

  /// Highlights an option, or none with null. Pass [pointer] for a
  /// highlight from the pointer, like on `pointermove`: the list keeps its
  /// scroll position, while the keys and typing scroll the option into view.
  void highlight(String? key, {Object? event, bool pointer = false}) {
    _placed = null;
    _highlight(key, event: event, pointer: pointer);
  }

  /// Moves the highlight by [step], and to none when no option matches.
  void move(int step, {Object? event}) {
    _placed = null;
    _place(step, event: event);
  }

  /// Moves the highlight to the first or last option, and to none when no
  /// option matches. It stays there as options mount, like after the query
  /// changed.
  void moveTo(ListboxEdge edge, {Object? event}) {
    _placed = edge;
    _place(0, edge: edge, event: event);
  }

  /// The data to render now: `items` filtered by `query`. Empty without
  /// `items`.
  List<ListEntry<T>> items() => _visibleData() ?? const [];

  /// Whether a mounted option matches `query`. Options from `items` always
  /// do, since [items] already left the others out.
  bool shows(ListboxOption option) =>
      _items?.call() != null ||
      _filterNow().scoreOf(_composedItem(option), _query()) > 0;

  /// How many options match `query`.
  int count() => _entries().length;
}

/// A reusable highlight over a custom primitive's options, held in the
/// primitive's state through [read] and [write]. Port of upstream's
/// `createListbox`.
///
/// [items] gives the options as data; without it, the bound option parts
/// are the options. [query] filters them the way [filter] asks, contains by
/// default. [loop] wraps the arrows past either end, by default.
/// [onHighlight] reports each move with the option's index among those
/// that match, and [onEnd] runs when the highlight reaches the last one.
ListboxBehavior<S, T> createListbox<S, T>(
  PrimitiveContext<dynamic, S> context, {
  required String Function() id,
  required String? Function(S state) read,
  required S Function(S state, String? key) write,
  ListboxFocus focus = ListboxFocus.real,
  List<ListEntry<T>> Function()? items,
  String Function()? query,
  ListFilter<T> Function()? filter,
  bool Function()? loop,
  void Function(String? key, ListHighlightDetails details)? onHighlight,
  void Function()? onEnd,
}) => ListboxBehavior<S, T>._(
  context,
  id: id,
  read: read,
  write: write,
  focus: focus,
  items: items,
  query: query,
  filter: filter,
  loop: loop,
  onHighlight: onHighlight,
  onEnd: onEnd,
);
