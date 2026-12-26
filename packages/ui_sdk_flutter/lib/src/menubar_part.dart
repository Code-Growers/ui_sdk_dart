import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'host_privacy.dart';
import 'menubar.dart';
import 'primitive.dart';

/// Hosts the root part of a typed [menubarPrimitive]: its roving triggers,
/// shortcuts and open-menu switching as in [SdkMenubar].
class SdkMenubarPart extends StatelessWidget {
  const SdkMenubarPart({super.key});

  @override
  Widget build(BuildContext context) {
    final instance = menubarPrimitive.of(context), api = instance.api;
    return HostPrivacy(
      host: instance.context,
      child: SdkMenubar(
        label: api.options.label,
        controller: api.controller,
        observe: false,
      ),
    );
  }
}
