import 'controller.dart';
import 'image_cropper.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

class SdkImageCropperOptions {
  /// Renders [controller]'s crop of [src].
  const SdkImageCropperOptions({
    required this.id,
    required ImageCropperController this.controller,
    this.src = '',
    this.label = 'Crop image',
  }) : width = null,
       height = null,
       crop = null,
       defaultCrop = null,
       onCropChange = null,
       onCropCommit = null,
       frame = false,
       aspectRatio = null,
       circle = false,
       minWidth = 1,
       minHeight = 1,
       maxZoom = 10,
       disabled = false;

  /// A non-null [crop] gives ownership of the crop to the caller. Without
  /// [width] and [height] the renderer reports the loaded image's size.
  const SdkImageCropperOptions.declarative({
    required this.id,
    this.src = '',
    this.label = 'Crop image',
    this.width,
    this.height,
    this.crop,
    this.defaultCrop,
    this.onCropChange,
    this.onCropCommit,
    this.frame = false,
    this.aspectRatio,
    this.circle = false,
    this.minWidth = 1,
    this.minHeight = 1,
    this.maxZoom = 10,
    this.disabled = false,
  }) : controller = null;

  /// Prefixes the image and handle ids.
  final String id;
  final ImageCropperController? controller;
  final String src, label;
  final int? width, height;
  final CropValue? crop, defaultCrop;
  final void Function(ValueChange<CropValue, CropReason> change)? onCropChange;
  final void Function(CropValue crop, CropReason reason)? onCropCommit;

  /// Pans and zooms the image behind a fixed frame instead of moving a
  /// selection over it.
  final bool frame;
  final double? aspectRatio;
  final bool circle;
  final int minWidth, minHeight;
  final double maxZoom;
  final bool disabled;
}

typedef CropBox = ({double x, double y, double w, double h});

/// A move or resize handle. [begin], [drag] and [end] follow a pointer whose
/// travel is given in image pixels; [key] handles arrows and zoom keys.
typedef CropHandleState = ({
  String id,
  CropHandle handle,
  String label,
  String valueText,
  int min,
  int value,
  int max,
  bool disabled,
  void Function() begin,
  bool Function(double dx, double dy, {bool keepRatio}) drag,
  void Function() end,
  bool Function(String key, {double scale, bool shift}) key,
});

typedef ImageCropperParts = ({
  PrimitiveSlot<
    void,
    ({
      CropLoadStatus status,
      bool disabled,
      bool dragging,
      bool frame,
      bool circle,
    })
  >
  root,
  PrimitiveSlot<void, ({double ratio, int focusRequest})> viewport,
  PrimitiveSlot<
    void,
    ({
      String id,
      String src,
      CropBox box,
      CropValue crop,
      void Function(Object source) start,
      void Function(Object source, int width, int height) load,
      void Function(Object source) fail,
    })
  >
  image,
  PrimitiveSlot<void, ({CropBox box, bool circle, CropValue? crop})> selection,
  PrimitiveSlot<void, ({CropBox box, bool visible})> grid,
  PrimitiveSlot<CropHandle, CropHandleState> handle,
  PrimitiveSlot<
    void,
    ({
      double value,
      double min,
      double max,
      bool disabled,
      bool Function(double zoom) set,
    })
  >
  zoom,
  PrimitiveSlot<void, ({bool disabled, bool Function({bool clockwise}) press})>
  rotate,
  PrimitiveSlot<String, ({bool disabled, bool Function() press})> flip,
});

class ImageCropperApi {
  ImageCropperApi._(this._context) {
    SdkImageCropperOptions? previous;
    void bind(SdkImageCropperOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          (old.crop == null) != (options.crop == null) ||
          old.src != options.src ||
          old.width != options.width ||
          old.height != options.height ||
          old.frame != options.frame ||
          old.circle != options.circle ||
          old.minWidth != options.minWidth ||
          old.minHeight != options.minHeight ||
          old.maxZoom != options.maxZoom ||
          old.disabled != options.disabled ||
          // A default crop given before the first image loads still starts it.
          old.defaultCrop != options.defaultCrop && _controller.crop == null) {
        _use(_build(keep: old != null && old.src == options.src));
      } else {
        // A new ratio fits the crop about its middle, as the crop is.
        if (old.aspectRatio != options.aspectRatio) {
          _controller.setAspect(
            (options.aspectRatio ?? 0) > 0 ? options.aspectRatio : null,
          );
        }
        if (options.crop case final crop? when crop != _controller.crop) {
          _controller.sync(crop);
        }
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() => _detach?.call());
  }

  final PrimitiveContext<SdkImageCropperOptions, CropValue?> _context;
  late ImageCropperController _controller;
  void Function()? _detach;

  ImageCropperController get controller => _controller;
  SdkImageCropperOptions get options => _context.options;
  String get id => options.id;
  bool get disabled => _controller.disabled || _context.formDisabled;
  bool get _locked => !_context.mounted || disabled;

  // A field set stops a person and an agent, not the app's own code.
  bool get _refuses => !_context.mounted || _controller.disabled;

  bool setCrop(CropValue crop) => !_refuses && _controller.setCrop(crop);

  /// Restores the initial crop.
  bool reset() => !_refuses && _controller.reset();

  ImageCropperController _build({required bool keep}) {
    final o = options;
    return ImageCropperController(
      width: o.width,
      height: o.height,
      initialCrop: o.crop ?? (keep ? _controller.crop : null) ?? o.defaultCrop,
      circle: o.circle,
      aspect: o.aspectRatio,
      minWidth: o.minWidth,
      minHeight: o.minHeight,
      maxZoom: o.maxZoom,
      frame: o.frame,
      disabled: o.disabled,
      controlled: o.crop != null,
      onChange: (change) => _context.options.onCropChange?.call(change),
      onCommit: (crop, reason) =>
          _context.options.onCropCommit?.call(crop, reason),
    );
  }

  void _use(ImageCropperController next) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    _controller = next;
    _detach = _context.listenTo(next, () {
      if (!_context.setState(next.crop)) _context.notifyListeners();
    });
    _context.setState(next.crop);
  }

  CropHandleState _handle(CropHandle handle) {
    final c = _controller;
    final (min, value, max) = c.handleRange(handle);
    return (
      id: '$id-${handle.name}',
      handle: handle,
      label: handle.label,
      valueText: c.valueText(handle),
      min: min,
      value: value,
      max: max,
      disabled: disabled || c.crop == null,
      begin: () {
        if (!_locked) c.begin();
      },
      drag: (dx, dy, {keepRatio = false}) =>
          !_locked &&
          c.dragging &&
          c.adjust(
            handle,
            dx,
            dy,
            keepRatio: keepRatio,
            reason: CropReason.drag,
          ),
      end: () {
        if (_context.mounted) c.finish();
      },
      key: (key, {scale = 1, shift = false}) =>
          !_locked && c.key(handle, key, scale: scale, shift: shift),
    );
  }

  Map<String, AgentMethod> _agentActions() =>
      disabled || _controller.crop == null
      ? const {}
      : _controller.agentActions();
}

final imageCropperPrimitive =
    PrimitiveDefinition<
      SdkImageCropperOptions,
      CropValue?,
      ImageCropperApi,
      ImageCropperParts
    >(
      name: 'imageCropper',
      schema: primitiveSchemas['imageCropper']!,
      initial: (options) =>
          options.controller?.crop ?? options.crop ?? options.defaultCrop,
      api: ImageCropperApi._,
      observedKey: 'crop',
      restore: (api, crop) => crop != null && api.setCrop(crop),
      agentActions: (_, api) => api._agentActions(),
      agentReads: (api) => {'zoom': () => api.controller.zoom},
      parts: (_, api) => (
        root: PrimitiveSlot(
          (_) => (
            status: api.controller.status,
            disabled: api.disabled,
            dragging: api.controller.dragging,
            frame: api.controller.frame,
            circle: api.controller.circle,
          ),
        ),
        viewport: PrimitiveSlot(
          (_) => (
            ratio: api.controller.viewportRatio,
            focusRequest: api.controller.focusRequest,
          ),
        ),
        image: PrimitiveSlot(
          (_) => (
            id: '${api.id}-image',
            src: api.options.src,
            box: api.controller.imageBox,
            crop: api.controller.value,
            start: api.controller.startImage,
            load: api.controller.loadImage,
            fail: api.controller.failImage,
          ),
        ),
        selection: PrimitiveSlot(
          (_) => (
            box: api.controller.selectionBox,
            circle: api.controller.circle,
            crop: api.controller.crop,
          ),
        ),
        grid: PrimitiveSlot(
          (_) => (
            box: api.controller.selectionBox,
            visible: api.controller.crop != null,
          ),
        ),
        handle: PrimitiveSlot(api._handle),
        zoom: PrimitiveSlot(
          (_) => (
            value: api.controller.zoom,
            min: 1.0,
            max: api.controller.maxZoom,
            disabled: api.disabled || api.controller.crop == null,
            set: (zoom) => !api._locked && api.controller.setZoom(zoom),
          ),
        ),
        rotate: PrimitiveSlot(
          (_) => (
            disabled: api.disabled || api.controller.crop == null,
            press: ({clockwise = true}) =>
                !api._locked && api.controller.rotate(clockwise: clockwise),
          ),
        ),
        flip: PrimitiveSlot(
          (direction) => (
            disabled: api.disabled || api.controller.crop == null,
            press: () =>
                !api._locked &&
                api.controller.flip(horizontal: direction != 'vertical'),
          ),
        ),
      ),
    );
