import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'date_input.dart';
import 'primitive.dart';

/// Hosts a typed [dateInputPrimitive] or [timeInputPrimitive]: its segments,
/// keyboard stepping, paste and hidden form value as in [SdkDateInput].
class SdkDateInputPart extends StatelessComponent {
  const SdkDateInputPart({super.key, this.partLabel, this.invalidMessage});

  final String Function(DatePart part)? partLabel;
  final String? invalidMessage;

  @override
  Component build(BuildContext context) {
    final api =
        (dateInputPrimitive.maybeOf(context) ?? timeInputPrimitive.of(context))
            .api;
    final options = api.options;
    return SdkDateInput(
      id: api.id,
      label: options.label,
      controller: api.controller,
      name: options.name,
      form: options.form,
      partLabel: partLabel,
      invalidMessage: invalidMessage ?? 'Enter a valid value.',
      observe: false,
    );
  }
}
