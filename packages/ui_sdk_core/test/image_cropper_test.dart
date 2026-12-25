import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('cancelling an acknowledged rotation preserves the crop', () {
    late final ImageCropperController c;
    var veto = true;
    final commits = <CropReason>[];
    c = ImageCropperController(
      width: 240,
      height: 160,
      controlled: true,
      onChange: (event) {
        c.sync(event.value);
        if (veto) event.cancel();
      },
      onCommit: (_, reason) => commits.add(reason),
    );
    final initial = c.crop;
    expect(c.rotate(), false);
    expect(c.crop, initial);
    expect(commits, isEmpty);
    veto = false;
    expect(c.rotate(), true);
    expect(c.value.rotation, 90);
    expect(commits, [CropReason.rotate]);
  });
  test('the agent cannot set a crop with missing or nonfinite edges', () async {
    final controller = ImageCropperController(width: 240, height: 160);
    final registry = ObservationRegistry();
    final binding = ValueObservationBinding<Object?>();
    controller.bindObservation(binding, registry, label: 'Image');
    addTearDown(binding.dispose);
    final initial = controller.crop;
    for (final crop in [
      {'x': 0, 'y': 0, 'width': 15},
      {'x': 0, 'y': 0, 'width': 15, 'height': double.nan},
      {'x': 0, 'y': 0, 'width': 15, 'height': '15'},
    ]) {
      final result = await registry.act([
        AgentStep('Image', 'setCrop', [crop]),
      ]);
      expect(result.status, AgentStatus.refused);
      expect(controller.crop, initial);
    }
  });
  test('an agent zoom to the level the cropper shows says so', () async {
    final controller = ImageCropperController(width: 240, height: 160);
    final registry = ObservationRegistry();
    final binding = ValueObservationBinding<Object?>();
    controller.bindObservation(binding, registry, label: 'Image');
    addTearDown(binding.dispose);
    final zoomed = await registry.act([
      AgentStep('Image', 'setZoom', [2.5]),
    ]);
    expect(zoomed.ok, isTrue, reason: zoomed.message);
    expect(zoomed.steps.single.result, isNull);
    final again = await registry.act([
      AgentStep('Image', 'setZoom', [2.5]),
    ]);
    expect(again.ok, isTrue, reason: again.message);
    expect(
      again.steps.single.result,
      matches(RegExp(r'^Image \(c\d+\) is already zoom 2\.5, so nothing')),
    );
  });
  test('slider and wheel bursts commit independently', () async {
    final commits = <CropReason>[];
    final c = ImageCropperController(
      width: 240,
      height: 160,
      frame: true,
      onCommit: (_, reason) => commits.add(reason),
    );
    final wheel = CropWheelGesture();
    wheel.update(c, -15, .5, .5);
    c.setZoom(2, continuous: true);
    expect(commits, [CropReason.wheel]);
    await Future<void>.delayed(const Duration(milliseconds: 320));
    expect(commits, [CropReason.wheel]);
    c.finishZoom();
    expect(commits, [CropReason.wheel, CropReason.zoom]);
    wheel.dispose();
  });

  test(
    'wheel bursts zoom at the pointer and a cancelled pinch restores the original crop',
    () async {
      final commits = <CropReason>[];
      final c = ImageCropperController(
        width: 200,
        height: 200,
        frame: true,
        onCommit: (_, reason) => commits.add(reason),
      );
      final wheel = CropWheelGesture();
      expect(wheel.update(c, -18, .25, .75), isTrue);
      expect(wheel.update(c, -18, .25, .75), isTrue);
      expect(commits, isEmpty);
      expect(c.value.x + .25 * c.value.width, closeTo(50, 1));
      expect(c.value.y + .75 * c.value.height, closeTo(150, 1));
      await Future<void>.delayed(const Duration(milliseconds: 330));
      expect(commits, [CropReason.wheel]);
      final before = c.value;
      c.begin();
      c.adjust(CropHandle.move, 6, 3, reason: CropReason.drag);
      c.rebase();
      c.pinch(1.4, startX: .5, startY: .5, focalX: .5, focalY: .5);
      c.cancelDrag();
      expect(c.value, before);
      expect(commits, [CropReason.wheel]);
      wheel.dispose();
    },
  );
  test(
    'new images replace geometry, ignore stale completions and honor the first supplied crop',
    () {
      const given = (
        x: 2,
        y: 3,
        width: 20,
        height: 10,
        rotation: 0,
        flipX: false,
        flipY: false,
      );
      final commits = <CropReason>[];
      final c = ImageCropperController(
        initialCrop: given,
        onCommit: (_, r) => commits.add(r),
      );
      expect(c.crop, isNull);
      c.startImage('first');
      c.loadImage('first', 40, 20);
      expect(c.crop, given);
      c.startImage('second');
      c.loadImage('first', 1, 1);
      expect(c.crop, isNull);
      c.failImage('second');
      expect(c.status, CropLoadStatus.error);
      c.loadImage('second', 100, 50);
      expect(c.crop?.width, 80);
      c.loadImage('second', 100, 50);
      expect(commits, [CropReason.imageLoad]);
    },
  );

  test('edge drag keeps the opposing corner and frame pinch settles once', () {
    final c = ImageCropperController(width: 200, height: 100);
    final x = c.value.x, y = c.value.y;
    c.adjust(CropHandle.se, 1000, 1000);
    expect(
      (c.value.x, c.value.y, c.value.width, c.value.height),
      (x, y, 200 - x, 100 - y),
    );
    final done = <CropReason>[];
    final frame = ImageCropperController(
      width: 200,
      height: 100,
      frame: true,
      onCommit: (_, r) => done.add(r),
    );
    frame.begin();
    frame.pinch(2, startX: .25, startY: .5, focalX: .25, focalY: .5);
    expect(
      (frame.value.width, frame.value.height, frame.value.x, frame.value.y),
      (100, 50, 25, 25),
    );
    frame.rebase();
    frame.adjust(CropHandle.move, 10, 0, reason: CropReason.drag);
    frame.finish();
    expect(done, [CropReason.drag]);
    expect(frame.value.x, 35);
  });
  test(
    'export reports actual encoding, dimensions and ellipse transparency',
    () {
      final src = img.Image(width: 20, height: 10, numChannels: 4);
      img.fill(src, color: img.ColorRgba8(255, 255, 255, 255));
      final c = ImageCropperController(width: 20, height: 10, frame: true),
          bytes = img.encodePng(src);
      final jpeg = c.exportImage(
        bytes,
        type: 'image/jpeg',
        quality: 1,
        circle: true,
        outputWidth: 40,
        sourceName: 'sample.png',
      );
      expect(jpeg.name, 'sample.jpg');
      expect(jpeg.type, 'image/jpeg');
      final decoded = img.decodeJpg(jpeg.bytes)!;
      expect((decoded.width, decoded.height), (40, 20));
      expect(decoded.getPixel(0, 0).r, lessThan(10));
      final png = c.exportImage(
        bytes,
        type: 'image/unknown',
        circle: true,
        outputHeight: 15,
      );
      expect(png.type, 'image/png');
      expect(img.decodePng(png.bytes)!.getPixel(0, 0).a, 0);
    },
  );

  test('move, zoom, rotate and mirror stay in oriented image coordinates', () {
    final commits = <CropReason>[];
    final c = ImageCropperController(
      width: 400,
      height: 200,
      onCommit: (_, r) => commits.add(r),
    );
    expect(
      (c.value.x, c.value.y, c.value.width, c.value.height),
      (40, 20, 320, 160),
    );
    c.begin();
    c.adjust(CropHandle.move, 200, 2, reason: CropReason.drag);
    c.adjust(CropHandle.move, 100, 10, reason: CropReason.drag);
    c.finish();
    expect((c.value.x, c.value.y), (80, 30));
    expect(commits, [CropReason.drag]);
    c.rotate();
    expect(
      (c.value.x, c.value.y, c.value.width, c.value.height),
      (10, 80, 160, 320),
    );
    c.flip();
    expect(c.value.x, 30);
    c.setZoom(100);
    expect(c.zoom, 10);
    c.reset();
    expect(c.value.rotation, 0);
  });
  test('export applies rotation, mirror and crop to the actual pixels', () {
    final src = img.Image(width: 3, height: 2);
    for (final p in src) {
      p.r = p.x + p.y * 3 + 1;
    }
    final c = ImageCropperController(width: 3, height: 2, frame: true);
    c.rotate();
    c.flip();
    c.sync((
      x: 0,
      y: 1,
      width: 2,
      height: 1,
      rotation: 90,
      flipX: true,
      flipY: false,
    ));
    final result = img.decodePng(c.cropPng(img.encodePng(src)))!;
    expect((result.width, result.height), (2, 1));
    expect(result.map((p) => p.r.toInt()), [2, 5]);
  });

  test('an export keeps the color profile and no other metadata', () {
    img.IccProfile profile(String space) => img.IccProfile(
      'My camera',
      img.IccProfileCompression.none,
      Uint8List(200)..setAll(16, space.codeUnits),
    );
    img.Image photo({String space = 'RGB ', int channels = 3}) =>
        img.Image(width: 20, height: 10, numChannels: channels)
          ..iccProfile = profile(space)
          ..textData = {'Location': 'secret-place'}
          ..exif.imageIfd['Make'] = 'secret-camera'
          ..exif.gpsIfd['GPSLatitudeRef'] = 'N';
    final c = ImageCropperController(width: 20, height: 10, frame: true);
    final animated = photo()..addFrame(photo());
    for (final bytes in [
      img.encodeJpg(photo()),
      img.encodePng(photo()),
      img.encodePng(photo(channels: 4)),
      img.encodePng(animated),
    ]) {
      expect(latin1.decode(bytes), contains('secret'));
      for (final type in ['image/png', 'image/jpeg']) {
        for (final circle in [false, true]) {
          for (final width in [null, 40]) {
            final out = c
                .exportImage(
                  bytes,
                  type: type,
                  circle: circle,
                  outputWidth: width,
                )
                .bytes;
            final text = latin1.decode(out), image = img.decodeImage(out)!;
            expect(text, isNot(contains('secret')));
            expect(text, isNot(contains('Exif')));
            expect(text, isNot(contains('eXIf')));
            expect(image.exif.isEmpty, isTrue);
            expect(image.textData ?? {}, isEmpty);
            expect(
              image.iccProfile!.decompressed(),
              profile('RGB ').decompressed(),
            );
          }
        }
      }
    }
    // A profile for other channels than the export's would only mislead.
    final cmyk = img.encodePng(photo(space: 'CMYK'));
    expect(img.decodePng(c.cropPng(cmyk))!.iccProfile, isNull);
  });

  test('an image of another size is refused before it is decoded', () {
    final header = img.encodePng(img.Image(width: 20, height: 10));
    // Only the header is left, so decoding it could not succeed.
    final cut = Uint8List.fromList([
      ...header.take(33),
      ...header.skip(header.length - 12),
    ]);
    final c = ImageCropperController(width: 30, height: 10, frame: true);
    expect(() => c.cropPng(cut), throwsArgumentError);
  });

  test('an image stored on its side still exports', () {
    final photo = img.Image(width: 10, height: 20)
      ..exif.imageIfd.orientation = 6;
    final c = ImageCropperController(width: 20, height: 10, frame: true);
    final out = img.decodePng(c.cropPng(img.encodeJpg(photo)))!;
    expect((out.width, out.height), (20, 10));
  });
}
