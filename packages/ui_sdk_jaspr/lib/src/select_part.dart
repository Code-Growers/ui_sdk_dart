import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'primitive.dart';
import 'select.dart';

/// Hosts a typed [selectPrimitive]: its trigger, positioned listbox,
/// keyboard choice, form control and announcements as in [SdkSelect].
/// [optionBuilder] renders each item, typically from the item part's state.
class SdkSelectPart extends StatelessComponent {
  const SdkSelectPart({
    super.key,
    this.optionBuilder,
    this.header,
    this.empty,
    this.container,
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
    this.autocomplete,
    this.onOpenChangeComplete,
  });

  final Component Function(SelectOption option, bool active, bool selected)?
  optionBuilder;
  final Component? header, empty;
  final String? container, clearLabel, searchLabel, autocomplete;
  final PopupPresentation presentation;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset, collisionPadding;
  final bool keepMounted, alignItemWithTrigger, virtualFocus;
  final int? maxLabels;
  final void Function(bool open)? onOpenChangeComplete;

  @override
  Component build(BuildContext context) {
    final api = selectPrimitive.of(context).api, options = api.options;
    return SdkSelect(
      id: api.id,
      label: options.label,
      placeholder: options.placeholder,
      controller: api.controller,
      name: options.name,
      form: options.form,
      optionBuilder: optionBuilder,
      header: header,
      empty: empty,
      container: container,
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
      autocomplete: autocomplete,
      onOpenChangeComplete: onOpenChangeComplete,
      observe: false,
    );
  }
}
