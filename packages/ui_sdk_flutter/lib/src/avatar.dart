import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A picture of a person or thing that falls back to initials or other content
/// while the image loads or fails.
class SdkAvatar extends StatefulWidget {
  const SdkAvatar({
    super.key,
    required this.label,
    required this.fallback,
    this.image,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.delay = Duration.zero,
    this.onStatus,
  });
  final String label;
  final ImageProvider? image;
  final double? width, height;
  final BoxFit fit;
  final Widget fallback;
  final Duration delay;
  final void Function(AvatarStatus, AvatarReason)? onStatus;
  @override
  State<SdkAvatar> createState() => _AvatarState();
}

class _AvatarState extends State<SdkAvatar> {
  late final state = AvatarController(
    delay: widget.delay,
    onStatus: (s, r) => widget.onStatus?.call(s, r),
  );
  int request = 0;
  void refresh() => setState(() {});
  @override
  void initState() {
    super.initState();
    state.mount();
    request = state.sourceChanged(hasImage: widget.image != null);
    state.addListener(refresh);
  }

  @override
  void didUpdateWidget(SdkAvatar old) {
    super.didUpdateWidget(old);
    state.setDelay(widget.delay);
    if (widget.image != old.image) {
      request = state.sourceChanged(hasImage: widget.image != null);
    }
  }

  void settled(int generation, bool loaded) {
    if (state.status == (loaded ? AvatarStatus.loaded : AvatarStatus.error)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) state.settle(generation, loaded: loaded);
    });
  }

  @override
  void dispose() {
    state.removeListener(refresh);
    state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final generation = request;
    final fallback = state.showFallback
        ? widget.fallback
        : const SizedBox.shrink();
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: widget.image == null
          ? fallback
          : Image(
              image: widget.image!,
              semanticLabel: widget.label,
              fit: widget.fit,
              gaplessPlayback: true,
              frameBuilder: (_, child, frame, sync) {
                if (sync || frame != null) {
                  settled(generation, true);
                  return child;
                }
                return state.status == AvatarStatus.loaded ? child : fallback;
              },
              errorBuilder: (_, error, stack) {
                settled(generation, false);
                return state.delayElapsed
                    ? widget.fallback
                    : const SizedBox.shrink();
              },
            ),
    );
  }
}
