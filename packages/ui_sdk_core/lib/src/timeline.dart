import 'controller.dart';

enum TimelineStatus { complete, current, upcoming }

class TimelineItem {
  const TimelineItem(
    this.value,
    this.title, {
    this.status,
    this.time,
    this.description,
  });
  final String value, title;
  final String? time, description;
  final TimelineStatus? status;
}

class TimelineController with ControllerNotifications {
  TimelineController(
    Iterable<TimelineItem> items, {
    bool horizontal = false,
    bool loop = true,
    bool feed = false,
    bool busy = false,
  }) : _busy = busy,
       _horizontal = horizontal,
       _loop = loop,
       _feed = feed {
    replaceItems(items);
  }
  bool _horizontal, _loop, _feed;
  bool get horizontal => _horizontal;
  bool get loop => _loop;
  bool get feed => _feed;
  void configure({bool? horizontal, bool? loop, bool? feed, bool? busy}) {
    if ((horizontal ?? _horizontal) == _horizontal &&
        (loop ?? _loop) == _loop &&
        (feed ?? _feed) == _feed &&
        (busy ?? _busy) == _busy) {
      return;
    }
    _horizontal = horizontal ?? _horizontal;
    _loop = loop ?? _loop;
    _feed = feed ?? _feed;
    _busy = busy ?? _busy;
    notifyListeners();
  }

  bool _busy;
  bool get busy => _busy;
  set busy(bool value) {
    if (_busy == value) return;
    _busy = value;
    notifyListeners();
  }

  List<TimelineItem> _items = const [];
  List<TimelineItem> get items => _items;
  String? _active;
  String? get active => _active;
  int _focusRequest = 0;
  int get focusRequest => _focusRequest;

  void replaceItems(Iterable<TimelineItem> values) {
    final next = List<TimelineItem>.unmodifiable(values);
    final keys = next.map((item) => item.value).toSet();
    if (keys.contains('') || keys.length != next.length) {
      throw ArgumentError('Timeline values must be unique and nonempty.');
    }
    _items = next;
    if (!keys.contains(_active)) {
      _active =
          next
              .where((item) => item.status == TimelineStatus.current)
              .firstOrNull
              ?.value ??
          next.firstOrNull?.value;
    }
    notifyListeners();
  }

  void didFocus(String value) {
    if (value == active || !items.any((item) => item.value == value)) return;
    _active = value;
    notifyListeners();
  }

  bool focus([String? value]) {
    final target = value ?? active;
    if (target == null || !items.any((item) => item.value == target)) {
      return false;
    }
    _active = target;
    _focusRequest++;
    notifyListeners();
    return true;
  }

  bool key(
    String from,
    String key, {
    bool rtl = false,
    bool insideControl = false,
    bool modified = false,
  }) {
    if (modified) return false;
    final index = items.indexWhere((item) => item.value == from);
    if (index < 0) return false;
    final page = key == 'PageUp' || key == 'PageDown';
    if (page && !feed || insideControl && !page) return false;
    if (!page && (key == 'Home' || key == 'End')) {
      return focus((key == 'Home' ? items.first : items.last).value);
    }
    final step = switch (key) {
      'PageDown' => 1,
      'PageUp' => -1,
      'ArrowDown' when !horizontal => 1,
      'ArrowUp' when !horizontal => -1,
      'ArrowLeft' when horizontal => rtl ? 1 : -1,
      'ArrowRight' when horizontal => rtl ? -1 : 1,
      _ => 0,
    };
    if (step == 0) return false;
    var target = index + step;
    if (target < 0 || target >= items.length) {
      if (page || !loop) return false;
      target %= items.length;
    }
    return focus(items[target].value);
  }
}
