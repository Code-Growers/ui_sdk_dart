import 'virtualizer.dart';
import 'dart:math' as math;
import 'number_format.dart';
import 'controller.dart';
import 'observation.dart';
import 'tree.dart';

class WaterfallSpan {
  WaterfallSpan(
    this.value,
    this.label,
    this.start,
    this.duration, {
    Iterable<WaterfallSpan> children = const [],
  }) : children = List.unmodifiable(children) {
    if (!start.isFinite || !duration.isFinite || !(start + duration).isFinite) {
      throw ArgumentError('Span times must be finite.');
    }
  }
  final String value, label;
  final double start, duration;
  final List<WaterfallSpan> children;
  double get end => start + math.max(0, duration);
}

typedef WaterfallRow = ({
  WaterfallSpan span,
  String? parent,
  int level,
  int position,
  int siblings,
});

class WaterfallColumn {
  const WaterfallColumn(this.id, this.label, this.text);
  final String id, label;
  final String Function(WaterfallSpan) text;
}

typedef WaterfallRange = ({double start, double end});
typedef WaterfallTick = ({double time, String label, double position});

class WaterfallController with ControllerNotifications {
  WaterfallController(
    Iterable<WaterfallSpan> spans, {
    String? selected,
    Iterable<String> expanded = const [],
    WaterfallRange? range,
    this.locale = 'en',
    this.format,
    this.barLabelBuilder,
    this.onHighlight,
    bool controlledSelection = false,
    bool controlledExpansion = false,
    TreeChange? onSelect,
    TreeChange? onExpand,
  }) {
    final data = _indexSpans(spans);
    _rows = data.rows;
    _tree = TreeController(
      data.items,
      controlledSelection: controlledSelection,
      controlledExpansion: controlledExpansion,
      selected: [if (selected != null) selected],
      expanded: expanded,
      expandOnPress: false,
      onSelect: onSelect,
      onExpand: onExpand,
    );
    _tree.addListener(_treeChanged);
    _updateNatural();
    setRange(range);
  }

  void replaceItems(Iterable<WaterfallSpan> spans) {
    final data = _indexSpans(spans);
    final old = active;
    _rows = data.rows;
    _updateNatural();
    _tree.removeListener(_treeChanged);
    try {
      _tree.replaceItems(data.items);
    } finally {
      _tree.addListener(_treeChanged);
    }
    if (old != active) {
      _column = 0;
      _request++;
    }
    notifyListeners();
  }

  void syncValue(String? value) =>
      _tree.syncSelected([if (value != null) value]);
  void syncExpanded(Iterable<String> values) => _tree.syncExpanded(values);

  void _updateNatural() {
    // Keeps the distance between the two ends finite.
    double bounded(double time) =>
        time.clamp(-double.maxFinite / 2, double.maxFinite / 2);
    _natural = _rows.isEmpty
        ? (start: 0, end: 0)
        : (
            start: bounded(
              _rows.values.map((r) => r.span.start).reduce(math.min),
            ),
            end: bounded(_rows.values.map((r) => r.span.end).reduce(math.max)),
          );
  }

  static ({List<TreeItem> items, Map<String, WaterfallRow> rows}) _indexSpans(
    Iterable<WaterfallSpan> spans,
  ) {
    final rows = <String, WaterfallRow>{};
    // A loop rather than recursion, since a trace can nest without a limit.
    final waiting = <WaterfallRow>[];
    void add(List<WaterfallSpan> nodes, String? parent, int level) {
      for (final (i, span) in nodes.indexed.toList().reversed) {
        waiting.add((
          span: span,
          parent: parent,
          level: level,
          position: i + 1,
          siblings: nodes.length,
        ));
      }
    }

    final roots = spans.toList();
    add(roots, null, 1);
    while (waiting.isNotEmpty) {
      final row = waiting.removeLast(), span = row.span;
      if (span.value.isEmpty || rows.containsKey(span.value)) {
        throw ArgumentError('Span values must be unique and nonempty.');
      }
      rows[span.value] = row;
      add(span.children, span.value, row.level + 1);
    }
    // Children come after their parent, so backwards every child is ready.
    final items = <String, TreeItem>{};
    List<TreeItem> itemsOf(List<WaterfallSpan> nodes) => [
      for (final span in nodes) items[span.value]!,
    ];
    for (final row in rows.values.toList().reversed) {
      final span = row.span;
      items[span.value] = TreeItem(
        span.value,
        span.label,
        children: span.children.isEmpty ? null : itemsOf(span.children),
      );
    }
    return (items: itemsOf(roots), rows: rows);
  }

  final String locale;
  final String Function(double milliseconds)? format;
  final String Function(WaterfallSpan, String start, String duration)?
  barLabelBuilder;
  final void Function(String value, int visibleIndex)? onHighlight;
  late Map<String, WaterfallRow> _rows;
  late final TreeController _tree;
  late WaterfallRange _natural;
  WaterfallRange? _override;
  WaterfallRange get range => _override ?? _natural;
  void setRange(WaterfallRange? next) {
    if (next != null &&
        (!next.start.isFinite ||
            !next.end.isFinite ||
            !(next.end - next.start).isFinite ||
            next.end < next.start)) {
      throw ArgumentError.value(next);
    }
    if (_override == next) return;
    _override = next;
    notifyListeners();
  }

  void _treeChanged() {
    notifyListeners();
  }

  List<WaterfallRow> get rows => [for (final id in _tree.visible) _rows[id]!];

  /// Every span's row, expanded or not.
  WaterfallRow? rowOf(String id) => _rows[id];
  Iterable<WaterfallRow> get allRows => _rows.values;
  String? get active => _tree.active;
  String? get selected => _tree.selected.firstOrNull;
  List<String> get expanded => _tree.expanded;
  bool isExpanded(String id) => _tree.isExpanded(id);

  // What the next command builds on, like the tree's.
  List<String> get _expandedNow => _tree.latestExpanded;
  bool setValue(String? next, {TreeReason reason = TreeReason.imperative}) =>
      _tree.setSelected([if (next != null) next], reason: reason);
  bool setExpanded(
    Iterable<String> values, {
    TreeReason reason = TreeReason.imperative,
  }) {
    final old = active, changed = _tree.setExpanded(values, reason: reason);
    if (old != active) {
      _column = 0;
      _request++;
      notifyListeners();
    }
    return changed;
  }

  void bindObservation(
    ValueObservationBinding<String?> binding,
    ObservationRegistry? registry, {
    required String label,
  }) {
    binding.bind(
      registry,
      this,
      component: 'waterfall',
      key: 'value',
      action: 'setValue',
      label: label,
      read: () => selected,
      items: _tree.observationItems,
      dataPreviewLimit: agentDataPreviewLimit,
      normalizeValue: (input) {
        if (input == null || input is String && _tree.containsItem(input)) {
          return input;
        }
        if (input is String) {
          final match = AgentItem.resolve(_tree.observationItems(), input);
          if (match != null) return match.value;
        }
        throw const FormatException('Expected a span key or a unique label.');
      },
      write: (key) =>
          (key == null || _tree.containsItem(key) && !_tree.isDisabled(key)) &&
          setValue(key),
      locked: () => _tree.disabled,
      extraActions: () => _tree.expansionActions(write: setExpanded),
      explainRefusal: _tree.agentRefusal,
    );
  }

  bool toggle(String id, {TreeReason reason = TreeReason.indicatorPress}) =>
      setExpanded(
        _expandedNow.contains(id)
            ? _expandedNow.where((key) => key != id)
            : [..._expandedNow, id],
        reason: reason,
      );

  /// Opens a span with children. Returns false when nothing changed.
  bool expand(String id) =>
      _rows[id]?.span.children.isNotEmpty == true &&
      !_expandedNow.contains(id) &&
      setExpanded([..._expandedNow, id]);

  /// Closes an open span. Returns false when nothing changed.
  bool collapse(String id) =>
      _expandedNow.contains(id) &&
      setExpanded(_expandedNow.where((key) => key != id));

  bool expandAll() => setExpanded(
    _rows.keys.where((id) => _rows[id]!.span.children.isNotEmpty),
  );
  bool collapseAll() => setExpanded([]);
  int _column = 0, _request = 0;
  int get column => _column;
  int get focusRequest => _request;
  void didFocus(String id, int column) {
    if (!_tree.visible.contains(id)) return;
    final old = _column;
    _column = column;
    _tree.focus(id);
    if (old != column) notifyListeners();
  }

  void focus([String? id, int column = 0]) {
    final target = id ?? active, visible = _tree.visible;
    if (target == null || !visible.contains(target)) return;
    didFocus(target, column);
    _request++;
    onHighlight?.call(target, visible.indexOf(target));
    notifyListeners();
  }

  void reveal(String id) {
    if (!_rows.containsKey(id)) return;
    final hidden = <String>[], expanded = _expandedNow;
    for (
      var parent = _rows[id]?.parent;
      parent != null;
      parent = _rows[parent]?.parent
    ) {
      if (!expanded.contains(parent)) hidden.add(parent);
    }
    if (hidden.isNotEmpty && !setExpanded([...expanded, ...hidden])) return;
    focus(id);
  }

  bool key(
    String key, {
    bool rtl = false,
    bool modifier = false,
    int columns = 2,
    int pageSize = 10,
    Duration elapsed = Duration.zero,
  }) {
    final id = active;
    if (id == null) return false;
    final visible = _tree.visible, index = visible.indexOf(id);
    if (!modifier && (key == 'ArrowDown' || key == 'ArrowUp') ||
        key == 'PageUp' ||
        key == 'PageDown') {
      final by = key.startsWith('Page') ? pageSize : 1;
      focus(
        visible[(index + (key.endsWith('Down') ? by : -by)).clamp(
          0,
          visible.length - 1,
        )],
        column,
      );
    } else if (key == 'Home' || key == 'End') {
      if (column > 0 && !modifier) {
        focus(id, key == 'Home' ? 1 : columns);
      } else {
        focus(key == 'Home' ? visible.first : visible.last, column);
      }
    } else if (!modifier && key == (rtl ? 'ArrowLeft' : 'ArrowRight')) {
      if (column == 0 &&
          _rows[id]!.span.children.isNotEmpty &&
          !_expandedNow.contains(id)) {
        toggle(id, reason: TreeReason.navigation);
      } else if (column < columns) {
        focus(id, column + 1);
      }
    } else if (!modifier && key == (rtl ? 'ArrowRight' : 'ArrowLeft')) {
      if (column > 0) {
        focus(id, column - 1);
      } else if (_expandedNow.contains(id)) {
        toggle(id, reason: TreeReason.navigation);
      } else if (_rows[id]!.parent case final parent?) {
        focus(parent);
      } else {
        return false;
      }
    } else if (!modifier && (key == 'Enter' || key == ' ')) {
      setValue(id, reason: TreeReason.itemPress);
    } else if (!modifier &&
        key != '*' &&
        key.runes.length == 1 &&
        _tree.key(key, elapsed: elapsed)) {
      focus(active);
    } else {
      return false;
    }
    return true;
  }

  double _round(double value) => (value * 10000).round() / 10000;
  double percent(double time) => range.end <= range.start
      ? 0
      : _round(
          100 *
              ((time.clamp(range.start, range.end) - range.start) /
                  (range.end - range.start)),
        );
  ({double start, double size}) placement(WaterfallSpan span) {
    final start = percent(span.start);
    return (start: start, size: _round(percent(span.end) - start));
  }

  String timeLabel(double ms, {double? scale, double? step}) {
    if (format != null) return format!(ms);
    final abs = (scale ?? ms).abs(),
        unit = abs < 1000
            ? 1
            : abs < 60000
            ? 1000
            : 60000;
    final digits = unit == 1
        ? (ms.abs() < 10 ? 1 : 0)
        : unit == 1000
        ? 2
        : 1;
    return formatNumber(
      ms / unit,
      locale: locale,
      options: NumberInputFormat(
        style: NumberInputStyle.unit,
        unit: switch (unit) {
          1 => 'millisecond',
          1000 => 'second',
          _ => 'minute',
        },
        maximumFractionDigits: math.max(
          digits,
          step == null || step <= 0
              ? 0
              : (-math.log(step / unit) / math.ln10 - 1e-9).ceil().clamp(0, 6),
        ),
      ),
    );
  }

  String barLabel(WaterfallSpan s) {
    final start = timeLabel(s.start), duration = timeLabel(s.duration);
    return barLabelBuilder?.call(s, start, duration) ??
        'Starts at $start, lasts $duration';
  }

  List<WaterfallTick> ticks([int maxTicks = 6]) {
    final start = range.start,
        end = range.end,
        span = end - start,
        scale = math.max(start.abs(), end.abs());
    if (span <= 0 || maxTicks < 1) {
      return [
        (time: start, label: timeLabel(start, scale: scale), position: 0),
      ];
    }
    final rough = span / (maxTicks + 1),
        power = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
    final step =
        [1, 2, 5, 10].firstWhere((f) => f * power >= rough, orElse: () => 10) *
        power;
    final first = (start / step).ceilToDouble() * step,
        result = <WaterfallTick>[];
    for (int i = 0; i < maxTicks; i++) {
      final time = double.parse((first + i * step).toStringAsPrecision(15));
      if (time > end - step + step * 1e-9) break;
      result.add((
        time: time,
        label: timeLabel(time, scale: scale, step: step),
        position: percent(time),
      ));
    }
    if (result.isEmpty && first <= end) {
      result.add((
        time: first,
        label: timeLabel(first, scale: scale, step: step),
        position: percent(first),
      ));
    }
    return result;
  }
}

/// A measured window over the currently expanded trace. Both renderers use
/// span IDs as stable measurement keys when a branch expands or collapses.
class WaterfallWindow {
  WaterfallWindow(WaterfallController controller)
    : visible = controller.rows,
      _request = controller.focusRequest {
    layout = Virtualizer(
      keys: visible.map((r) => r.span.value),
      estimate: (_) => 32,
    );
  }
  late final Virtualizer layout;
  List<WaterfallRow> visible;
  int _request;
  void sync(WaterfallController controller) {
    visible = controller.rows;
    final keys = visible.map((r) => r.span.value).toList();
    if (keys.length != layout.keys.length ||
        keys.indexed.any((e) => layout.keys[e.$1] != e.$2)) {
      layout.replaceKeys(keys);
    }
    if (controller.focusRequest != _request) {
      _request = controller.focusRequest;
      final index = keys.indexOf(controller.active ?? '');
      if (index >= 0) layout.scrollToIndex(index);
    }
  }

  void dispose() => layout.dispose();
}
