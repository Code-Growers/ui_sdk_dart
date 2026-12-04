import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'date_input.dart';
import 'primitive.dart';

/// Hosts a typed [dateInputPrimitive] or [timeInputPrimitive]: its segments
/// and keyboard stepping as in [SdkDateInput].
class SdkDateInputPart extends StatelessWidget {
  const SdkDateInputPart({
    super.key,
    this.partLabel,
    this.style,
    this.invalidMessage = 'Enter a valid value.',
  });

  final String Function(DatePart part)? partLabel;
  final TextStyle? style;
  final String invalidMessage;

  @override
  Widget build(BuildContext context) {
    final api =
        (dateInputPrimitive.maybeOf(context) ?? timeInputPrimitive.of(context))
            .api;
    return SdkDateInput(
      label: api.options.label,
      controller: api.controller,
      partLabel: partLabel,
      style: style,
      invalidMessage: invalidMessage,
      observe: false,
    );
  }
}
