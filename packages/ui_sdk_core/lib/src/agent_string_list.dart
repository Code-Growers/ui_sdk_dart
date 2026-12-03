import 'observation.dart';

/// Reads one key or a JSON array of keys before a list-valued agent write.
List<String>? agentStringList(Object? input) {
  if (input is String) return [input];
  if (input is List && input.every((item) => item is String)) {
    return input.cast<String>();
  }
  return null;
}

/// Validates a complete selection before any option change is requested.
List<String>? agentChoiceValues(
  Object? input,
  Iterable<AgentItem> items, {
  bool allowCustomValue = false,
}) {
  final names = agentStringList(input);
  if (names == null) return null;
  final matches = AgentItem.resolveAll(
    items,
    names,
    allowCustomValue: allowCustomValue,
  );
  if (matches == null) return null;
  final values = <String>{};
  for (final item in matches) {
    if (item.disabled || !values.add(item.value)) return null;
  }
  return values.toList();
}
