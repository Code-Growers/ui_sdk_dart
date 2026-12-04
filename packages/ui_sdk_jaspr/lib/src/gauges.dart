import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'primitive.dart';
import 'dom_tree.dart' show pageLocale, composedParent;

abstract class _Gauge extends StatefulComponent {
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
    this.id,
    this.showLabel = false,
    this.showValue = false,
  });
  final String label;
  final String? id, locale;
  final double? value;
  final double min, max;
  final Component Function(GaugeReading)? builder;
  final String Function(GaugeReading)? valueLabel;
  final GaugeFormatter? format;
  final NumberInputFormat? formatOptions;
  final GaugeValueLabel? formattedValueLabel;
  final List<GaugeLabel> labels;
  final bool showLabel, showValue;
  GaugeKind get kind;
  @override
  State<_Gauge> createState() => _GaugeState();
}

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
    super.id,
    super.showLabel,
    super.showValue,
  });
  @override
  GaugeKind get kind => GaugeKind.progress;
}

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
    super.id,
    super.showLabel,
    super.showValue,
  }) : super(value: value);
  @override
  GaugeKind get kind => GaugeKind.meter;
  @override
  double get value => super.value!;
}

class _GaugeState extends State<_Gauge> {
  final root = GlobalNodeKey<web.HTMLElement>();
  String language = 'en';
  web.MutationObserver? observer;

  void updateLocale() {
    final element = root.currentNode;
    if (!mounted || element == null || component.locale != null) return;
    final next = pageLocale(element) ?? 'en';
    if (next != language) setState(() => language = next);
  }

  void bindLocale() {
    observer?.disconnect();
    if (!mounted || component.locale != null) return;
    updateLocale();
    final watcher = observer ??= web.MutationObserver(
      (() => updateLocale()).toJS,
    );
    final options = web.MutationObserverInit(
      attributes: true,
      attributeFilter: ['lang'.toJS].toJS,
    );
    for (
      web.Element? element = root.currentNode;
      element != null;
      element = composedParent(element)
    ) {
      watcher.observe(element, options);
    }
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) context.binding.addPostFrameCallback(bindLocale);
  }

  @override
  void didUpdateComponent(_Gauge oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (kIsWeb) context.binding.addPostFrameCallback(bindLocale);
  }

  @override
  void dispose() {
    observer?.disconnect();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final w = component;
    return SdkPrimitive(
      definition: w.kind == GaugeKind.progress
          ? progressPrimitive
          : meterPrimitive,
      options: GaugeOptions(
        kind: w.kind,
        min: w.min,
        max: w.max,
        value: w.value,
        valueLabel: w.valueLabel,
        formattedValueLabel: w.formattedValueLabel,
        locale: w.locale ?? language,
        format: w.format,
        formatOptions: w.formatOptions,
      ),
      builder: (instance) {
        final view = instance.parts.part.resolve(GaugePart.root);
        Map<String, String> attrs(GaugePart p) => view.attributes(
          p,
          id: w.id,
          label: w.label,
          hasLabel: w.showLabel,
          labelIds: w.labels.map((label) => label.id),
        );
        return div(key: root, id: w.id, attributes: attrs(GaugePart.root), [
          if (w.showLabel)
            span(attributes: attrs(GaugePart.label), [.text(w.label)]),
          for (final label in w.labels)
            span(id: label.id, attributes: view.attributes(GaugePart.label), [
              .text(label.text),
            ]),
          if (w.builder case final builder?)
            builder(view.reading)
          else
            div(attributes: attrs(GaugePart.track), [
              div(attributes: attrs(GaugePart.indicator), []),
            ]),
          if (w.showValue)
            span(attributes: attrs(GaugePart.value), [.text(view.formatted)]),
        ]);
      },
    );
  }
}
