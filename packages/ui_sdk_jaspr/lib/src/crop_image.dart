import 'package:universal_web/js_interop.dart';

import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

/// Cuts [crop] out of an image and returns it as a new image file. The region
/// is in the image's own pixels, after its rotation and flips, as an image
/// cropper hands it back.
///
/// [source] is a `Blob` or `File`, a URL string, an `<img>`, a canvas or an
/// `ImageBitmap`. A browser that can't write [CropImageOptions.type] writes
/// PNG, which the file's `type` and extension say.
Future<web.File> cropImage(
  Object source,
  ImageCrop crop, [
  CropImageOptions options = const CropImageOptions(),
]) {
  final blob = source is String
      ? null
      : (source as JSObject).isA<web.Blob>()
      ? source as web.Blob
      : null;
  final file = blob != null && (blob as JSObject).isA<web.File>()
      ? blob as web.File
      : null;
  return cropImageWith<JSObject, web.Blob, web.File>(
    crop,
    options: options,
    sourceName: file?.name,
    load: () => _load(source, blob),
    sizeOf: (image) => image.isA<web.HTMLImageElement>()
        ? (
            width: (image as web.HTMLImageElement).naturalWidth,
            height: image.naturalHeight,
          )
        : (width: (image as _Sized).width, height: image.height),
    encode: _encode,
    toFile: (data, name, type) =>
        web.File([data].toJS, name, web.FilePropertyBag(type: type)),
    close: blob == null ? null : (image) => (image as web.ImageBitmap).close(),
  );
}

extension type _Sized(JSObject _) implements JSObject {
  external num get width;
  external num get height;
}

Future<JSObject> _load(Object source, web.Blob? blob) async {
  if (source is String) {
    final image = web.HTMLImageElement()
      // A URL from another origin would taint the canvas without CORS.
      ..crossOrigin = 'anonymous'
      ..src = source;
    await image.decode().toDart;
    return image;
  }
  if (blob != null) return web.window.createImageBitmap(blob).toDart;
  final drawable = source as JSObject;
  if (drawable.isA<web.HTMLImageElement>()) {
    final image = drawable as web.HTMLImageElement;
    if (!(image.complete && image.naturalWidth > 0)) {
      await image.decode().toDart;
    }
  }
  return drawable;
}

Future<EncodedImage<web.Blob>> _encode(
  int width,
  int height,
  void Function(CropCanvasContext context) draw,
  String type,
  double? quality,
) async {
  final canvas = web.OffscreenCanvas(width, height);
  draw(
    _Context(canvas.getContext('2d') as web.OffscreenCanvasRenderingContext2D),
  );
  final options = quality == null
      ? web.ImageEncodeOptions(type: type)
      : web.ImageEncodeOptions(type: type, quality: quality);
  final blob = await canvas.convertToBlob(options).toDart;
  return (data: blob, type: blob.type);
}

class _Context implements CropCanvasContext {
  _Context(this._context);
  final web.OffscreenCanvasRenderingContext2D _context;

  @override
  set imageSmoothingQuality(String value) =>
      _context.imageSmoothingQuality = value;
  @override
  void scale(double x, double y) => _context.scale(x, y);
  @override
  void translate(double x, double y) => _context.translate(x, y);
  @override
  void rotate(double angle) => _context.rotate(angle);
  @override
  void beginPath() => _context.beginPath();
  @override
  void ellipse(
    double x,
    double y,
    double radiusX,
    double radiusY,
    double rotation,
    double startAngle,
    double endAngle,
  ) => _context.ellipse(x, y, radiusX, radiusY, rotation, startAngle, endAngle);
  @override
  void clip() => _context.clip();
  @override
  void drawImage(Object image, double x, double y) {
    final source = image as web.CanvasImageSource;
    if (source.isA<web.HTMLImageElement>()) {
      final element = source as web.HTMLImageElement;
      _context.drawImage(
        source,
        x,
        y,
        element.naturalWidth,
        element.naturalHeight,
      );
    } else {
      _context.drawImage(source, x, y);
    }
  }
}
