import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'file_input.dart';
import 'primitive.dart';

/// Hosts a typed [fileInputPrimitive] whose options carry browser files:
/// the native input, picker, drop and paste targets and the file list as in
/// [SdkFileInput].
class SdkFileInputPart extends StatelessComponent {
  const SdkFileInputPart({
    super.key,
    this.documentDrop = false,
    this.dropTarget,
    this.pasteTarget,
    this.pickLabel = 'Choose files',
    this.removeLabel = 'Remove',
    this.onReadError,
  });

  final bool documentDrop;
  final String? dropTarget, pasteTarget;
  final String pickLabel, removeLabel;
  final void Function(Object error)? onReadError;

  @override
  Component build(BuildContext context) {
    final api = fileInputPrimitive.of(context).api, options = api.options;
    final controller = api.controller;
    if (controller is! FileInputController<web.File>) {
      throw StateError('SdkFileInputPart needs SdkFileInputOptions<web.File>.');
    }
    return SdkFileInput(
      id: api.id,
      label: options.label,
      controller: controller,
      name: options.name,
      form: options.form,
      capture: options.capture,
      documentDrop: documentDrop,
      dropTarget: dropTarget,
      pasteTarget: pasteTarget,
      pickLabel: pickLabel,
      removeLabel: removeLabel,
      onReadError: onReadError,
      observe: false,
    );
  }
}
