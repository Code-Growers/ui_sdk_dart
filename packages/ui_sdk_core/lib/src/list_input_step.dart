/// List movement while the search editor retains keyboard focus.
({int delta, bool edge})? listInputStep(
  String key, {
  bool apple = false,
  bool control = false,
  bool meta = false,
  bool alt = false,
  bool shift = false,
}) {
  final emacs = apple && control && !meta && !alt && !shift;
  return switch (key) {
    'ArrowDown' => (delta: 1, edge: meta),
    'ArrowUp' when !alt => (delta: -1, edge: meta),
    'PageDown' => (delta: 10, edge: false),
    'PageUp' => (delta: -10, edge: false),
    'n' when emacs => (delta: 1, edge: false),
    'p' when emacs => (delta: -1, edge: false),
    _ => null,
  };
}
