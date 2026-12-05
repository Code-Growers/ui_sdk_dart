import 'dart:math' as math;

/// A region of an image, in the image's own pixels, as it shows after its
/// [rotation] and flips: what an image cropper hands back.
class ImageCrop {
  const ImageCrop({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rotation = 0,
    this.flipX = false,
    this.flipY = false,
  }) : assert(
         rotation == 0 || rotation == 90 || rotation == 180 || rotation == 270,
       );

  /// Pixels from the left edge of the turned image.
  final double x;

  /// Pixels from the top edge of the turned image.
  final double y;
  final double width, height;

  /// Quarter turns clockwise, in degrees, applied before the region is taken.
  final int rotation;

  /// Mirrors the turned image left to right, or top to bottom.
  final bool flipX, flipY;
}

enum CropShape { rectangle, circle }

/// Options for [cropImageWith] and the renderers' `cropImage`.
class CropImageOptions {
  const CropImageOptions({
    this.type = 'image/png',
    this.quality,
    this.width,
    this.height,
    this.shape = CropShape.rectangle,
    this.name,
  });

  /// The file's type. A browser that can't write it writes PNG, which the
  /// returned file's type says.
  final String type;

  /// From 0 to 1, for JPEG and WebP.
  final double? quality;

  /// The output's size in pixels. Left out, one follows the other at the
  /// crop's ratio, or both are the crop's own size.
  final double? width, height;

  /// [CropShape.circle] keeps the ellipse inside the crop and leaves the
  /// corners transparent.
  final CropShape shape;

  /// The file's name. Left out, it's the source's name with the new
  /// extension, or `image` and the extension.
  final String? name;
}

/// The 2D canvas calls [drawImageCrop] makes, so a renderer passes its own
/// canvas context and a test passes a fake.
abstract interface class CropCanvasContext {
  set imageSmoothingQuality(String value);
  void scale(double x, double y);
  void translate(double x, double y);
  void rotate(double angle);
  void beginPath();
  void ellipse(
    double x,
    double y,
    double radiusX,
    double radiusY,
    double rotation,
    double startAngle,
    double endAngle,
  );
  void clip();
  void drawImage(Object image, double x, double y);
}

/// Throws a [RangeError] for a crop with no area.
void checkImageCrop(ImageCrop crop) {
  if (!(crop.width > 0 && crop.height > 0)) {
    throw RangeError('A crop needs a width and a height above 0.');
  }
}

/// The output size: the options' width or height, the other following at the
/// crop's ratio, or the crop's own size.
({int width, int height}) cropOutputSize(
  ImageCrop crop,
  CropImageOptions options,
) {
  final ratio = crop.width / crop.height;
  final width =
      options.width ??
      (options.height == null ? crop.width : options.height! * ratio);
  final height = options.height ?? width / ratio;
  return (
    width: math.max(1, width.round()),
    height: math.max(1, height.round()),
  );
}

/// Draws [image], whose own size is [natural], turned and mirrored as [crop]
/// says, so the crop's region fills an output of [size].
void drawImageCrop(
  CropCanvasContext context,
  Object image,
  ({num width, num height}) natural,
  ImageCrop crop,
  ({int width, int height}) size, {
  bool circle = false,
}) {
  final turned = crop.rotation % 180 != 0;
  final shownWidth = turned ? natural.height : natural.width;
  final shownHeight = turned ? natural.width : natural.height;
  context.imageSmoothingQuality = 'high';
  if (circle) {
    context
      ..beginPath()
      ..ellipse(
        size.width / 2,
        size.height / 2,
        size.width / 2,
        size.height / 2,
        0,
        0,
        math.pi * 2,
      )
      ..clip();
  }
  context
    ..scale(size.width / crop.width, size.height / crop.height)
    ..translate(shownWidth / 2 - crop.x, shownHeight / 2 - crop.y)
    ..scale(crop.flipX ? -1 : 1, crop.flipY ? -1 : 1)
    ..rotate(crop.rotation * math.pi / 180)
    ..drawImage(image, -natural.width / 2, -natural.height / 2);
}

const _extensions = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
};

/// The cropped file's name: [name], else [sourceName] without its extension,
/// or `image`, with the extension of the [type] the encoder wrote.
String cropFileName({String? sourceName, required String type, String? name}) {
  if (name != null && name.isNotEmpty) return name;
  final slash = type.indexOf('/');
  final extension =
      _extensions[type] ??
      (slash >= 0 && slash < type.length - 1
          ? type.substring(slash + 1)
          : 'png');
  final base = sourceName != null && sourceName.isNotEmpty
      ? sourceName.replaceFirst(RegExp(r'\.[^.]*$'), '')
      : 'image';
  return '$base.$extension';
}

/// What an encoder hands back: the encoded data and the type it really wrote.
typedef EncodedImage<B> = ({B data, String type});

/// Cuts [crop] out of an image and makes a file of it, the steps upstream's
/// `cropImage` takes, with the platform's parts passed in: [load] reads the
/// source as a drawable [I] whose size [sizeOf] gives, [encode] draws onto a
/// canvas of the output size and encodes it, [toFile] makes the file, and
/// [close] releases what [load] made.
Future<F> cropImageWith<I extends Object, B, F>(
  ImageCrop crop, {
  CropImageOptions options = const CropImageOptions(),
  String? sourceName,
  required Future<I> Function() load,
  required ({num width, num height}) Function(I image) sizeOf,
  required Future<EncodedImage<B>> Function(
    int width,
    int height,
    void Function(CropCanvasContext context) draw,
    String type,
    double? quality,
  )
  encode,
  required F Function(B data, String name, String type) toFile,
  void Function(I image)? close,
}) async {
  checkImageCrop(crop);
  final image = await load();
  try {
    final size = cropOutputSize(crop, options);
    final encoded = await encode(
      size.width,
      size.height,
      (context) => drawImageCrop(
        context,
        image,
        sizeOf(image),
        crop,
        size,
        circle: options.shape == CropShape.circle,
      ),
      options.type,
      options.quality,
    );
    return toFile(
      encoded.data,
      cropFileName(
        sourceName: sourceName,
        type: encoded.type,
        name: options.name,
      ),
      encoded.type,
    );
  } finally {
    close?.call(image);
  }
}
