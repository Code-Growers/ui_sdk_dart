import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'host_privacy.dart';
import 'image_cropper.dart';
import 'primitive.dart';

/// Hosts a typed [imageCropperPrimitive] over [image]: its selection,
/// handles, gestures and keyboard editing as in [SdkImageCropper]. Without
/// an [image], the options' `src` loads as a network image.
class SdkImageCropperPart extends StatelessWidget {
  const SdkImageCropperPart({super.key, this.image, this.showGrid = true});

  final ImageProvider? image;
  final bool showGrid;

  @override
  Widget build(BuildContext context) {
    final instance = imageCropperPrimitive.of(context),
        api = instance.api,
        options = api.options;
    return HostPrivacy(
      host: instance.context,
      child: SdkImageCropper(
        label: options.label,
        image: image ?? NetworkImage(options.src),
        controller: api.controller,
        showGrid: showGrid,
        observe: false,
      ),
    );
  }
}
