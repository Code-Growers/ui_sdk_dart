import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream image.test.ts cases (`cropImage`). Upstream
/// stubs OffscreenCanvas and createImageBitmap; here the same fakes are
/// passed to [cropImageWith], which the Jaspr `cropImage` calls with the
/// browser's.

typedef _Matrix = List<double>;

/// A 2D context that keeps its transform, and where each drawn image's
/// corners and the clip land, so a test reads what a real canvas would paint.
class _FakeContext implements CropCanvasContext {
  _Matrix m = [1, 0, 0, 1, 0, 0];
  final drawn = <({List<double> topLeft, List<double> bottomRight})>[];
  final clips = <List<double>>[];

  void _apply(_Matrix n) {
    final [a, b, c, d, e, f] = n;
    final [A, B, C, D, E, F] = m;
    m = [
      A * a + C * b,
      B * a + D * b,
      A * c + C * d,
      B * c + D * d,
      A * e + C * f + E,
      B * e + D * f + F,
    ];
  }

  List<double> _point(double x, double y) => [
    for (final n in [m[0] * x + m[2] * y + m[4], m[1] * x + m[3] * y + m[5]])
      (n * 1e6).round() / 1e6 + 0,
  ];

  @override
  set imageSmoothingQuality(String value) {}
  @override
  void scale(double x, double y) => _apply([x, 0, 0, y, 0, 0]);
  @override
  void translate(double x, double y) => _apply([1, 0, 0, 1, x, y]);
  @override
  void rotate(double angle) => _apply([
    math.cos(angle),
    math.sin(angle),
    -math.sin(angle),
    math.cos(angle),
    0,
    0,
  ]);
  @override
  void beginPath() {}
  @override
  void ellipse(
    double x,
    double y,
    double radiusX,
    double radiusY,
    double rotation,
    double startAngle,
    double endAngle,
  ) => clips.add([x, y, radiusX, radiusY]);
  @override
  void clip() {}
  @override
  void drawImage(Object image, double x, double y) {
    final bitmap = image as _Bitmap;
    drawn.add((
      topLeft: _point(x, y),
      bottomRight: _point(x + bitmap.width, y + bitmap.height),
    ));
  }
}

class _Bitmap {
  final width = 100, height = 50;
  var closed = false;
}

typedef _File = ({String name, String type});

void main() {
  late _FakeContext canvas;
  late List<({int width, int height, String type})> made;

  setUp(() {
    canvas = _FakeContext();
    made = [];
  });

  Future<_File> cropImage(
    String? photoName,
    ImageCrop crop, [
    CropImageOptions options = const CropImageOptions(),
  ]) => cropImageWith<_Bitmap, String, _File>(
    crop,
    options: options,
    sourceName: photoName,
    load: () async => _Bitmap(),
    sizeOf: (image) => (width: image.width, height: image.height),
    encode: (width, height, draw, type, quality) async {
      made.add((width: width, height: height, type: type));
      draw(canvas);
      // Like a browser that can't write AVIF.
      return (data: 'x', type: type == 'image/avif' ? 'image/png' : type);
    },
    toFile: (_, name, type) => (name: name, type: type),
    close: (image) => image.closed = true,
  );

  const photo = 'beach.jpeg';

  // Records compare lists by identity, so read the corners as plain lists.
  Matcher drawnAt(List<num> topLeft, List<num> bottomRight) =>
      equals([topLeft, bottomRight]);
  List<List<double>> drawnCorners(int index) => [
    canvas.drawn[index].topLeft,
    canvas.drawn[index].bottomRight,
  ];

  group('cropImage', () {
    test(
      'cuts the region at its own size, as PNG named after the source',
      () async {
        final file = await cropImage(
          photo,
          const ImageCrop(x: 10, y: 20, width: 50, height: 25),
        );
        expect(made[0], (width: 50, height: 25, type: 'image/png'));
        expect(drawnCorners(0), drawnAt([-10, -20], [90, 30]));
        expect(file.name, 'beach.png');
        expect(file.type, 'image/png');
      },
    );

    test("scales to an output width, keeping the crop's ratio", () async {
      await cropImage(
        photo,
        const ImageCrop(x: 0, y: 0, width: 40, height: 20),
        const CropImageOptions(width: 400, type: 'image/webp'),
      );
      expect(made[0], (width: 400, height: 200, type: 'image/webp'));
      expect(drawnCorners(0), drawnAt([0, 0], [1000, 500]));
    });

    test(
      'turns the image before taking the region, with x and y in the turned image',
      () async {
        await cropImage(
          photo,
          const ImageCrop(x: 0, y: 0, width: 50, height: 100, rotation: 90),
        );
        // The image's top-left corner lands at the top right, as a quarter
        // turn clockwise puts it.
        expect(drawnCorners(0), drawnAt([50, 0], [0, 100]));
      },
    );

    test('mirrors the turned image', () async {
      await cropImage(
        photo,
        const ImageCrop(x: 0, y: 0, width: 100, height: 50, flipX: true),
      );
      expect(drawnCorners(0), drawnAt([100, 0], [0, 50]));
    });

    test('a circle clips to the ellipse inside the output', () async {
      await cropImage(
        photo,
        const ImageCrop(x: 0, y: 0, width: 50, height: 50),
        const CropImageOptions(shape: CropShape.circle, width: 200),
      );
      expect(canvas.clips, [
        [100, 100, 100, 100],
      ]);
    });

    test('names the file by the type the browser wrote', () async {
      final file = await cropImage(
        null,
        const ImageCrop(x: 0, y: 0, width: 10, height: 10),
        const CropImageOptions(type: 'image/avif'),
      );
      expect(file.name, 'image.png');
      expect(file.type, 'image/png');
    });

    test('a crop with no area throws', () async {
      await expectLater(
        cropImage(photo, const ImageCrop(x: 0, y: 0, width: 0, height: 10)),
        throwsA(isA<RangeError>()),
      );
    });
  });
}
