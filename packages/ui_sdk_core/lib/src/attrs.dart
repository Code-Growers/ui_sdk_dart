import 'toggle.dart' show CheckState;

/// `data-open` or `data-closed`, never both. Every part that opens writes these.
Map<String, String> openAttrs(bool open) =>
    open ? const {'data-open': ''} : const {'data-closed': ''};

/// `data-checked`, `data-unchecked` or `data-indeterminate`. Every part with a
/// checked state writes these.
Map<String, String> checkedAttrs(CheckState checked) => switch (checked) {
  CheckState.checked => const {'data-checked': ''},
  CheckState.unchecked => const {'data-unchecked': ''},
  CheckState.mixed => const {'data-indeterminate': ''},
};

final _unsafeIdPart = RegExp(r'[\s%]');

/// A value made safe inside an id, like `'$id-item-${idPart(value)}'`. Values
/// may hold spaces or `%`, which would break an `aria-controls` or
/// `aria-labelledby` reference.
String idPart(String value) => value.replaceAllMapped(
  _unsafeIdPart,
  (match) => Uri.encodeComponent(match[0]!),
);
