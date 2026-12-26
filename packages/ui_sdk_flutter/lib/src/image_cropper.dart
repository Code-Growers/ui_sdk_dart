import 'package:flutter/gestures.dart' show PointerScrollEvent, GestureBinding;

import 'slider.dart';

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';
import 'control.dart';
import 'host_privacy.dart';

/// Crops, zooms, rotates and flips an image with handles, keys and gestures.
class SdkImageCropper extends StatefulWidget {
  const SdkImageCropper({
    super.key,
    required this.label,
    required this.image,
    required this.controller,
    this.observe = true,
    this.showGrid = true,
  });
  final String label;
  final ImageProvider image;

  /// Registers the cropper for agent observation. A typed primitive that
  /// hosts the cropper observes it instead.
  final bool observe;
  final ImageCropperController controller;
  final bool showGrid;
  @override
  State<SdkImageCropper> createState() => _Cropper();
}

class _Cropper extends State<SdkImageCropper> {
  ImageCropperController get c => widget.controller;
  late SliderController zoomSlider;
  final selectionFocus = FocusNode();
  int focusRequest = 0;
  void bindZoom() {
    focusRequest = c.focusRequest;
    zoomSlider = SliderController(
      min: 1,
      max: c.maxZoom,
      step: .01,
      controlled: true,
      initial: [c.zoom],
      onChange: (event) {
        final continuous = switch (event.reason) {
          SliderReason.drag ||
          SliderReason.trackPress ||
          SliderReason.stepKey ||
          SliderReason.accessibilityAdjust => true,
          _ => false,
        };
        if (!c.setZoom(event.value.single, continuous: continuous)) {
          event.cancel();
        }
      },
      onCommit: (_) => c.finishZoom(),
    );
    c.addListener(syncZoom);
  }

  void syncZoom() {
    zoomSlider.syncValues([c.zoom]);
    if (focusRequest != c.focusRequest) {
      focusRequest = c.focusRequest;
      selectionFocus.requestFocus();
    }
  }

  @override
  void initState() {
    super.initState();
    bindZoom();
    FocusManager.instance.addEarlyKeyEventHandler(escape);
  }

  // Escape puts a dragged crop back wherever focus is, and a dialog around the
  // cropper doesn't close on it.
  KeyEventResult escape(KeyEvent event) {
    if (!c.dragging ||
        event is KeyUpEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    c.cancelDrag();
    return KeyEventResult.handled;
  }

  final wheel = CropWheelGesture();
  ImageStream? stream;
  ImageStreamListener? listener;
  int revision = 0;
  void watchImage() {
    final source = widget.image, controller = c;
    final next = c.inferDimensions
        ? source.resolve(createLocalImageConfiguration(context))
        : null;
    if (next?.key == stream?.key && boundController == c) return;
    boundController = c;
    if (listener case final old?) stream?.removeListener(old);
    final version = ++revision;
    stream = next;
    if (next == null) return;
    void schedule(void Function() change) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && version == revision) change();
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    }

    schedule(() => controller.startImage(source));
    listener = ImageStreamListener(
      (info, _) {
        final width = info.image.width, height = info.image.height;
        info.dispose();
        schedule(() => controller.loadImage(source, width, height));
      },
      onError: (Object error, StackTrace? stack) =>
          schedule(() => controller.failImage(source)),
    );
    next.addListener(listener!);
  }

  ImageCropperController? boundController;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    watchImage();
  }

  @override
  void didUpdateWidget(SdkImageCropper old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      wheel.dispose();
      old.controller.removeListener(syncZoom);
      bindZoom();
    }
    watchImage();
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(escape);
    wheel.dispose();
    c.removeListener(syncZoom);
    selectionFocus.dispose();
    revision++;
    if (listener case final old?) stream?.removeListener(old);
    super.dispose();
  }

  Offset start = Offset.zero;
  double scale = 1, startZoomScale = 1;
  int fingers = 0;
  Offset fraction = Offset.zero;

  Widget gesture(CropHandle handle, double currentScale, Widget child) {
    final step = currentScale.isFinite && currentScale > 0
        ? (1 / currentScale)
              .round()
              .clamp(1, c.shownWidth + c.shownHeight)
              .toDouble()
        : 1.0;
    final dx = handle.vertical
        ? 0.0
        : handle != CropHandle.move && handle.across == 0
        ? -step
        : step;
    final dy = !handle.vertical
        ? 0.0
        : handle.down == 0
        ? -step
        : step;
    final larger = c.adjusted(handle, dx, dy),
        smaller = c.adjusted(handle, -dx, -dy);
    return Semantics(
      label: handle.label,
      slider: true,
      value: c.valueText(handle),
      increasedValue: c.valueText(handle, larger),
      decreasedValue: c.valueText(handle, smaller),
      onIncrease: !c.disabled && larger != c.value
          ? () => c.adjust(handle, dx, dy)
          : null,
      onDecrease: !c.disabled && smaller != c.value
          ? () => c.adjust(handle, -dx, -dy)
          : null,
      enabled: !c.disabled,
      child: Focus(
        focusNode: handle == CropHandle.move ? selectionFocus : null,
        canRequestFocus: !c.disabled,
        onKeyEvent: (_, e) {
          if (e is KeyUpEvent) return KeyEventResult.ignored;
          final keyboard = HardwareKeyboard.instance;
          if (keyboard.isAltPressed ||
              keyboard.isMetaPressed ||
              keyboard.isControlPressed) {
            return KeyEventResult.ignored;
          }
          final key =
              {
                LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
                LogicalKeyboardKey.arrowRight: 'ArrowRight',
                LogicalKeyboardKey.arrowUp: 'ArrowUp',
                LogicalKeyboardKey.arrowDown: 'ArrowDown',
              }[e.logicalKey] ??
              e.character ??
              e.logicalKey.keyLabel;
          if (!c.key(
            handle,
            key,
            scale: currentScale,
            shift: keyboard.isShiftPressed,
          )) {
            return KeyEventResult.ignored;
          }
          return KeyEventResult.handled;
        },
        child: Listener(
          onPointerCancel: (_) => c.cancelDrag(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: c.disabled
                ? null
                : (d) {
                    c.begin();
                    start = d.focalPoint;
                    scale = currentScale;
                    fingers = d.pointerCount;
                    startZoomScale = 1;
                    fraction = Offset(
                      d.localFocalPoint.dx / (c.value.width * scale),
                      d.localFocalPoint.dy / (c.value.height * scale),
                    );
                  },
            onScaleUpdate: c.disabled
                ? null
                : (d) {
                    if (!c.dragging || scale <= 0) return;
                    if (c.frame && fingers != d.pointerCount) {
                      c.rebase();
                      fingers = d.pointerCount;
                      start = d.focalPoint;
                      startZoomScale = d.scale;
                      scale = currentScale;
                      fraction = Offset(
                        d.localFocalPoint.dx / (c.value.width * scale),
                        d.localFocalPoint.dy / (c.value.height * scale),
                      );
                    }
                    if (c.frame && fingers >= 2) {
                      c.pinch(
                        d.scale / startZoomScale,
                        startX: fraction.dx,
                        startY: fraction.dy,
                        focalX:
                            d.localFocalPoint.dx /
                            (c.value.width * currentScale),
                        focalY:
                            d.localFocalPoint.dy /
                            (c.value.height * currentScale),
                      );
                    } else {
                      final delta =
                          (d.focalPoint - start) / scale * (c.frame ? -1 : 1);
                      c.adjust(
                        handle,
                        delta.dx,
                        delta.dy,
                        reason: CropReason.drag,
                        keepRatio: HardwareKeyboard.instance.isShiftPressed,
                      );
                    }
                  },
            onScaleEnd: (_) => c.finish(),
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ControllerView<Object?>(
    controller: c,
    bindObservation: widget.observe
        ? (binding, registry) =>
              c.bindObservation(binding, registry, label: widget.label)
        : null,
    builder: () {
      final v = c.value, b = c.imageBox, s = c.selectionBox;
      return Semantics(
        container: true,
        label: widget.label,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: c.viewportRatio,
              child: LayoutBuilder(
                builder: (_, box) {
                  final w = box.maxWidth,
                      h = box.maxHeight,
                      scale = w / (c.frame ? v.width : c.shownWidth);
                  return Listener(
                    onPointerSignal: (event) {
                      if (event is! PointerScrollEvent ||
                          !c.frame ||
                          c.disabled ||
                          c.crop == null) {
                        return;
                      }
                      GestureBinding.instance.pointerSignalResolver.register(
                        event,
                        (_) {
                          wheel.update(
                            c,
                            event.scrollDelta.dy,
                            event.localPosition.dx / w,
                            event.localPosition.dy / h,
                          );
                        },
                      );
                    },
                    child: ClipRect(
                      child: Stack(
                        children: [
                          Positioned(
                            left: w * b.x,
                            top: h * b.y,
                            width: w * b.w,
                            height: h * b.h,
                            child: Transform.flip(
                              flipX: v.flipX,
                              flipY: v.flipY,
                              child: RotatedBox(
                                quarterTurns: v.rotation ~/ 90,
                                child: Image(
                                  image: widget.image,
                                  fit: BoxFit.fill,
                                  semanticLabel: widget.label,
                                  errorBuilder: c.inferDimensions
                                      ? (_, __, ___) => const SizedBox.shrink()
                                      : null,
                                ),
                              ),
                            ),
                          ),
                          if (c.crop != null)
                            Positioned(
                              left: w * s.x,
                              top: h * s.y,
                              width: w * s.w,
                              height: h * s.h,
                              child: gesture(
                                CropHandle.move,
                                scale,
                                DecoratedBox(
                                  child: widget.showGrid && c.dragging
                                      ? CustomPaint(
                                          painter: _CropGrid(circle: c.circle),
                                        )
                                      : null,
                                  decoration: ShapeDecoration(
                                    shape: c.circle
                                        ? const OvalBorder(
                                            side: BorderSide(
                                              color: Color(0xffffffff),
                                              width: 2,
                                            ),
                                          )
                                        : const RoundedRectangleBorder(
                                            side: BorderSide(
                                              color: Color(0xffffffff),
                                              width: 2,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          if (!c.frame && c.crop != null)
                            for (final handle in CropHandle.values.skip(1))
                              Positioned(
                                left:
                                    w *
                                        (s.x +
                                            s.w *
                                                (handle.name.contains('w')
                                                    ? 0
                                                    : handle.name.contains('e')
                                                    ? 1
                                                    : .5)) -
                                    9,
                                top:
                                    h *
                                        (s.y +
                                            s.h *
                                                (handle.name.contains('n')
                                                    ? 0
                                                    : handle.name.contains('s')
                                                    ? 1
                                                    : .5)) -
                                    9,
                                width: 18,
                                height: 18,
                                child: gesture(
                                  handle,
                                  scale,
                                  const Center(
                                    child: SizedBox(
                                      width: 10,
                                      height: 10,
                                      child: ColoredBox(
                                        color: Color(0xffffffff),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            SizedBox(
              height: 28,
              child: SdkSlider(
                controller: zoomSlider,
                observe: widget.observe || HostPrivacy.of(context) != null,
                thumbLabel: (_) => 'Zoom',
                format: (v) => '${(v * 100).round()}%',
                disabled: c.disabled || c.crop == null,
                track: const SizedBox(
                  height: 2,
                  width: double.infinity,
                  child: ColoredBox(color: Color(0xff888888)),
                ),
                thumbBuilder: (_, __, focused) => SizedBox.square(
                  dimension: focused ? 16 : 12,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xff404040),
                    ),
                  ),
                ),
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final (name, action) in <(String, void Function())>[
                  ('Zoom in', () => c.setZoom(c.zoom * 1.25)),
                  ('Zoom out', () => c.setZoom(c.zoom / 1.25)),
                  ('Rotate', () => c.rotate()),
                  ('Flip horizontally', () => c.flip()),
                  ('Flip vertically', () => c.flip(horizontal: false)),
                  ('Reset', c.reset),
                ])
                  SdkActionControl(
                    button: true,
                    activate: c.disabled || c.crop == null ? null : action,
                    child: Text(name),
                  ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _CropGrid extends CustomPainter {
  const _CropGrid({required this.circle});
  final bool circle;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    if (circle) canvas.clipPath(Path()..addOval(Offset.zero & size));
    final paint = Paint()..color = const Color(0x99ffffff);
    for (final fraction in [1 / 3, 2 / 3]) {
      final x = size.width * fraction, y = size.height * fraction;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CropGrid old) => old.circle != circle;
}
