@TestOn('browser')
library;

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// image.test.ts through the browser's real canvas: the core ports in
/// ui_sdk_core/test/upstream/image_test.dart check the drawing with a fake
/// context; these check what `cropImage` writes.

/// A 100 by 50 PNG, red on the left half and blue on the right.
Future<web.File> _photo(String name) async {
  final canvas = web.OffscreenCanvas(100, 50);
  (canvas.getContext('2d') as web.OffscreenCanvasRenderingContext2D)
    ..fillStyle = 'rgb(255,0,0)'.toJS
    ..fillRect(0, 0, 50, 50)
    ..fillStyle = 'rgb(0,0,255)'.toJS
    ..fillRect(50, 0, 50, 50);
  final blob = await canvas
      .convertToBlob(web.ImageEncodeOptions(type: 'image/png'))
      .toDart;
  return web.File([blob].toJS, name, web.FilePropertyBag(type: 'image/png'));
}

/// The decoded file's size and the color of the pixel at [x], [y].
Future<({int width, int height, List<int> rgba})> _read(
  web.Blob file,
  int x,
  int y,
) async {
  final bitmap = await web.window.createImageBitmap(file).toDart;
  final canvas = web.OffscreenCanvas(bitmap.width, bitmap.height);
  final context =
      canvas.getContext('2d') as web.OffscreenCanvasRenderingContext2D
        ..drawImage(bitmap, 0, 0);
  final data = context.getImageData(x, y, 1, 1).data.toDart;
  return (
    width: bitmap.width,
    height: bitmap.height,
    rgba: [data[0], data[1], data[2], data[3]],
  );
}

void main() {
  group('cropImage', () {
    test(
      'cuts the region at its own size, as PNG named after the source',
      () async {
        final file = await cropImage(
          await _photo('beach.jpeg'),
          const ImageCrop(x: 50, y: 0, width: 50, height: 25),
        );
        expect(file.name, 'beach.png');
        expect(file.type, 'image/png');
        final read = await _read(file, 10, 10);
        expect((read.width, read.height), (50, 25));
        expect(read.rgba, [0, 0, 255, 255]);
      },
    );

    test("scales to an output width, keeping the crop's ratio", () async {
      final file = await cropImage(
        await _photo('beach.png'),
        const ImageCrop(x: 0, y: 0, width: 40, height: 20),
        const CropImageOptions(width: 400, type: 'image/webp'),
      );
      expect(file.type, 'image/webp');
      expect(file.name, 'beach.webp');
      final read = await _read(file, 200, 100);
      expect((read.width, read.height), (400, 200));
    });

    test('turns the image before taking the region, with x and y in the turned image', () async {
      // A quarter turn clockwise puts the red half on top.
      final file = await cropImage(
        await _photo('beach.png'),
        const ImageCrop(x: 0, y: 0, width: 50, height: 100, rotation: 90),
      );
      final top = await _read(file, 25, 10), bottom = await _read(file, 25, 90);
      expect((top.width, top.height), (50, 100));
      expect(top.rgba, [255, 0, 0, 255]);
      expect(bottom.rgba, [0, 0, 255, 255]);
    });

    test('mirrors the turned image', () async {
      final file = await cropImage(
        await _photo('beach.png'),
        const ImageCrop(x: 0, y: 0, width: 100, height: 50, flipX: true),
      );
      expect((await _read(file, 10, 10)).rgba, [0, 0, 255, 255]);
      expect((await _read(file, 90, 10)).rgba, [255, 0, 0, 255]);
    });

    test('a circle clips to the ellipse inside the output', () async {
      final file = await cropImage(
        await _photo('beach.png'),
        const ImageCrop(x: 0, y: 0, width: 50, height: 50),
        const CropImageOptions(shape: CropShape.circle, width: 200),
      );
      expect((await _read(file, 1, 1)).rgba[3], 0);
      expect((await _read(file, 100, 100)).rgba, [255, 0, 0, 255]);
    });

    test('a crop with no area throws', () async {
      await expectLater(
        cropImage(
          await _photo('beach.png'),
          const ImageCrop(x: 0, y: 0, width: 0, height: 10),
        ),
        throwsA(isA<RangeError>()),
      );
    });
  });
}
