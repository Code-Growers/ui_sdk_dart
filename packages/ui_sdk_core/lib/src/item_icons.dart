import 'dart:async';

/// The icons of a list's items by key, for a value that shows the selected
/// item's icon. An icon is remembered after its item leaves, as what `keep`
/// leaves, like a label, so a closed list's value keeps showing it.
class ItemIcons {
  ItemIcons(this._changed);
  final void Function() _changed;
  final _icons = <String, Object>{};
  bool _queued = false;

  /// The icon of an item.
  Object? get(String key) => _icons[key];

  /// Remembers an item's icon until another replaces it. The returned cleanup
  /// leaves what [keep] makes of it, or the icon itself without [keep].
  void Function() register(
    String key,
    Object icon, [
    Object Function(Object icon)? keep,
  ]) {
    _icons[key] = icon;
    _change();
    return () {
      if (identical(_icons[key], icon) && keep != null) {
        _icons[key] = keep(icon);
      }
    };
  }

  /// The selected item's icon while exactly one item is selected.
  Object? selected(List<String> keys) =>
      keys.length == 1 ? get(keys.single) : null;

  // Batched, since a long list registers all at once.
  void _change() {
    if (_queued) return;
    _queued = true;
    scheduleMicrotask(() {
      _queued = false;
      _changed();
    });
  }
}

/// The selected item's icon outside the list: [present] while one item is
/// selected and its icon is known. It is decoration, [hidden] from assistive
/// technology.
typedef ValueIconState = ({bool present, Object? icon, bool hidden});
