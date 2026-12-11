import 'token_input.dart';

part 'primitive_schema_data.dart';

/// Option and slot-property descriptions from the pinned public primitive API.
class PrimitiveSchema {
  const PrimitiveSchema(this.options, this.slots);
  final Map<String, SchemaField> options;
  final Map<String, Map<String, SchemaField>> slots;

  /// Read kebab-case attributes, omitting absent values. A slot may inherit
  /// declared properties from the nearest part, supplied in [ancestors].
  Map<String, Object?> readAttributes(
    Map<String, String> attributes, {
    String? slot,
    Map<String, Object?> ancestors = const {},
  }) {
    final fields = slot == null ? options : slots[slot];
    if (fields == null) throw ArgumentError.value(slot, 'slot');
    final result = <String, Object?>{};
    for (final entry in fields.entries) {
      final name = entry.key, field = entry.value;
      final attr = name.replaceAllMapped(
        RegExp('[A-Z]'),
        (m) => '-${m[0]!.toLowerCase()}',
      );
      final text = attributes[attr];
      if (text == null) {
        if (field.from case final path?) {
          Object? value = ancestors;
          final keys = path.split('.');
          for (final key in keys) {
            value = value is Map ? value[key] : null;
          }
          if (keys.length == 1 && value is Map) value = value[name];
          if (value != null) result[name] = value;
        }
        continue;
      }
      final value = field._parse(name, text);
      if (!identical(value, _absent)) result[name] = value;
    }
    return result;
  }
}

final _absent = Object();

class SchemaField {
  const SchemaField(this.kind, {this.from, this.required = false})
    : _listParser = null;

  /// Uses the same text syntax for a list-valued attribute and its agent setter.
  /// Return null or throw FormatException for invalid text.
  const SchemaField.parsedList(
    List<Object?>? Function(String) parse, {
    this.from,
    this.required = false,
  }) : kind = 'list',
       _listParser = parse;

  final List<Object?>? Function(String)? _listParser;
  final String kind;
  final String? from;
  final bool required;

  /// A scalar string names one item unless the option declares a text parser.
  List<Object?>? listArgument(Object? input) {
    if (input is List<Object?>) return input;
    // A single number is a one-thumb slider's whole value.
    if (input is num && kind == 'range') return [input];
    if (input is! String) return null;
    if (_listParser == null &&
        !const {'numberList', 'snapList', 'tokens'}.contains(kind)) {
      return [input];
    }
    final result = _parse('', input);
    return result is List<Object?> ? result : null;
  }

  Object? _parse(String name, String text) {
    if (_listParser case final parse?) {
      try {
        return parse(text) ?? _absent;
      } on FormatException {
        return _absent;
      }
    }

    num? number(String s) {
      final v = num.tryParse(s.trim());
      return v == null || v.isNaN ? null : v;
    }

    Object snap(String s) => RegExp(r'^[\d.]+$').hasMatch(s.trim())
        ? number(s) ?? double.nan
        : s.trim();
    switch (kind) {
      case 'boolean':
        return name == 'disabled' || name == 'required' || text != 'false';
      case 'number':
        return number(text) ?? _absent;
      case 'list':
        return text
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
      case 'modal':
      case 'pointerModal':
        if (text == 'pointer' || kind == 'modal' && text == 'trap-focus') {
          return text;
        }
        return text != 'false';
      case 'snap':
        return snap(text);
      case 'snapList':
        return text.split(',').map(snap).toList();
      case 'shortcut':
        return text.isEmpty || text == 'none' ? null : text;
      case 'checked':
        return text == 'indeterminate' ? text : text != 'false';
      case 'pressed':
        return text == 'mixed' ? text : text != 'false';
      case 'boolOrText':
        return text.isEmpty || text == 'true'
            ? true
            : text == 'false'
            ? false
            : text;
      case 'autoHighlight':
        return text == 'always' || text == 'selected' ? text : text != 'false';
      case 'selectFilter':
      case 'comboboxFilter':
      case 'autocompleteFilter':
      case 'commandFilter':
        if (text == 'false') return false;
        if (text == 'contains' ||
            text == 'startsWith' ||
            text == 'fuzzy' &&
                (kind == 'commandFilter' || kind == 'autocompleteFilter')) {
          return text;
        }
        return kind == 'commandFilter' ? 'fuzzy' : 'contains';
      case 'range':
        final values = text.split('/').map(number).toList();
        if (values.any((n) => n == null || !n.isFinite)) return _absent;
        return values.length == 1 ? values.first : values.cast<num>();
      case 'nullableNumber':
        final n = number(text);
        return n != null && n.isFinite ? n : null;
      case 'gamut':
        return text == 'false' ? false : text;
      case 'tokens':
        return const TokenCodec().parse(text);
      case 'pattern':
        if (const {'digits', 'letters', 'alphanumeric'}.contains(text)) {
          return text;
        }
        try {
          return RegExp(text);
        } on FormatException {
          return 'digits';
        }
      case 'numberList':
        return text
            .split(',')
            .map((v) => v.trim().isEmpty ? 0 : number(v) ?? double.nan)
            .toList();
      case 'size':
        return RegExp(r'^\s*-?[\d.]+\s*$').hasMatch(text)
            ? number(text) ?? double.nan
            : text;
      case 'autoNumber':
        return text == 'auto'
            ? text
            : text.trim().isEmpty
            ? 0
            : number(text) ?? double.nan;
      default:
        return text;
    }
  }
}
