import 'text_match.dart';
import 'typeahead.dart';

/// An entry of the data a list shows: an item, a separator, or a group of
/// items under a label. Mirrors upstream's `ListData`.
sealed class ListEntry<T> {
  const ListEntry();
}

/// An item a list shows, with its [key], [label], search [keywords] and the
/// app's own [value].
final class ListItem<T> extends ListEntry<T> {
  const ListItem(
    this.key,
    this.label, {
    this.value,
    this.keywords = const [],
    this.disabled = false,
  });

  final String key, label;
  final T? value;
  final List<String> keywords;
  final bool disabled;
}

/// A line between entries. Filtering keeps one only between kept entries.
final class ListSeparator<T> extends ListEntry<T> {
  const ListSeparator();
}

/// Items under a [label]. Filtering keeps a group only while some of its
/// items match.
final class ListGroup<T> extends ListEntry<T> {
  const ListGroup(this.label, this.items);

  final String label;
  final List<ListItem<T>> items;
}

/// How [filterListData] matches a query against an item's label and keywords.
enum ListFilterMode { contains, startsWith }

/// Whether text matches a query the way [mode] asks, with case and accents
/// folded. An empty query matches everything.
bool textMatches(String text, String query, ListFilterMode mode) {
  final needle = foldText(query.trim());
  return needle.isEmpty ||
      itemMatchesNeedle(
        text,
        const [],
        needle,
        startsWith: mode == ListFilterMode.startsWith,
      );
}

/// The data a list shows for [query]: matching items, groups that still have
/// some, and separators only between what's left, so none leads, trails or
/// doubles.
///
/// With neither [mode] nor [match], or with an empty query, the data comes
/// back as it is. [match] decides for itself, and wins over [mode].
List<ListEntry<T>> filterListData<T>(
  List<ListEntry<T>> data,
  String query, {
  ListFilterMode? mode,
  bool Function(ListItem<T> item, String query)? match,
}) {
  if (mode == null && match == null) return data;
  final trimmed = query.trim();
  if (trimmed.isEmpty) return data;
  final needle = foldText(trimmed);
  if (match == null && needle.isEmpty) return data;
  bool matches(ListItem<T> item) =>
      match?.call(item, query) ??
      itemMatchesNeedle(
        item.label,
        item.keywords,
        needle,
        startsWith: mode == ListFilterMode.startsWith,
      );
  final result = <ListEntry<T>>[];
  // A separator waits for the next kept entry.
  ListEntry<T>? separator;
  void keep(ListEntry<T> entry) {
    if (separator != null && result.isNotEmpty) result.add(separator!);
    separator = null;
    result.add(entry);
  }

  for (final entry in data) {
    switch (entry) {
      case ListSeparator<T>():
        separator = entry;
      case ListGroup<T>(:final label, :final items):
        final kept = [
          for (final item in items)
            if (matches(item)) item,
        ];
        if (kept.isNotEmpty) keep(ListGroup<T>(label, kept));
      case ListItem<T>():
        if (matches(entry)) keep(entry);
    }
  }
  return result;
}

/// An item of flattened list data, with the group it sits in.
typedef FlatListItem<T> = ({ListItem<T> item, ListGroup<T>? group});

/// The items of [data] in order, each with its group. Separators go.
List<FlatListItem<T>> flattenListData<T>(List<ListEntry<T>> data) => [
  for (final entry in data)
    ...switch (entry) {
      ListItem<T>() => [(item: entry, group: null)],
      ListGroup<T>() => [
        for (final item in entry.items) (item: item, group: entry),
      ],
      ListSeparator<T>() => const [],
    },
];

int _moveIndex(int index, int step, int count, bool loop) {
  final next = index + step;
  if (loop) return ((next % count) + count) % count;
  return next.clamp(0, count - 1);
}

/// Moves a highlight through list data and finds items by typing, the way
/// upstream's filtered listbox does.
///
/// Without [skipDisabled], every item takes the highlight, disabled ones
/// included. With it, steps pass over disabled items, and a step from a
/// disabled item, like one a press highlighted, counts from where it sits.
/// The arrows wrap when [loop] says so; a page step stops at the ends.
final class ListNavigator<T> {
  ListNavigator({
    required List<ListEntry<T>> Function() data,
    String Function()? query,
    ListFilterMode? mode = ListFilterMode.contains,
    bool Function()? loop,
    this.skipDisabled = false,
    this.highlighted,
    this.onHighlight,
  }) : _data = data,
       _query = query ?? (() => ''),
       _mode = mode,
       _loop = loop ?? (() => true);

  final List<ListEntry<T>> Function() _data;
  final String Function() _query;
  final ListFilterMode? _mode;
  final bool Function() _loop;
  final bool skipDisabled;
  final void Function(String? key)? onHighlight;
  final _typeahead = Typeahead();

  /// The highlighted item's key.
  String? highlighted;

  /// The items that match the query, in order.
  List<ListItem<T>> get items => [
    for (final flat in flattenListData(
      filterListData(_data(), _query(), mode: _mode),
    ))
      flat.item,
  ];

  /// The key a step from the highlight lands on, or the first or last item's
  /// for [first] and [last], without moving there. Null for an empty list, or
  /// one where every item is disabled while it skips them.
  String? stepKey(int step, {bool first = false, bool last = false}) {
    final all = items;
    final count = all.length;
    if (count == 0) return null;
    final edge = first || last;
    final loop = !edge && _loop() && step.abs() == 1;
    final current = highlighted;
    final currentIndex = current == null
        ? -1
        : all.indexWhere((item) => item.key == current);
    if (!skipDisabled) {
      if (first) return all.first.key;
      if (last) return all.last.key;
      if (currentIndex != -1) {
        return all[_moveIndex(currentIndex, step, count, loop)].key;
      }
      return all[step > 0 ? 0 : count - 1].key;
    }
    String? firstEnabled(Iterable<int> indexes) {
      for (final i in indexes) {
        if (!all[i].disabled) return all[i].key;
      }
      return null;
    }

    Iterable<int> range(int from, int to) sync* {
      if (from <= to) {
        for (var i = from; i <= to; i++) {
          yield i;
        }
      } else {
        for (var i = from; i >= to; i--) {
          yield i;
        }
      }
    }

    if (first) return firstEnabled(range(0, count - 1));
    if (last) return firstEnabled(range(count - 1, 0));
    if (currentIndex == -1) {
      return step > 0
          ? firstEnabled(range(0, count - 1))
          : firstEnabled(range(count - 1, 0));
    }
    bool anyEnabled(Iterable<int> indexes) =>
        indexes.any((i) => !all[i].disabled);
    if (step == 1 || step == -1) {
      final forward = step == 1;
      final ahead = forward
          ? (currentIndex + 1 <= count - 1
                ? range(currentIndex + 1, count - 1)
                : const <int>[])
          : (currentIndex - 1 >= 0
                ? range(currentIndex - 1, 0)
                : const <int>[]);
      final found = firstEnabled(ahead);
      if (found != null) return found;
      if (loop) {
        return firstEnabled(
          forward ? range(0, currentIndex) : range(count - 1, currentIndex),
        );
      }
      if (!all[currentIndex].disabled) return all[currentIndex].key;
      // Past the end from a disabled item, the highlight stays on it.
      final behind = forward
          ? (currentIndex > 0 ? range(0, currentIndex - 1) : const <int>[])
          : (currentIndex < count - 1
                ? range(currentIndex + 1, count - 1)
                : const <int>[]);
      return anyEnabled(behind) ? all[currentIndex].key : null;
    }
    final enabled = <ListItem<T>>[];
    var index = -1, before = 0;
    for (var i = 0; i < count; i++) {
      if (all[i].disabled) continue;
      if (i == currentIndex) {
        index = enabled.length;
      } else if (i < currentIndex) {
        before++;
      }
      enabled.add(all[i]);
    }
    if (enabled.isEmpty) return null;
    if (index != -1) {
      return enabled[_moveIndex(index, step, enabled.length, loop)].key;
    }
    // From a skipped item, a step counts from where it sits.
    if (!loop && before == (step > 0 ? enabled.length : 0)) {
      return all[currentIndex].key;
    }
    return enabled[_moveIndex(
          step > 0 ? before - 1 : before,
          step,
          enabled.length,
          loop,
        )]
        .key;
  }

  /// Moves the highlight by [step], or to the first or last item.
  void move(int step, {bool first = false, bool last = false}) {
    final key = stepKey(step, first: first, last: last);
    if (key == null) return;
    highlighted = key;
    onHighlight?.call(key);
  }

  /// The next enabled item whose label starts with what the user typed,
  /// after [from]. Disabled items never match.
  ListItem<T>? search(String char, String? from, {Duration? now}) {
    final list = items;
    return _typeahead.search<ListItem<T>>(
      char,
      list,
      list.indexWhere((item) => item.key == from),
      (item) => item.disabled ? '' : item.label,
      _typeahead.time(now),
    );
  }

  /// Forgets what was typed, so the next key starts a new search.
  void resetTyping() => _typeahead.reset();
}
