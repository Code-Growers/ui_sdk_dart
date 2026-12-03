typedef _Ranked<T> = ({T value, num score, int index});

int _bestFirst<T>(_Ranked<T> a, _Ranked<T> b) => a.score == b.score
    ? a.index.compareTo(b.index)
    : b.score.compareTo(a.score);

/// Keep grouped matches together and position each group by its best result.
/// A standalone item is supplied as a group of one.
List<List<T>> rankGroups<T>(
  Iterable<List<T>> groups,
  num Function(T) scoreItem,
) {
  final ranked = <_Ranked<List<T>>>[];
  for (final (index, group) in groups.indexed) {
    final rows = <_Ranked<T>>[];
    for (final (position, item) in group.indexed) {
      final score = scoreItem(item);
      if (score > 0) rows.add((value: item, score: score, index: position));
    }
    if (rows.isEmpty) continue;
    rows.sort(_bestFirst);
    ranked.add((
      value: [for (final row in rows) row.value],
      score: rows.first.score,
      index: index,
    ));
  }
  ranked.sort(_bestFirst);
  return [for (final group in ranked) group.value];
}
