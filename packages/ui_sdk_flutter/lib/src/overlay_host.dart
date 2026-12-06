import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';
import 'dialog.dart';
import 'toast.dart';

/// Hosts the toasts and confirmations an app opens from code with an
/// [SdkOverlays] registry.
class SdkOverlayHost extends StatefulWidget {
  const SdkOverlayHost({
    super.key,
    required this.child,
    this.registry,
    this.builder,
  });

  final Widget child;
  final SdkOverlays? registry;
  final Widget? Function(BuildContext, SdkOverlayEntry)? builder;

  @override
  State<SdkOverlayHost> createState() => _Host();
}

class _Host extends State<SdkOverlayHost> {
  SdkOverlays get registry => widget.registry ?? sharedSdkOverlays;
  late void Function() release;

  @override
  void initState() {
    super.initState();
    release = registry.attachHost();
  }

  @override
  void didUpdateWidget(SdkOverlayHost old) {
    super.didUpdateWidget(old);
    if ((old.registry ?? sharedSdkOverlays) != registry) {
      release();
      release = registry.attachHost();
    }
  }

  @override
  void dispose() {
    release();
    super.dispose();
  }

  Widget render(SdkOverlayEntry entry) {
    return switch ((entry.type, entry.data)) {
      ('toaster', final Toaster toaster) => SdkToastRegion(
        toaster: toaster,
        placed: true,
      ),
      ('confirm', final ConfirmQueue<ConfirmOptions> queue) => SdkConfirmHost(
        queue: queue,
        child: const SizedBox.shrink(),
      ),
      _ => const SizedBox.shrink(),
    };
  }

  @override
  Widget build(BuildContext context) => ControllerView(
    controller: registry,
    builder: () => Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        for (final entry in registry.entries)
          if (widget.builder?.call(context, entry) case final override?)
            Positioned.fill(key: ValueKey(entry.id), child: override)
          else
            Positioned(
              key: ValueKey(entry.id),
              width: 0,
              height: 0,
              child: render(entry),
            ),
      ],
    ),
  );
}
