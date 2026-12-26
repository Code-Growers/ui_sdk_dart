import 'primitive.dart';

/// The triggers a headless popup renders, so an agent can open it only while a
/// person can. Mounted trigger parts decide, each on its own.
class PopupTriggers {
  PopupTriggers(this._context) {
    void rendersAgain() => _stale = true;
    _context
      ..addListener(rendersAgain)
      ..onOptions((_) => rendersAgain())
      ..onDispose(() => _context.removeListener(rendersAgain));
  }

  final PrimitiveContext<Object?, Object?> _context;
  final _parts = <_TriggerPart>[];

  /// The part that builds now, whose builder reads its state.
  _TriggerPart? _building;

  // Whether triggers are enabled whose state was read outside a part, like
  // before it mounts, by id. Those without an id count as one per render.
  final _loose = <String?, bool>{};
  bool _stale = false;

  /// Whether a rendered trigger can be used now, or null while none is
  /// rendered. It asks by a part's props whether that part is enabled, since a
  /// field set can disable one that its props leave enabled.
  bool? Function(bool Function(Map<String, Object?> props) enabled)? rendered;

  void saw(String? id, {Object? payload, required bool disabled}) {
    // Comparing old views repeats old props.
    if (_context.comparing) return;
    if (_partOf(id, payload) case final part?) {
      part
        ..seen = (id, payload)
        ..seenDisabled = disabled;
      return;
    }
    if (_stale) _loose.remove(null);
    _stale = false;
    _loose[id] = !disabled || id == null && _loose[id] == true;
  }

  /// The mounted part a trigger's state is read for, or null when none is known
  /// to be it.
  _TriggerPart? _partOf(String? id, Object? payload) {
    _TriggerPart? only(bool Function(_TriggerPart part) test) {
      final found = _parts.where(test);
      return found.length == 1 ? found.single : null;
    }

    return (id == null ? null : only((part) => part.props['id'] == id)) ??
        _building ??
        only((part) => part.seen == (id, payload));
  }

  PrimitivePartBinding bind(Map<String, Object?> props) {
    final part = _TriggerPart(props);
    _parts.add(part);
    void building() {
      _building = part;
      // Builders run before the next microtask.
      Future.microtask(() {
        if (identical(_building, part)) _building = null;
      });
    }

    building();
    return (
      update: (next) {
        part.props = next;
        building();
      },
      dispose: () {
        _parts.remove(part);
        if (identical(_building, part)) _building = null;
        // One with a new id mounts again at once.
        Future.microtask(() {
          if (_parts.isEmpty) _loose.clear();
        });
      },
    );
  }

  bool _usable(_TriggerPart part) {
    if (part.props['disabled'] == true) return false;
    if (part.seen != null) return !part.seenDisabled;
    return _loose[part.props['id']] ??
        (_loose.isEmpty || _loose.containsValue(true));
  }

  bool _enabled(Map<String, Object?> props) {
    final part = _parts
        .where((part) => identical(part.props, props))
        .firstOrNull;
    return part == null ? props['disabled'] != true : _usable(part);
  }

  /// Whether a trigger is enabled now, or null while there is none.
  bool? get _anyEnabled =>
      rendered?.call(_enabled) ??
      (_parts.isNotEmpty
          ? _parts.any(_usable)
          : _loose.isNotEmpty
          ? _loose.containsValue(true)
          : null);

  /// Whether a person can use one of the triggers now.
  bool get usable => unavailable == null && _anyEnabled == true;

  /// Why the closed popup can't be opened now, or null while it can. A popup
  /// without a trigger is opened by the app, or by an agent.
  String? get unavailable {
    if (_anyEnabled == false) return 'its trigger is disabled';
    return _context.formDisabled && rendered?.call(_enabled) != true
        ? 'the field set around it is disabled'
        : null;
  }
}

/// A mounted trigger part. Its props or those its state is read with, [seen],
/// can disable it.
class _TriggerPart {
  _TriggerPart(this.props);
  Map<String, Object?> props;
  (String?, Object?)? seen;
  bool seenDisabled = false;
}
