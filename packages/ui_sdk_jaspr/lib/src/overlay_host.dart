import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';
import 'dialog.dart';
import 'toast.dart';

class SdkOverlayHost extends StatefulComponent {
  const SdkOverlayHost({
    super.key,
    required this.child,
    required this.id,
    this.registry,
    this.builder,
  });

  final String id;
  final Component child;
  final SdkOverlays? registry;
  final Component? Function(SdkOverlayEntry)? builder;

  @override
  State<SdkOverlayHost> createState() => _Host();
}

class _Host extends State<SdkOverlayHost> {
  SdkOverlays get registry => component.registry ?? sharedSdkOverlays;
  late void Function() release;

  @override
  void initState() {
    super.initState();
    release = registry.attachHost();
  }

  @override
  void didUpdateComponent(SdkOverlayHost old) {
    super.didUpdateComponent(old);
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

  Component render(SdkOverlayEntry entry) {
    final id = '${component.id}-${entry.id}';
    final override = component.builder?.call(entry);
    if (override != null) return override;
    return switch ((entry.type, entry.data)) {
      ('toaster', final Toaster toaster) => SdkToastRegion(
        id: id,
        toaster: toaster,
        placed: true,
      ),
      ('confirm', final ConfirmQueue<ConfirmOptions> queue) => SdkConfirmHost(
        id: id,
        queue: queue,
        child: Component.fragment([]),
      ),
      _ => Component.fragment([]),
    };
  }

  @override
  Component build(BuildContext context) => ControllerView(
    controller: registry,
    builder: () => Component.fragment([
      component.child,
      for (final entry in registry.entries)
        Component.fragment(key: ValueKey(entry.id), [render(entry)]),
    ]),
  );
}
