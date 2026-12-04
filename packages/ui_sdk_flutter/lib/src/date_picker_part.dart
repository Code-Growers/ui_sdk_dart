import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'date_picker.dart';
import 'primitive.dart';

/// Hosts a typed [datePickerPrimitive]: its typed fields, trigger,
/// positioned calendar and presets as in [SdkDatePicker].
class SdkDatePickerPart extends StatelessWidget {
  const SdkDatePickerPart({
    super.key,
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

  final String endLabel, clearLabel, invalidMessage;
  final PopupPresentation presentation;
  final PopupSide side;
  final PopupAlign align;
  final double gap;
  final bool keepMounted;
  final ValueChanged<bool>? onOpenChangeComplete;

  @override
  Widget build(BuildContext context) {
    final api = datePickerPrimitive.of(context).api, options = api.options;
    return SdkDatePicker(
      label: options.label,
      controller: api.controller,
      presets: options.presets,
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
