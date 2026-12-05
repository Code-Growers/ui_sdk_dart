import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'color_picker.dart';
import 'primitive.dart';

/// Hosts a typed [colorPickerPrimitive]: its area, channel sliders, text
/// input, swatches, eye dropper and form value as in [SdkColorPicker].
class SdkColorPickerPart extends StatelessComponent {
  const SdkColorPickerPart({
    super.key,
    this.sampleColor,
    this.eyeDropperLabel = 'Pick a screen color',
  });

  final Future<String?> Function()? sampleColor;
  final String eyeDropperLabel;

  @override
  Component build(BuildContext context) {
    final api = colorPickerPrimitive.of(context).api, options = api.options;
    return SdkColorPicker(
      id: api.id,
      label: options.label,
      controller: api.controller,
      swatches: options.swatches,
      sampleColor: sampleColor,
      eyeDropperLabel: eyeDropperLabel,
      name: options.name,
      form: options.form,
      observe: false,
    );
  }
}
