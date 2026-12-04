import 'dart:async';

import 'primitive.dart';
import 'primitive_schema.dart';
import 'timeline.dart';

class SdkTimelineOptions {
  const SdkTimelineOptions({
    this.controller,
    this.horizontal = false,
    this.loop = true,
    this.feed = false,
    this.busy = false,
  });

  /// A supplied controller keeps its own items and configuration. Without
  /// one, the item parts are the items.
  final TimelineController? controller;
  final bool horizontal, loop;

  /// A feed pages between items with Page Up and Page Down.
  final bool feed;

  /// More items are loading.
  final bool busy;
}

class TimelineItemProps {
  const TimelineItemProps(this.value, {this.status});
  final String value;
  final TimelineStatus? status;
}

/// An item is a focus stop: [active] marks the one Tab reaches. Report focus
/// with [focused] and keys with [key].
typedef TimelineItemState = ({
  String value,
  TimelineStatus? status,
  bool active,
  int position,
  int count,
  bool last,
  void Function() focused,
  bool Function(String key, {bool rtl, bool insideControl, bool modified}) key,
});
typedef TimelineTextState = ({String value, TimelineStatus? status, bool last});
typedef TimelineParts = ({
  PrimitiveSlot<void, ({bool horizontal, bool feed, bool busy, String? active})>
  root,
  PrimitiveSlot<TimelineItemProps, TimelineItemState> item,
  PrimitiveSlot<String, TimelineTextState> marker,
  PrimitiveSlot<String, TimelineTextState> connector,
  PrimitiveSlot<String, TimelineTextState> time,
  PrimitiveSlot<String, TimelineTextState> title,
  PrimitiveSlot<String, TimelineTextState> description,
});

class _Registered {
  _Registered(this.value, this.status);
  String value;
  TimelineStatus? status;
}

TimelineStatus? _status(Object? value) => switch (value) {
  final TimelineStatus status => status,
  final String name =>
    TimelineStatus.values.where((s) => s.name == name).firstOrNull,
  _ => null,
};

class TimelineApi {
  TimelineApi._(this._context) {
    TimelineController? supplied;
    void Function()? detach;
    void bind(SdkTimelineOptions options) {
      if (detach == null || !identical(options.controller, supplied)) {
        detach?.call();
        supplied = options.controller;
        _controller = supplied ?? _owned;
        _request = _controller.focusRequest;
        detach = _context.listenTo(_controller, () {
          if (_controller.focusRequest != _request) {
            _request = _controller.focusRequest;
            if (_controller.active case final value?) _focus?.call(value);
          }
          if (!_context.setState(_controller.active)) {
            _context.notifyListeners();
          }
        });
      }
      if (supplied == null) {
        _owned.configure(
          horizontal: options.horizontal,
          loop: options.loop,
          feed: options.feed,
          busy: options.busy,
        );
      }
      _context.setState(_controller.active);
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() => detach?.call());
  }

  final PrimitiveContext<SdkTimelineOptions, String?> _context;
  final _owned = TimelineController(const []);
  late TimelineController _controller;
  TimelineController get controller => _controller;
  final _registered = <_Registered>[];
  int _request = 0;
  bool _syncing = false;
  void Function(String value)? _focus;
  List<String> Function()? _order;

  /// Moves focus to the rendered item with a value.
  void bindFocusHandler(void Function(String value) focus) => _focus = focus;

  /// Reads the values of the rendered items in display order.
  void bindOrder(List<String> Function() order) => _order = order;

  bool focus([String? value]) => _context.mounted && controller.focus(value);

  /// Rebuilds an owned controller's items from the mounted item parts.
  void syncItems() {
    if (!_context.mounted || _context.options.controller != null) return;
    final byValue = {for (final r in _registered) r.value: r};
    final order = _order?.call().where(byValue.containsKey).toList();
    final values = [
      ...?order,
      for (final r in _registered)
        if (order == null || !order.contains(r.value)) r.value,
    ];
    final next = [
      for (final value in values)
        TimelineItem(value, value, status: byValue[value]!.status),
    ];
    final current = _owned.items;
    if (current.length == next.length &&
        [
          for (var i = 0; i < next.length; i++)
            current[i].value == next[i].value &&
                current[i].status == next[i].status,
        ].every((same) => same)) {
      return;
    }
    _owned.replaceItems(next);
  }

  void _schedule() {
    if (_syncing) return;
    _syncing = true;
    scheduleMicrotask(() {
      _syncing = false;
      syncItems();
    });
  }

  PrimitivePartBinding _item(Map<String, Object?> props) {
    final entry = _Registered(
      props['value'] as String? ?? '',
      _status(props['status']),
    );
    _registered.add(entry);
    _schedule();
    var bound = true;
    return (
      update: (props) {
        final value = props['value'] as String? ?? '';
        final status = _status(props['status']);
        if (value == entry.value && status == entry.status) return;
        entry
          ..value = value
          ..status = status;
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

  int _index(String value) =>
      controller.items.indexWhere((item) => item.value == value);

  TimelineStatus? _statusOf(String value) {
    final i = _index(value);
    return i < 0 ? null : controller.items[i].status;
  }

  TimelineTextState _text(String value) => (
    value: value,
    status: _statusOf(value),
    last: _index(value) == controller.items.length - 1,
  );

  TimelineItemState _itemState(TimelineItemProps props) {
    final i = _index(props.value);
    return (
      value: props.value,
      status: props.status ?? _statusOf(props.value),
      active: controller.active == props.value,
      position: i + 1,
      count: controller.items.length,
      last: i == controller.items.length - 1,
      focused: () {
        if (_context.mounted) controller.didFocus(props.value);
      },
      key: (key, {rtl = false, insideControl = false, modified = false}) =>
          _context.mounted &&
          controller.key(
            props.value,
            key,
            rtl: rtl,
            insideControl: insideControl,
            modified: modified,
          ),
    );
  }
}

final timelinePrimitive =
    PrimitiveDefinition<
      SdkTimelineOptions,
      String?,
      TimelineApi,
      TimelineParts
    >(
      name: 'timeline',
      schema: primitiveSchemas['timeline']!,
      initial: (options) => options.controller?.active,
      api: TimelineApi._,
      bindings: (api) => {'item': api._item},
      parts: (_, api) => (
        root:
            PrimitiveSlot<
              void,
              ({bool horizontal, bool feed, bool busy, String? active})
            >(
              (_) => (
                horizontal: api.controller.horizontal,
                feed: api.controller.feed,
                busy: api.controller.busy,
                active: api.controller.active,
              ),
            ),
        item: PrimitiveSlot<TimelineItemProps, TimelineItemState>(
          api._itemState,
        ),
        marker: PrimitiveSlot<String, TimelineTextState>(api._text),
        connector: PrimitiveSlot<String, TimelineTextState>(api._text),
        time: PrimitiveSlot<String, TimelineTextState>(api._text),
        title: PrimitiveSlot<String, TimelineTextState>(api._text),
        description: PrimitiveSlot<String, TimelineTextState>(api._text),
      ),
    );
