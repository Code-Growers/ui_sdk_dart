import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'file_input.dart';
import 'native_file.dart';
import 'primitive.dart';

/// Hosts a typed [fileInputPrimitive] whose options carry [SdkNativeFile] handles:
/// the picker and file list as in [SdkFileInput].
class SdkFileInputPart extends StatelessWidget {
  const SdkFileInputPart({
    super.key,
    this.pickLabel = 'Choose files',
    this.removeLabel = 'Remove',
    this.onPick,
    this.onPickError,
  });

  final String pickLabel, removeLabel;
  final Future<List<SdkFile<SdkNativeFile>>> Function()? onPick;
  final void Function(Object error)? onPickError;

  @override
  Widget build(BuildContext context) {
    final api = fileInputPrimitive.of(context).api;
    final controller = api.controller;
    if (controller is! FileInputController<SdkNativeFile>) {
      throw StateError(
        'SdkFileInputPart needs SdkFileInputOptions<SdkNativeFile>.',
      );
    }
    return SdkFileInput(
      label: api.options.label,
      controller: controller,
      pickLabel: pickLabel,
      removeLabel: removeLabel,
      onPick: onPick,
      onPickError: onPickError,
      observe: false,
    );
  }
}
