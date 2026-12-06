import 'dart:ui' show SemanticsRole;

import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'primitive.dart';

abstract class _Gauge extends StatelessWidget {
  const _Gauge({
    super.key,
    required this.label,
    required this.value,
    this.min = 0,
    this.max = 100,
    this.builder,
    this.valueLabel,
    this.formattedValueLabel,
    this.labels = const [],
    this.format,
    this.formatOptions,
    this.locale,
    this.showLabel = false,
    this.showValue = false,
  });
  final String label;
  final double? value;
  final double min, max;
  final String? locale;
  final Widget Function(GaugeReading)? builder;
  final String Function(GaugeReading)? valueLabel;
  final GaugeFormatter? format;
  final NumberInputFormat? formatOptions;
  final GaugeValueLabel? formattedValueLabel;
  final List<GaugeLabel> labels;
  final bool showLabel, showValue;
  GaugeKind get kind;
  @override
  Widget build(BuildContext context) => SdkPrimitive(
    definition: kind == GaugeKind.progress ? progressPrimitive : meterPrimitive,
    options: GaugeOptions(
      kind: kind,
      value: value,
      min: min,
      max: max,
      locale:
          locale ??
          Localizations.maybeLocaleOf(context)?.toLanguageTag() ??
          'en',
      format: format,
      formatOptions: formatOptions,
      valueLabel: valueLabel,
      formattedValueLabel: formattedValueLabel,
    ),
    builder: (instance) {
      final view = instance.parts.part.resolve(GaugePart.root);
      final determinate = kind == GaugeKind.progress && view.percent != null;
      final nativeValue = determinate ? view.reading.percentText : view.spoken;
      return Semantics(
        container: true,
        excludeSemantics: true,
        role: kind == GaugeKind.meter
            ? null
            : determinate
            ? SemanticsRole.progressBar
            : SemanticsRole.loadingSpinner,
        minValue: determinate ? '0' : null,
        maxValue: determinate ? '100' : null,
        hint: determinate && nativeValue != view.spoken ? view.spoken : null,
        label: labels.isEmpty
            ? label
            : [if (showLabel) label, ...labels.map((l) => l.text)].join(" "),
        value: nativeValue,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showLabel) Text(label),
            for (final part in labels) Text(part.text),
            if (builder case final custom?)
              custom(view.reading)
            else
              SizedBox(
                height: 4,
                width: double.infinity,
                child: ColoredBox(
                  color: const Color(0x22000000),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: view.reading.fraction ?? 0,
                      heightFactor: 1,
                      child: const ColoredBox(color: Color(0xff606060)),
                    ),
                  ),
                ),
              ),
            if (showValue) Text(view.formatted),
          ],
        ),
      );
    },
  );
}

/// Shows how far a task has progressed, or that it is still working.
class SdkProgress extends _Gauge {
  const SdkProgress({
    super.key,
    required super.label,
    super.value,
    super.min,
    super.max,
    super.builder,
    super.valueLabel,
    super.formattedValueLabel,
    super.labels,
    super.format,
    super.formatOptions,
    super.locale,
    super.showLabel,
    super.showValue,
  });
  @override
  GaugeKind get kind => GaugeKind.progress;
}

/// Shows a value within a known range, such as disk usage.
class SdkMeter extends _Gauge {
  const SdkMeter({
    super.key,
    required super.label,
    required double value,
    super.min,
    super.max,
    super.builder,
    super.valueLabel,
    super.formattedValueLabel,
    super.labels,
    super.format,
    super.formatOptions,
    super.locale,
    super.showLabel,
    super.showValue,
  }) : super(value: value);
  @override
  GaugeKind get kind => GaugeKind.meter;
  @override
  double get value => super.value!;
}
