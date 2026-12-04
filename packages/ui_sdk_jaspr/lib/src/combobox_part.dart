import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'combobox.dart';
import 'primitive.dart';

/// Hosts a typed [comboboxPrimitive]: its input, chips, positioned list,
/// keyboard choice and form control as in [SdkCombobox]. [optionBuilder]
/// renders each item, typically from the item part's state.
class SdkComboboxPart extends StatelessComponent {
  const SdkComboboxPart({
    super.key,
    this.optionBuilder,
    this.header,
    this.empty,
    this.container,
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

  final Component Function(SelectOption option, bool active, bool selected)?
  optionBuilder;
  final Component? header, empty;
  final String? container, triggerLabel, clearLabel;
  final PopupPresentation presentation;
  final PopupSide side;
  final PopupAlign align;
  final double gap;
  final bool keepMounted, inputInPopup;
  final void Function(bool open)? onOpenChangeComplete;

  @override
  Component build(BuildContext context) {
    final api = comboboxPrimitive.of(context).api, options = api.options;
    return SdkCombobox(
      id: api.id,
      label: options.label,
      controller: api.controller,
      placeholder: options.placeholder,
      name: options.name,
      form: options.form,
      required: options.required,
      optionBuilder: optionBuilder,
      header: header,
      empty: empty,
      container: container,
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
class SdkAutocompletePart extends StatelessComponent {
  const SdkAutocompletePart({
    super.key,
    this.optionBuilder,
    this.header,
    this.empty,
    this.container,
    this.presentation = PopupPresentation.popover,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.start,
    this.gap = 4,
    this.keepMounted = false,
    this.triggerLabel,
    this.clearLabel,
    this.onOpenChangeComplete,
  });

  final Component Function(SelectOption option, bool active, bool selected)?
  optionBuilder;
  final Component? header, empty;
  final String? container, triggerLabel, clearLabel;
  final PopupPresentation presentation;
  final PopupSide side;
  final PopupAlign align;
  final double gap;
  final bool keepMounted;
  final void Function(bool open)? onOpenChangeComplete;

  @override
  Component build(BuildContext context) {
    final api = autocompletePrimitive.of(context).api, options = api.options;
    return SdkAutocomplete(
      id: api.id,
      label: options.label,
      controller: api.controller,
      placeholder: options.placeholder,
      name: options.name,
      form: options.form,
      required: options.required,
      optionBuilder: optionBuilder,
      header: header,
      empty: empty,
      container: container,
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
