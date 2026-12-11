import 'observation.dart';
import 'primitive_schema.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'change_request.dart';
import 'controller.dart';

enum ResizeReason {
  drag,
  stepKey,
  collapse,
  expand,
  handleReset,
  resize,
  imperative,
}

enum PanelUnit { percent, pixels, rem }

class PanelSize {
  const PanelSize(this.value, [this.unit = PanelUnit.percent]);
  const PanelSize.pixels(this.value) : unit = PanelUnit.pixels;
  const PanelSize.rem(this.value) : unit = PanelUnit.rem;
  final double value;
  final PanelUnit unit;
  String get css =>
      '$value${switch (unit) {
        PanelUnit.percent => "%",
        PanelUnit.pixels => "px",
        PanelUnit.rem => "rem",
      }}';
  double? resolve(double space, double rem) => unit == PanelUnit.percent
      ? value
      : space <= 0
      ? null
      : value * (unit == PanelUnit.rem ? rem : 1) * 100 / space;
}

class ResizablePanel {
  const ResizablePanel(
    this.id, {
    this.initial,
    this.min,
    this.max,
    this.collapsible = false,
    this.collapsed,
  });
  final String id;
  final PanelSize? initial, min, max, collapsed;
  final bool collapsible;
}

typedef _Rule = ({double min, double max, double low, double? initial});
const _eps = 1e-6;
bool _same(List<double> a, List<double> b) =>
    a.length == b.length &&
    a.indexed.every((p) => (p.$2 - b[p.$1]).abs() < _eps);

String resizableStorageKey(String autoSaveId) => 'ui-sdk-resizable:$autoSaveId';

class ResizableStorage {
  const ResizableStorage(this.read, this.write);
  final String? Function(String key) read;
  final void Function(String key, String value) write;
}

class ResizableController with ControllerNotifications {
  ResizableController(
    Iterable<ResizablePanel> panels, {
    Iterable<double>? initial,
    this.vertical = false,
    this.disabled = false,
    Iterable<int> disabledHandles = const [],
    this.step = 1,
    this.largeStep = 10,
    this.controlled = false,
    this.autoSaveId,
    ResizableStorage? storage,
    this.onChange,
    this.onCommit,
  }) : _panels = List.unmodifiable(panels),
       _disabledHandles = disabledHandles.toSet(),
       _defaults = initial == null ? null : List.unmodifiable(initial) {
    _validate(_panels);
    _rules = _resolve();
    _layout = _initial();
    _started = List<double>.of(_layout);
    if (storage != null) bindStorage(storage);
  }
  final String? autoSaveId;
  ResizableStorage? _storage;
  String get _storageKey => resizableStorageKey(autoSaveId!);
  String get _panelKey => panels.map((p) => p.id).join(',');
  bool usesStorage(ResizableStorage storage) => identical(storage, _storage);
  bool get hasStorage => _storage != null;
  Map<String, dynamic> _saved() {
    try {
      final json = jsonDecode(_storage?.read(_storageKey) ?? '{}');
      if (json is Map<String, dynamic>) return json;
    } catch (_) {}
    return {};
  }

  void bindStorage(ResizableStorage storage) {
    _storage = storage;
    refreshSavedLayout();
  }

  List<double>? _storedLayout() {
    if (autoSaveId == null || _storage == null) return null;
    final data = _saved()[_panelKey];
    if (data is List &&
        data.length == panels.length &&
        data.every((n) => n is num && n.isFinite && n >= 0)) {
      return data.cast<num>().map((v) => v.toDouble()).toList();
    }
    return null;
  }

  void refreshSavedLayout() {
    if (controlled || _start != null) return;
    final next = _storedLayout();
    if (next != null && !_same(_layout, next)) {
      syncLayout(next);
      _started = List<double>.of(_layout);
    }
  }

  void _commit(List<double> sizes, ResizeReason reason) {
    if (autoSaveId != null && _storage != null) {
      final saved = _saved();
      saved[_panelKey] = sizes.map((v) => (v * 1000).round() / 1000).toList();
      try {
        _storage!.write(_storageKey, jsonEncode(saved));
      } catch (_) {}
    }
    onCommit?.call(ValueChange(List.unmodifiable(sizes), reason));
  }

  List<ResizablePanel> _panels;
  List<ResizablePanel> get panels => _panels;
  static void _validate(List<ResizablePanel> panels) {
    if (panels.isEmpty ||
        panels.any((p) => p.id.isEmpty) ||
        panels.map((p) => p.id).toSet().length != panels.length) {
      throw ArgumentError('Expected unique panel ids.');
    }
    for (final p in panels) {
      if ([
        p.min,
        p.max,
        p.initial,
        p.collapsed,
      ].nonNulls.any((s) => !s.value.isFinite)) {
        throw ArgumentError('Expected finite panel sizes.');
      }
    }
  }

  ///
  /// [space] and [rem] give the group's size as the new panels see it, so
  /// pixel and rem bounds that change with that size resolve against it once,
  /// like upstream, which measures as it applies changed panel props.
  void replacePanels(
    Iterable<ResizablePanel> values, {
    List<double>? layout,
    double? space,
    double? rem,
  }) {
    final next = List<ResizablePanel>.unmodifiable(values);
    _validate(next);
    if (layout != null &&
        (layout.length != next.length ||
            layout.any((v) => !v.isFinite || v < 0))) {
      throw ArgumentError.value(layout);
    }
    if (space != null && space.isFinite && space > 0 && _space > 0) {
      _space = space;
      if (rem != null && rem.isFinite && rem > 0) _rem = rem;
    }
    _pendingCommit = null;
    if (_start != null &&
        next.length == panels.length &&
        next.indexed.every((p) => p.$2.id == panels[p.$1].id)) {
      // A drag or key run keeps going on the new bounds and fits at its end.
      _panels = next;
      _rules = _resolve();
      notifyListeners();
      return;
    }
    final kept = {for (final (i, p) in panels.indexed) p.id: _layout[i]};
    final memory = {
      for (final e in _remember.entries) panels[e.key].id: e.value,
    };
    _start = null;
    _asked = null;
    _handle = null;
    _reason = null;
    _panels = next;
    _rules = _resolve();
    _remember.clear();
    for (final (i, p) in next.indexed) {
      if (memory[p.id] case final size?) _remember[i] = size;
    }
    final saved = controlled ? null : _storedLayout();
    if (controlled && layout != null) {
      // The owner's layout stays until it accepts one that fits the bounds.
      _layout = List.of(layout);
      _started = List<double>.of(_layout);
      _changed = true;
      if (!_write(_fit(layout), ResizeReason.resize)) notifyListeners();
      return;
    }
    if (layout != null || saved != null) {
      _layout = _fit(layout ?? saved!);
    } else if (next.any((p) => kept.containsKey(p.id))) {
      var total = 0.0, room = 100.0;
      for (final (i, p) in next.indexed) {
        if (kept.containsKey(p.id)) {
          total += kept[p.id]!;
        } else {
          room -= _rules[i].initial ?? 100 / next.length;
        }
      }
      _layout = _fit([
        for (final (i, p) in next.indexed)
          if (kept.containsKey(p.id))
            kept[p.id]! / (total == 0 ? 1 : total) * math.max(0, room)
          else
            _rules[i].initial ?? 100 / next.length,
      ]);
    } else {
      _layout = _initial(useDefaults: false);
    }
    _started = List<double>.of(_layout);
    _changed = true;
    notifyListeners();
  }

  final Set<int> _disabledHandles;

  /// The handles fixed in place.
  Set<int> get disabledHandles => Set.unmodifiable(_disabledHandles);

  /// Fixes handle [i] in place, or frees it. Disabling the handle a drag or
  /// key run is moving ends that run where it is, committing it once, as a
  /// disabled group does.
  void setHandleDisabled(int i, bool value) {
    if (!(value ? _disabledHandles.add(i) : _disabledHandles.remove(i))) {
      return;
    }
    if (value && _handle == i) end();
    notifyListeners();
  }

  final List<double>? _defaults;
  final bool vertical, disabled, controlled;
  final double step, largeStep;
  final void Function(ValueChange<List<double>, ResizeReason>)? onChange,
      onCommit;
  late List<_Rule> _rules;
  late List<double> _layout;
  late List<double> _started;
  final _remember = <int, double>{};
  double _space = 0, _rem = 16;
  List<double>? _start, _asked;
  int? _handle;
  ResizeReason? _reason;
  ({List<double> layout, ResizeReason reason})? _pendingCommit;
  bool _changed = false;
  int? get dragging => _reason == ResizeReason.drag ? _handle : null;
  bool get hasLayout => _space > 0 || _changed || _defaults != null;
  List<double> get layout => List.unmodifiable(_layout);
  List<double> get _current => _asked ?? _layout;
  bool locked(int i) =>
      disabled ||
      i < 0 ||
      i >= panels.length - 1 ||
      _disabledHandles.contains(i);
  List<_Rule> _resolve() => panels.map((p) {
    double? read(PanelSize? s) => s?.resolve(_space, _rem);
    final min = (read(p.min) ?? 0.0).clamp(0.0, 100.0);
    return (
      min: min,
      max: (read(p.max) ?? 100.0).clamp(min, 100.0),
      low: p.collapsible ? (read(p.collapsed) ?? 0.0).clamp(0.0, min) : min,
      initial: read(p.initial)?.clamp(0.0, 100.0),
    );
  }).toList();
  bool _closed(int i, double size) =>
      _rules[i].low < _rules[i].min && size <= _rules[i].low + _eps;
  int _index(Object? panel) =>
      panel is int && panel >= 0 && panel < panels.length
      ? panel
      : panels.indexWhere((p) => p.id == panel);
  bool isCollapsed(Object panel) {
    final i = _index(panel);
    return i >= 0 && _closed(i, _layout[i]);
  }

  bool _allowed(int i, double x) =>
      x >= _rules[i].min - _eps && x <= _rules[i].max + _eps ||
      (x - _rules[i].low).abs() < _eps;
  double _settle(int i, double target, double from, double threshold) {
    final r = _rules[i];
    if (target >= r.min - _eps) return target.clamp(r.min, r.max);
    if (r.low == r.min) return r.min;
    final span = r.min - r.low;
    if (from <= r.low + _eps) {
      return target > r.low + span * (1 - threshold) + _eps ? r.min : r.low;
    }
    return target < r.low + span * threshold - _eps ? r.low : r.min;
  }

  List<double> _initial({bool useDefaults = true}) {
    if (useDefaults && _defaults != null) return _fit(_defaults);
    final given = _rules.map((r) => r.initial).nonNulls.toList(),
        share =
            math.max(0.0, 100 - given.fold(0.0, (s, v) => s + v)) /
            math.max(1, panels.length - given.length);
    return _fit([for (final r in _rules) r.initial ?? share]);
  }

  List<double> _fit(List<double> sizes) {
    if (sizes.length != panels.length ||
        sizes.any((s) => !s.isFinite || s < 0)) {
      throw ArgumentError('Expected a finite nonnegative size for each panel.');
    }
    final total = sizes.fold(0.0, (s, v) => s + v),
        scale = total > _eps ? 100 / total : 1.0;
    final next = [
      for (final (i, s) in sizes.indexed) _settle(i, s * scale, s * scale, 0.5),
    ];
    var left = 100 - next.fold(0.0, (s, v) => s + v);
    for (var i = 0; i < next.length && left.abs() > _eps; i++) {
      if (_closed(i, next[i])) continue;
      final change = left.clamp(
        _rules[i].min - next[i],
        _rules[i].max - next[i],
      );
      next[i] += change;
      left -= change;
    }
    if (left.abs() > _eps) {
      final indices = List.generate(next.length, (i) => i).reversed;
      final i =
          indices.where((i) => _allowed(i, next[i] + left)).firstOrNull ??
          indices.where((i) => !_closed(i, next[i])).firstOrNull ??
          next.length - 1;
      next[i] += left;
    }
    return next;
  }

  void measure(double pixels, {double rem = 16}) {
    if (!pixels.isFinite || pixels <= 0 || _space == pixels && _rem == rem) {
      return;
    }
    final first = _space == 0;
    _space = pixels;
    _rem = rem;
    _rules = _resolve();
    final next = first && !_changed ? _initial() : _fit(_current);
    if (first && !_changed) {
      _layout = next;
      notifyListeners();
    } else if (_start == null) {
      if (!_write(next, ResizeReason.resize)) notifyListeners();
    }
  }

  List<double> _move(
    List<double> base,
    int h,
    double delta,
    double threshold, {
    bool barriers = true,
  }) {
    if (delta.abs() < _eps) return base;
    final forward = delta > 0,
        pivot = forward ? h : h + 1,
        sign = forward ? 1 : -1,
        from = base[pivot],
        room = _rules[pivot].max - from;
    final indices = <int>[];
    for (var j = forward ? h + 1 : h; j >= 0 && j < base.length; j += sign) {
      if (indices.isNotEmpty &&
          barriers &&
          _disabledHandles.contains(forward ? j - 1 : j)) {
        break;
      }
      indices.add(j);
    }
    final capacity = indices.fold(
      0.0,
      (s, j) => s + math.max(0.0, base[j] - _rules[j].low),
    );
    final wanted =
        _settle(
          pivot,
          from + math.min(delta.abs(), math.min(room, capacity)),
          from,
          threshold,
        ) -
        from;
    if (wanted <= _eps) return base;
    final next = base.toList();
    var given = 0.0;
    for (final j in indices) {
      final remaining = wanted - given;
      if (remaining <= _eps) break;
      var size = math.min(
        base[j],
        _settle(j, base[j] - remaining, base[j], threshold),
      );
      if (given + base[j] - size > room + _eps) {
        size = math.min(base[j], math.max(_rules[j].min, base[j] - remaining));
      }
      next[j] = size;
      given += base[j] - size;
    }
    if (given <= _eps || !_allowed(pivot, from + given)) return base;
    next[pivot] = from + given;
    return next;
  }

  ({double min, double max}) bounds(int h) => (
    min: _move(_layout, h, _rules[h].low - _layout[h], 1)[h],
    max: _move(_layout, h, _rules[h].max - _layout[h], 1)[h],
  );
  double steppedSize(int handle, bool increase) =>
      _move(_layout, handle, increase ? step : -step, 1)[handle];
  final _layoutRequest = ChangeRequest();

  bool _write(List<double> next, ResizeReason reason) {
    final old = _current;
    if (_same(next, old)) return false;
    final event = ValueChange(List<double>.unmodifiable(next), reason);
    final accepted = _layoutRequest.run(
      () {
        onChange?.call(event);
        return !event.cancelled;
      },
      () {
        for (var i = 0; i < next.length; i++) {
          if (!_closed(i, old[i]) && _closed(i, next[i])) _remember[i] = old[i];
        }
        _changed = true;
        if (!controlled) _layout = next;
        if (_start != null) _asked = next;
      },
    );
    if (accepted) notifyListeners();
    return accepted;
  }

  bool _instant(List<double> next, ResizeReason reason) {
    if (!_write(next, reason)) return false;
    _commit(next, reason);
    return true;
  }

  bool setLayout(List<double> sizes) =>
      _instant(_fit(sizes), ResizeReason.imperative);
  bool _setAgentLayout(List<double> sizes) {
    final next = _fit(sizes);
    final current = _current;
    var offset = 0.0;
    for (var index = 0; index < next.length - 1; index++) {
      offset += next[index] - current[index];
      if (locked(index) && offset.abs() >= _eps) return false;
    }
    return _same(current, next) || _instant(next, ResizeReason.imperative);
  }

  void syncLayout(List<double> sizes) {
    final next = List<double>.of(sizes);
    _layoutRequest.sync(() {
      _layout = _fit(next);
      _changed = true;
      final pending = _pendingCommit;
      _pendingCommit = null;
      if (pending != null && _same(_layout, pending.layout)) {
        _commit(pending.layout, pending.reason);
      }
      notifyListeners();
    });
  }

  bool _resizePanel(
    int i,
    double target,
    ResizeReason reason,
    bool barriers, {
    double threshold = 1,
  }) {
    final base = _current,
        candidates = [
          if (i < base.length - 1 && (!barriers || !locked(i)))
            _move(base, i, target - base[i], threshold, barriers: barriers),
          if (i > 0 && (!barriers || !locked(i - 1)))
            _move(base, i - 1, base[i] - target, threshold, barriers: barriers),
        ];
    var best = base;
    for (final candidate in candidates) {
      if ((candidate[i] - target).abs() < (best[i] - target).abs() - _eps) {
        best = candidate;
      }
    }
    if (reason == ResizeReason.collapse && !_closed(i, best[i]) ||
        reason == ResizeReason.expand && _closed(i, best[i])) {
      return false;
    }
    return _instant(best, reason);
  }

  bool resize(Object panel, PanelSize size) {
    final i = _index(panel), target = size.resolve(_space, _rem);
    return i >= 0 &&
        target != null &&
        target.isFinite &&
        _resizePanel(i, target, ResizeReason.imperative, false, threshold: .5);
  }

  bool collapse(Object panel) => _collapse(panel, barriers: false);

  bool _collapse(Object panel, {required bool barriers}) {
    final i = _index(panel);
    return i >= 0 &&
        panels[i].collapsible &&
        _resizePanel(i, _rules[i].low, ResizeReason.collapse, barriers);
  }

  bool expand(Object panel) => _expand(panel, barriers: false);

  bool _expand(Object panel, {required bool barriers}) {
    final i = _index(panel);
    return i >= 0 &&
        isCollapsed(i) &&
        _resizePanel(
          i,
          math.max(
            _rules[i].min,
            _remember[i] ?? _rules[i].initial ?? _rules[i].min,
          ),
          ResizeReason.expand,
          barriers,
        );
  }

  void bindObservation(
    ValueObservationBinding<List<double>> binding,
    ObservationRegistry? registry, {
    String? label,
  }) {
    bool setCollapsed(List<Object?> args, bool collapsed) {
      if (args.length != 1) return false;
      final panel = _index(args.single);
      if (panel < 0) return false;
      if (isCollapsed(panel) == collapsed) return true;
      final changed = collapsed
          ? _collapse(panel, barriers: true)
          : _expand(panel, barriers: true);
      return changed && isCollapsed(panel) == collapsed;
    }

    binding.bind(
      registry,
      this,
      component: 'resizable',
      key: 'layout',
      action: 'setLayout',
      label: label,
      read: () => layout,
      write: _setAgentLayout,
      locked: () => disabled,
      extraActions: () => {
        'setLayout': (args) {
          if (args.length != 1) return false;
          final raw = primitiveSchemas['resizable']!.options['layout']!
              .listArgument(args.single);
          if (raw == null ||
              raw.length != panels.length ||
              raw.any((n) => n is! num || !n.isFinite || n < 0)) {
            return false;
          }
          final next = raw.cast<num>().map((n) => n.toDouble()).toList();
          return _setAgentLayout(next);
        },
        'collapse': (args) => setCollapsed(args, true),
        'expand': (args) => setCollapsed(args, false),
      },
    );
  }

  bool _toggleCollapsible(int h) {
    final i = panels[h].collapsible ? h : h + 1;
    if (!panels[i].collapsible) return false;
    return isCollapsed(i)
        ? _resizePanel(
            i,
            _remember[i] ?? _rules[i].initial ?? _rules[i].min,
            ResizeReason.expand,
            true,
          )
        : _resizePanel(i, _rules[i].low, ResizeReason.collapse, true);
  }

  /// Collapses or expands an adjacent collapsible panel. When neither adjacent
  /// panel is collapsible, resets the handle to where the layout started.
  bool toggle(int h) {
    if (locked(h)) return false;
    end();
    final i = panels[h].collapsible ? h : h + 1;
    if (panels[i].collapsible) return _toggleCollapsible(h);
    final start = _started.length == panels.length
        ? _fit(_started)
        : _initial(useDefaults: false);
    final current = _current;
    double at(List<double> sizes) {
      var sum = 0.0;
      for (var j = 0; j <= h; j++) {
        sum += sizes[j];
      }
      return sum;
    }

    return _instant(
      _move(current, h, at(start) - at(current), 1),
      ResizeReason.handleReset,
    );
  }

  bool beginDrag(int h) {
    if (locked(h)) return false;
    end();
    _handle = h;
    _start = _layout.toList();
    _reason = ResizeReason.drag;
    notifyListeners();
    return true;
  }

  bool drag(double offsetPixels, {bool rtl = false}) {
    final h = dragging;
    if (h == null || _space <= 0 || locked(h)) return false;
    return _write(
      _move(
        _start!,
        h,
        offsetPixels / _space * 100 * (rtl && !vertical ? -1 : 1),
        0.5,
      ),
      ResizeReason.drag,
    );
  }

  bool key(int h, String key, {bool shift = false, bool rtl = false}) {
    if (locked(h)) return false;
    if (key == 'Enter') {
      end();
      _toggleCollapsible(h);
      return true;
    }
    final amount = shift ? largeStep : step;
    final delta = switch (key) {
      'Home' => _rules[h].low - _current[h],
      'End' => _rules[h].max - _current[h],
      'ArrowUp' when vertical => -amount,
      'ArrowDown' when vertical => amount,
      'ArrowLeft' when !vertical => rtl ? amount : -amount,
      'ArrowRight' when !vertical => rtl ? -amount : amount,
      _ => null,
    };
    if (delta == null) return false;
    if (_handle != h || _reason != ResizeReason.stepKey) {
      end();
      _start = _layout.toList();
      _handle = h;
      _reason = ResizeReason.stepKey;
    }
    _write(_move(_current, h, delta, 1), ResizeReason.stepKey);
    return true;
  }

  void end() {
    final start = _start, reason = _reason;
    if (start == null || reason == null) return;
    // Bounds or space that changed during the run apply at its end.
    final fitted = _fit(_current);
    if (!_same(fitted, _current)) _write(fitted, reason);
    final finalLayout = _current;
    _start = null;
    _asked = null;
    _handle = null;
    _reason = null;
    _pendingCommit = null;
    if (!_same(start, finalLayout)) {
      // A controlled owner commits once it passes the final layout back.
      if (controlled && !_same(_layout, finalLayout)) {
        _pendingCommit = (layout: finalLayout, reason: reason);
      } else {
        _commit(finalLayout, reason);
      }
    }
    notifyListeners();
  }
}
