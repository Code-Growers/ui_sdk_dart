import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'tree.dart';
import 'waterfall.dart';

class SdkWaterfallOptions {
  /// Renders [controller]'s spans.
  const SdkWaterfallOptions({
    required this.id,
    required WaterfallController this.controller,
    this.label = 'Waterfall',
    this.columns = 0,
  }) : items = const [],
       value = null,
       defaultValue = null,
       onValueChange = null,
       expanded = null,
       defaultExpanded = const [],
       onExpandedChange = null,
       range = null,
       locale = 'en',
       format = null,
       getBarLabel = null,
       onHighlight = null;

  /// Non-null [value] or [expanded] give ownership of that state to the
  /// caller.
  const SdkWaterfallOptions.declarative({
    required this.id,
    required this.items,
    this.label = 'Waterfall',
    this.columns = 0,
    this.value,
    this.defaultValue,
    this.onValueChange,
    this.expanded,
    this.defaultExpanded = const [],
    this.onExpandedChange,
    this.range,
    this.locale = 'en',
    this.format,
    this.getBarLabel,
    this.onHighlight,
  }) : controller = null;

  /// Prefixes the row and cell ids.
  final String id;
  final WaterfallController? controller;
  final String label;

  /// How many authored cell columns follow the bar.
  final int columns;
  final List<WaterfallSpan> items;
  final String? value, defaultValue;
  final TreeChange? onValueChange;
  final List<String>? expanded;
  final List<String> defaultExpanded;
  final TreeChange? onExpandedChange;
  final WaterfallRange? range;
  final String locale;
  final String Function(double milliseconds)? format;
  final String Function(WaterfallSpan span, String start, String duration)?
  getBarLabel;
  final void Function(String value, int visibleIndex)? onHighlight;
}

/// The treegrid. Report keys from a focused row or cell with [key].
typedef WaterfallRootState = ({
  String label,
  int columns,
  List<WaterfallRow> rows,
  bool Function(String key, {bool rtl, bool modifier, int pageSize}) key,
});

/// A focusable row or cell: column 0 is the row, 1 the row header, 2 the
/// bar and 3 onward the authored cells.
typedef WaterfallCellFocus = ({
  String id,
  bool tabbable,
  void Function() focused,
});
typedef WaterfallRowState = ({
  String id,
  int level,
  int position,
  int siblings,
  bool? expanded,
  bool selected,
  bool tabbable,
  double start,
  double size,
  void Function() press,
  void Function() focused,
});
typedef WaterfallIndicatorState = ({bool? expanded, void Function() press});
typedef WaterfallBarState = ({
  String id,
  bool tabbable,
  String label,
  double start,
  double size,
  void Function() focused,
});
typedef WaterfallParts = ({
  PrimitiveSlot<void, WaterfallRootState> root,
  PrimitiveSlot<void, ({int columns})> headerRow,
  PrimitiveSlot<void, ({String role})> columnHeader,
  PrimitiveSlot<int, List<WaterfallTick>> axis,
  PrimitiveSlot<double, ({double position, String label})> tick,
  PrimitiveSlot<double, ({double position})> mark,
  PrimitiveSlot<String, WaterfallRowState> row,
  PrimitiveSlot<String, WaterfallCellFocus> rowHeader,
  PrimitiveSlot<String, WaterfallIndicatorState> indicator,
  PrimitiveSlot<(String, int), WaterfallCellFocus> cell,
  PrimitiveSlot<String, WaterfallBarState> bar,
});

class WaterfallApi {
  WaterfallApi._(this._context) {
    SdkWaterfallOptions? previous;
    void bind(SdkWaterfallOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          (old.value == null) != (options.value == null) ||
          (old.expanded == null) != (options.expanded == null) ||
          old.locale != options.locale) {
        _create(keep: old != null);
      } else {
        if (!identical(old.items, options.items)) {
          _controller.replaceItems(options.items);
        }
        if (options.value != old.value) _controller.syncValue(options.value);
        if (options.expanded case final expanded?) {
          _controller.syncExpanded(expanded);
        }
        _controller.setRange(options.range);
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() => _detach?.call());
  }

  final PrimitiveContext<SdkWaterfallOptions, String?> _context;
  late WaterfallController _controller;
  void Function()? _detach;
  void Function(String value, int column, String id)? _focus;
  int _request = 0;

  WaterfallController get controller => _controller;
  SdkWaterfallOptions get options => _context.options;

  /// The id of a row's column: 0 is the row itself.
  String cellId(String value, int column) =>
      '${options.id}-${Uri.encodeComponent(value)}-$column';

  /// Moves focus to a rendered row (column 0) or cell after keyboard moves.
  void bindFocusHandler(
    void Function(String value, int column, String id) focus,
  ) => _focus = focus;

  bool setValue(String? value) =>
      _context.mounted && _controller.setValue(value);

  void _use(WaterfallController next) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    _controller = next;
    _request = next.focusRequest;
    _detach = _context.listenTo(next, () {
      if (next.focusRequest != _request) {
        _request = next.focusRequest;
        if (next.active case final active?) {
          _focus?.call(active, next.column, cellId(active, next.column));
        }
      }
      if (!_context.setState(next.selected)) _context.notifyListeners();
    });
    _context.setState(next.selected);
  }

  void _create({required bool keep}) {
    final o = options;
    final before = keep ? _controller : null;
    _use(
      WaterfallController(
        o.items,
        selected: o.value ?? before?.selected ?? o.defaultValue,
        expanded: o.expanded ?? before?.expanded ?? o.defaultExpanded,
        range: o.range,
        locale: o.locale,
        format: o.format == null ? null : (ms) => _context.options.format!(ms),
        barLabelBuilder: o.getBarLabel == null
            ? null
            : (span, start, duration) =>
                  _context.options.getBarLabel!(span, start, duration),
        onHighlight: (value, index) =>
            _context.options.onHighlight?.call(value, index),
        controlledSelection: o.value != null,
        controlledExpansion: o.expanded != null,
        onSelect: (change) => _context.options.onValueChange?.call(change),
        onExpand: (change) => _context.options.onExpandedChange?.call(change),
      ),
    );
  }

  bool _tabbable(String value, int column) =>
      _controller.active == value && _controller.column == column;

  WaterfallCellFocus _cell(String value, int column) => (
    id: cellId(value, column),
    tabbable: _tabbable(value, column),
    focused: () {
      if (_context.mounted) _controller.didFocus(value, column);
    },
  );

  WaterfallRowState _row(String value) {
    final row = _controller.rowOf(value);
    if (row == null) throw ArgumentError.value(value, 'value');
    final box = _controller.placement(row.span);
    return (
      id: cellId(value, 0),
      level: row.level,
      position: row.position,
      siblings: row.siblings,
      expanded: row.span.children.isEmpty
          ? null
          : _controller.isExpanded(value),
      selected: _controller.selected == value,
      tabbable: _tabbable(value, 0),
      start: box.start,
      size: box.size,
      press: () {
        if (_context.mounted) {
          _controller.setValue(value, reason: TreeReason.itemPress);
        }
      },
      focused: () {
        if (_context.mounted) _controller.didFocus(value, 0);
      },
    );
  }

  Map<String, AgentMethod> _agentActions() {
    String? resolve(Object? input) {
      if (input is! String) return null;
      if (_controller.rowOf(input) != null) return input;
      final matches = [
        for (final row in _controller.allRows)
          if (row.span.label == input) row.span.value,
      ];
      return matches.length == 1 ? matches.single : null;
    }

    return {
      'setValue': (args) {
        if (args.length != 1) return false;
        if (args.single == null) {
          return _controller.selected == null || setValue(null);
        }
        final key = resolve(args.single);
        if (key == null) return false;
        return _controller.selected == key ||
            setValue(key) && _controller.selected == key;
      },
      'reveal': (args) {
        if (args.length != 1) return false;
        final key = resolve(args.single);
        if (key == null) return false;
        _controller.reveal(key);
        return true;
      },
      'expandAll': (args) => args.isEmpty && _controller.expandAll(),
      'collapseAll': (args) => args.isEmpty && _controller.collapseAll(),
    };
  }
}

final waterfallPrimitive =
    PrimitiveDefinition<
      SdkWaterfallOptions,
      String?,
      WaterfallApi,
      WaterfallParts
    >(
      name: 'waterfall',
      schema: primitiveSchemas['waterfall']!,
      initial: (options) =>
          options.controller?.selected ?? options.value ?? options.defaultValue,
      api: WaterfallApi._,
      observedKey: 'value',
      restore: (api, value) => api.setValue(value),
      agentActions: (_, api) => api._agentActions(),
      parts: (_, api) => (
        root: PrimitiveSlot<void, WaterfallRootState>(
          (_) => (
            label: api.options.label,
            columns: 2 + api.options.columns,
            rows: api.controller.rows,
            key: (key, {rtl = false, modifier = false, pageSize = 10}) =>
                api._context.mounted &&
                api.controller.key(
                  key,
                  rtl: rtl,
                  modifier: modifier,
                  columns: 2 + api.options.columns,
                  pageSize: pageSize,
                ),
          ),
        ),
        headerRow: PrimitiveSlot<void, ({int columns})>(
          (_) => (columns: 2 + api.options.columns),
        ),
        columnHeader: PrimitiveSlot<void, ({String role})>(
          (_) => (role: 'columnheader'),
        ),
        axis: PrimitiveSlot<int, List<WaterfallTick>>(api.controller.ticks),
        tick: PrimitiveSlot<double, ({double position, String label})>(
          (time) => (
            position: api.controller.percent(time),
            label: api.controller.timeLabel(time),
          ),
        ),
        mark: PrimitiveSlot<double, ({double position})>(
          (time) => (position: api.controller.percent(time)),
        ),
        row: PrimitiveSlot<String, WaterfallRowState>(api._row),
        rowHeader: PrimitiveSlot<String, WaterfallCellFocus>(
          (value) => api._cell(value, 1),
        ),
        indicator: PrimitiveSlot<String, WaterfallIndicatorState>((value) {
          final span = api.controller.rowOf(value)?.span;
          return (
            expanded: span == null || span.children.isEmpty
                ? null
                : api.controller.isExpanded(value),
            press: () {
              if (!api._context.mounted) return;
              api.controller.focus(value);
              api.controller.toggle(value);
            },
          );
        }),
        cell: PrimitiveSlot<(String, int), WaterfallCellFocus>(
          (at) => api._cell(at.$1, 3 + at.$2),
        ),
        bar: PrimitiveSlot<String, WaterfallBarState>((value) {
          final span = api.controller.rowOf(value)!.span;
          final box = api.controller.placement(span);
          final cell = api._cell(value, 2);
          return (
            id: cell.id,
            tabbable: cell.tabbable,
            label: api.controller.barLabel(span),
            start: box.start,
            size: box.size,
            focused: cell.focused,
          );
        }),
      ),
    );
