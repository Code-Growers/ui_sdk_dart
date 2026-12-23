/// Options the page hides, like one shown only in some states, are out of the
/// keys' reach.
mixin HiddenOptions {
  /// Whether the page hides a rendered option. A renderer whose app can hide
  /// options on its own, like with CSS, sets it. A list that isn't showing,
  /// like a closed popup's, should hide none.
  bool Function(String value)? hidesOption;

  /// The [items] the keys can move to [from] an option, which stays among them.
  List<T> reachableOptions<T>(
    Iterable<T> items,
    String Function(T item) key,
    String? from,
  ) {
    final hides = hidesOption;
    if (hides == null) return items.toList();
    return [
      for (final item in items)
        if (key(item) == from || !hides(key(item))) item,
    ];
  }
}
