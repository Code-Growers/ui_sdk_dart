import 'number_format.dart';
import "primitive.dart";
import 'dart:math' as math;

enum ProgressStatus { indeterminate, progressing, complete }

class GaugeReading {
  GaugeReading._(this.value, this.min, this.max);
  factory GaugeReading.progress(
    double? value, {
    double min = 0,
    double max = 100,
  }) => GaugeReading._normalized(
    value == null
        ? null
        : value.isFinite
        ? value
        : 0,
    min,
    max,
  );
  factory GaugeReading.meter(
    double value, {
    double min = 0,
    double max = 100,
  }) => GaugeReading._normalized(
    value.isFinite
        ? value
        : min.isFinite
        ? min
        : 0,
    min,
    max,
  );
  factory GaugeReading._normalized(double? value, double min, double max) {
    final lower = min.isFinite ? min : 0.0;
    return GaugeReading._(
      value,
      lower,
      math.max(lower, max.isFinite ? max : 100.0),
    );
  }
  final double? value;
  final double min, max;
  double? get bounded => value?.clamp(min, max);
  double? get fraction {
    final current = value;
    if (current == null) return null;
    if (max == min) return current >= max ? 1 : 0;
    return (bounded! - min) / (max - min);
  }

  ProgressStatus get status => value == null
      ? ProgressStatus.indeterminate
      : value! >= max
      ? ProgressStatus.complete
      : ProgressStatus.progressing;
  String get percentText =>
      fraction == null ? '' : '${(fraction! * 100).round()}%';
}

typedef GaugeFormatter = String Function(GaugeReading reading, String locale);

enum GaugeKind { progress, meter }

class GaugeLabel {
  const GaugeLabel(this.id, this.text);
  final String id, text;
}

typedef GaugeValueLabel =
    String Function(GaugeReading reading, String formatted);

enum GaugePart { root, track, indicator, label, value }

class GaugeOptions {
  const GaugeOptions({
    required this.kind,
    this.value,
    this.min = 0,
    this.max = 100,
    this.locale = 'en',
    this.format,
    this.formatOptions,
    this.valueLabel,
    this.formattedValueLabel,
  });
  final GaugeKind kind;
  final double? value;
  final double min, max;
  final String locale;
  final GaugeFormatter? format;
  final NumberInputFormat? formatOptions;
  final GaugeValueLabel? formattedValueLabel;
  final String Function(GaugeReading reading)? valueLabel;
}

class GaugeView {
  GaugeView(this.options)
    : reading = options.kind == GaugeKind.progress
          ? GaugeReading.progress(
              options.value,
              min: options.min,
              max: options.max,
            )
          : GaugeReading.meter(
              options.value ?? double.nan,
              min: options.min,
              max: options.max,
            );
  final GaugeOptions options;
  final GaugeReading reading;
  late final String formatted = _formatValue();

  String _formatValue() {
    if (reading.value == null) return '';
    if (options.format case final format?) {
      return format(reading, options.locale);
    }
    final number =
        options.formatOptions ??
        const NumberInputFormat(style: NumberInputStyle.percent);
    return formatNumber(
      number.style == NumberInputStyle.percent
          ? reading.fraction
          : reading.value,
      locale: options.locale,
      options: number,
    );
  }

  late final String spoken =
      options.formattedValueLabel?.call(reading, formatted) ??
      options.valueLabel?.call(reading) ??
      formatted;
  double? get percent =>
      reading.fraction == null ? null : reading.fraction! * 100;

  /// Views that show the same are equal, so options handed over again
  /// unchanged, with new inline formatters, tell no subscriber.
  @override
  bool operator ==(Object other) =>
      other is GaugeView &&
      other.options.kind == options.kind &&
      other.reading.value == reading.value &&
      other.reading.min == reading.min &&
      other.reading.max == reading.max &&
      other.options.locale == options.locale &&
      (other.options.valueLabel == null) == (options.valueLabel == null) &&
      (other.options.formattedValueLabel == null) ==
          (options.formattedValueLabel == null) &&
      other.formatted == formatted &&
      other.spoken == spoken;

  @override
  int get hashCode =>
      Object.hash(options.kind, reading.value, reading.min, reading.max);

  String _number(double n) => n.toString().replaceFirst(RegExp(r'\.0$'), '');
  String? get width => percent == null
      ? null
      : '${_number((percent! * 10000).round() / 10000)}%';
  Map<String, String> attributes(
    GaugePart part, {
    String? id,
    String? label,
    bool hasLabel = false,
    Iterable<String> labelIds = const [],
  }) {
    final kind = options.kind.name,
        progress = options.kind == GaugeKind.progress;
    final ids = {if (id != null && hasLabel) '$id-label', ...labelIds};
    return {
      'data-slot': part == GaugePart.root ? kind : '$kind-${part.name}',
      if (progress) 'data-${reading.status.name}': '',
      if (part == GaugePart.root) ...{
        'role': progress ? 'progressbar' : 'meter',
        if (label != null) 'aria-label': label,
        if (ids.isNotEmpty) 'aria-labelledby': ids.join(' '),
        'aria-valuemin': _number(reading.min),
        'aria-valuemax': _number(reading.max),
        if (reading.bounded case final n?) 'aria-valuenow': _number(n),
        if (spoken.isNotEmpty ||
            options.valueLabel != null ||
            options.formattedValueLabel != null)
          'aria-valuetext': spoken,
        if (width != null) 'style': '--$kind-value:$width',
      },
      if (part == GaugePart.label && id != null) 'id': '$id-label',
      if (part == GaugePart.indicator && width != null)
        'style': 'inset-inline-start:0;width:$width',
      if (part == GaugePart.value) 'aria-hidden': 'true',
    };
  }
}

typedef GaugeParts = ({PrimitiveSlot<GaugePart, GaugeView> part});
PrimitiveDefinition<GaugeOptions, GaugeView, void, GaugeParts> _definition(
  GaugeKind kind,
) => PrimitiveDefinition(
  name: kind.name,
  initial: GaugeView.new,
  sync: (options, _) => GaugeView(options),
  api: (_) {},
  parts: (context, _) =>
      (part: PrimitiveSlot<GaugePart, GaugeView>((_) => context.state)),
);
final progressPrimitive = _definition(GaugeKind.progress);
final meterPrimitive = _definition(GaugeKind.meter);
