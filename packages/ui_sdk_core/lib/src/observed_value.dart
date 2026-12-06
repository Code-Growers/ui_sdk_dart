bool sameObservedValue(Object? a, Object? b) {
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.entries.every(
          (e) => b.containsKey(e.key) && sameObservedValue(e.value, b[e.key]),
        );
  }
  if (a is List && b is List) {
    return a.length == b.length &&
        a.indexed.every((pair) => sameObservedValue(pair.$2, b[pair.$1]));
  }
  return a == b;
}
