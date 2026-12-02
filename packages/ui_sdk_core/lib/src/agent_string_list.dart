/// Reads one key or a JSON array of keys before a list-valued agent write.
List<String>? agentStringList(Object? input) {
  if (input is String) return [input];
  if (input is List && input.every((item) => item is String)) {
    return input.cast<String>();
  }
  return null;
}
