import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'date_picker.dart';
import 'primitive.dart';

/// Hosts a typed [datePickerPrimitive]: its typed fields, trigger, positioned
/// calendar, presets and form values as in [SdkDatePicker].
class SdkDatePickerPart extends StatelessComponent {
  const SdkDatePickerPart({
    super.key,
    this.container,
    this.endLabel = 'End date',
    this.clearLabel = 'Clear',
    this.invalidMessage = 'Invalid date',
    this.presentation = PopupPresentation.popover,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.start,
    this.gap = 4,
    this.keepMounted = false,
    this.onOpenChangeComplete,
  });

  final String? container;
  final String endLabel, clearLabel, invalidMessage;
  final PopupPresentation presentation;
  final PopupSide side;
  final PopupAlign align;
  final double gap;
  final bool keepMounted;
  final void Function(bool open)? onOpenChangeComplete;

  @override
  Component build(BuildContext context) {
    final api = datePickerPrimitive.of(context).api, options = api.options;
    return SdkDatePicker(
      id: api.id,
      label: options.label,
      controller: api.controller,
      name: options.name,
      endName: options.endName,
      form: options.form,
      presets: options.presets,
      container: container,
      endLabel: endLabel,
      clearLabel: clearLabel,
      invalidMessage: invalidMessage,
      presentation: presentation,
      side: side,
      align: align,
      gap: gap,
      keepMounted: keepMounted,
      onOpenChangeComplete: onOpenChangeComplete,
      observe: false,
    );
  }
}
