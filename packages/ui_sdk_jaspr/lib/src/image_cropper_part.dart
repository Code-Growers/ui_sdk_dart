import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'image_cropper.dart';
import 'primitive.dart';

/// Hosts a typed [imageCropperPrimitive]: its image, selection, handles,
/// pointer, wheel and keyboard editing as in [SdkImageCropper].
class SdkImageCropperPart extends StatelessComponent {
  const SdkImageCropperPart({super.key, this.showGrid = true});

  final bool showGrid;

  @override
  Component build(BuildContext context) {
    final api = imageCropperPrimitive.of(context).api, options = api.options;
    return SdkImageCropper(
      id: api.id,
      label: options.label,
      src: options.src,
      controller: api.controller,
      showGrid: showGrid,
      observe: false,
    );
  }
}
