import 'selection_indicator.dart';

import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'radio.dart';

class SdkSegmentedControl<T extends Object> extends StatelessComponent {
  const SdkSegmentedControl({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    required this.itemBuilder,
    this.itemLabel,
    this.serialize,
    this.name,
    this.form,
    this.required = false,
    this.vertical = false,
    this.followHover = false,
  });
  final String id, label;
  final String? name, form;
  final bool required, vertical, followHover;
  final SegmentedControlController<T> controller;
  final Component Function(T, bool) itemBuilder;
  final String Function(T)? itemLabel, serialize;
  @override
  Component build(BuildContext context) => SdkRadioGroup(
    observationComponent: 'segmented-control',
    id: id,
    label: label,
    controller: controller,
    itemBuilder: itemBuilder,
    itemLabel: itemLabel,
    serialize: serialize,
    name: name,
    form: form,
    required: required,
    vertical: vertical,
    indicator: SelectionIndicator(
      id: '$id-indicator',
      slot: 'segmented-control-indicator',
      prefix: 'segmented-control-indicator',
      item: '[data-slot="segmented-control-item"]',
      selected: '[data-slot="segmented-control-item"][data-checked]',
      vertical: vertical,
      followHover: followHover,
    ),
  );
}
