import 'text_match.dart';

/// Matches a short run of keystrokes against roving items in display order.
class Typeahead {
  late final _clock = Stopwatch()..start();
  Duration? _lastInput;
  String _query = '';
  String? _repeatedKey;
  Duration time(Duration? elapsed) => elapsed ?? _clock.elapsed;

  bool active(Duration now) =>
      _lastInput != null &&
      now - _lastInput! < const Duration(milliseconds: 500);

  void reset() {
    _lastInput = null;
    _query = '';
  }

  T? search<T>(
    String key,
    List<T> values,
    int current,
    String Function(T) label,
    Duration now,
  ) {
    if (!active(now)) reset();
    if (key == ' ' && _query.isEmpty) return null;
    _lastInput = now;
    final normalized = foldText(key);
    final folded = normalized.isEmpty ? key : normalized;
    final first = _query.isEmpty;
    if (first) {
      _repeatedKey = folded;
    } else if (_repeatedKey != folded) {
      _repeatedKey = null;
    }
    _query += folded;
    T? find(String prefix, int start) {
      for (var i = 0; i < values.length; i++) {
        final value = values[(start + i) % values.length];
        if (foldText(label(value)).trim().startsWith(prefix)) return value;
      }
      return null;
    }

    final match = find(
      _query,
      first ? current + 1 : current.clamp(0, values.length),
    );
    if (match != null) return match;
    // Prefer a literal prefix such as "aa" before cycling through A items.
    if (!first && _repeatedKey != null) {
      return find(folded, current + 1);
    }
    return null;
  }
}

/// Whether a key press types a character a typeahead should search for: one
/// printable character, without a shortcut modifier.
bool isTypeaheadKey(
  String key, {
  bool ctrl = false,
  bool meta = false,
  bool alt = false,
}) => key.length == 1 && !ctrl && !meta && !alt;
