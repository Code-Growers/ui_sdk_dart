import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'primitive.dart';
import 'select.dart';

/// Hosts a typed [selectPrimitive]: its trigger, positioned listbox,
/// keyboard choice and form field as in [SdkSelect]. [optionBuilder] renders
/// each item, typically from the item part's state.
class SdkSelectPart extends StatelessWidget {
  const SdkSelectPart({
    super.key,
    required this.triggerBuilder,
    required this.optionBuilder,
    this.multiTriggerBuilder,
    this.header,
    this.empty,
    this.presentation = PopupPresentation.popover,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.start,
    this.gap = 4,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.keepMounted = false,
    this.alignItemWithTrigger = false,
    this.virtualFocus = true,
    this.maxLabels,
    this.clearLabel,
    this.searchLabel,
    this.onOpenChangeComplete,
  });

  final Widget Function(SelectOption? selected, bool open, bool focused)
  triggerBuilder;
  final Widget Function(List<SelectOption> selected, bool open, bool focused)?
  multiTriggerBuilder;
  final Widget Function(SelectOption option, bool active, bool selected)
  optionBuilder;
  final Widget? header, empty;
  final String? clearLabel, searchLabel;
  final PopupPresentation presentation;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset, collisionPadding;
  final bool keepMounted, alignItemWithTrigger, virtualFocus;
  final int? maxLabels;
  final ValueChanged<bool>? onOpenChangeComplete;

  @override
  Widget build(BuildContext context) {
    final api = selectPrimitive.of(context).api;
    return SdkSelect(
      label: api.options.label,
      controller: api.controller,
      triggerBuilder: triggerBuilder,
      multiTriggerBuilder: multiTriggerBuilder,
      optionBuilder: optionBuilder,
      header: header,
      empty: empty,
      presentation: presentation,
      side: side,
      align: align,
      gap: gap,
      alignOffset: alignOffset,
      collisionPadding: collisionPadding,
      keepMounted: keepMounted,
      alignItemWithTrigger: alignItemWithTrigger,
      virtualFocus: virtualFocus,
      maxLabels: maxLabels,
      clearLabel: clearLabel,
      searchLabel: searchLabel,
      onOpenChangeComplete: onOpenChangeComplete,
      observe: false,
    );
  }
}
