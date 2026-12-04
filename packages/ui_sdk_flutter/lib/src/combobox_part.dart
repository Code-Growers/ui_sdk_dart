import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'combobox.dart';
import 'primitive.dart';

/// Hosts a typed [comboboxPrimitive]: its input, chips, positioned list and
/// keyboard choice as in [SdkCombobox]. [optionBuilder] renders each item,
/// typically from the item part's state.
class SdkComboboxPart extends StatelessWidget {
  const SdkComboboxPart({
    super.key,
    this.optionBuilder,
    this.header,
    this.empty,
    this.presentation = PopupPresentation.popover,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.start,
    this.gap = 4,
    this.keepMounted = false,
    this.triggerLabel,
    this.clearLabel,
    this.inputInPopup = false,
    this.onOpenChangeComplete,
  });

  final Widget Function(SelectOption option, bool active, bool selected)?
  optionBuilder;
  final Widget? header, empty;
  final String? triggerLabel, clearLabel;
  final PopupPresentation presentation;
  final PopupSide side;
  final PopupAlign align;
  final double gap;
  final bool keepMounted, inputInPopup;
  final ValueChanged<bool>? onOpenChangeComplete;

  @override
  Widget build(BuildContext context) {
    final api = comboboxPrimitive.of(context).api, options = api.options;
    return SdkCombobox(
      label: options.label,
      controller: api.controller,
      placeholder: options.placeholder,
      required: options.required,
      optionBuilder: optionBuilder,
      header: header,
      empty: empty,
      presentation: presentation,
      side: side,
      align: align,
      gap: gap,
      keepMounted: keepMounted,
      triggerLabel: triggerLabel,
      clearLabel: clearLabel,
      inputInPopup: inputInPopup,
      onOpenChangeComplete: onOpenChangeComplete,
      observe: false,
    );
  }
}

/// Hosts a typed [autocompletePrimitive] as [SdkAutocomplete] does.
class SdkAutocompletePart extends StatelessWidget {
  const SdkAutocompletePart({
    super.key,
    this.optionBuilder,
    this.header,
    this.empty,
    this.presentation = PopupPresentation.popover,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.start,
    this.gap = 4,
    this.keepMounted = false,
    this.triggerLabel,
    this.clearLabel,
    this.onOpenChangeComplete,
  });

  final Widget Function(SelectOption option, bool active, bool selected)?
  optionBuilder;
  final Widget? header, empty;
  final String? triggerLabel, clearLabel;
  final PopupPresentation presentation;
  final PopupSide side;
  final PopupAlign align;
  final double gap;
  final bool keepMounted;
  final ValueChanged<bool>? onOpenChangeComplete;

  @override
  Widget build(BuildContext context) {
    final api = autocompletePrimitive.of(context).api, options = api.options;
    return SdkAutocomplete(
      label: options.label,
      controller: api.controller,
      placeholder: options.placeholder,
      optionBuilder: optionBuilder,
      header: header,
      empty: empty,
      presentation: presentation,
      side: side,
      align: align,
      gap: gap,
      keepMounted: keepMounted,
      triggerLabel: triggerLabel,
      clearLabel: clearLabel,
      onOpenChangeComplete: onOpenChangeComplete,
      observe: false,
    );
  }
}
