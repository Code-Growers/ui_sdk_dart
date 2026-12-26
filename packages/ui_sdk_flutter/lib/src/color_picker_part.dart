import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'color_picker.dart';
import 'host_privacy.dart';
import 'primitive.dart';

/// Hosts a typed [colorPickerPrimitive]: its area, channel sliders, text
/// input, swatches and eye dropper as in [SdkColorPicker].
class SdkColorPickerPart extends StatelessWidget {
  const SdkColorPickerPart({
    super.key,
    this.sampleColor,
    this.eyeDropperLabel = 'Pick a screen color',
  });

  final Future<String?> Function()? sampleColor;
  final String eyeDropperLabel;

  @override
  Widget build(BuildContext context) {
    final instance = colorPickerPrimitive.of(context),
        api = instance.api,
        options = api.options;
    return HostPrivacy(
      host: instance.context,
      child: SdkColorPicker(
        label: options.label,
        controller: api.controller,
        swatches: options.swatches,
        sampleColor: sampleColor,
        eyeDropperLabel: eyeDropperLabel,
        observe: false,
      ),
    );
  }
}
