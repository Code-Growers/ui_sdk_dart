import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream image-cropper.test.ts cases. Upstream's
/// `internal.loaded` maps to [ImageCropperController.loadImage] and
/// `internal.keydown` to [ImageCropperController.key].
CropValue rect(
  int x,
  int y,
  int width,
  int height, {
  int rotation = 0,
  bool flipX = false,
  bool flipY = false,
}) => (
  x: x,
  y: y,
  width: width,
  height: height,
  rotation: rotation,
  flipX: flipX,
  flipY: flipY,
);

ImageCropperController make({
  double? aspect,
  int minWidth = 1,
  int minHeight = 1,
  double maxZoom = 10,
  bool frame = false,
  bool disabled = false,
  bool controlled = false,
  CropValue? initialCrop,
  void Function(ValueChange<CropValue, CropReason>)? onChange,
  void Function(CropValue, CropReason)? onCommit,
}) => ImageCropperController(
  aspect: aspect,
  minWidth: minWidth,
  minHeight: minHeight,
  maxZoom: maxZoom,
  frame: frame,
  disabled: disabled,
  controlled: controlled,
  initialCrop: initialCrop,
  onChange: onChange,
  onCommit: onCommit,
)..startImage('photo.png');

ImageCropperController load(
  ImageCropperController c, [
  int width = 400,
  int height = 300,
  Object source = 'photo.png',
]) => c..loadImage(source, width, height);

void main() {
  group('image cropper', () {
    test(
      'setCrop keeps the crop inside the image, at the ratio and above the minimum',
      () {
        final commits = <CropValue>[];
        final c = load(
          make(
            aspect: 1,
            minWidth: 100,
            minHeight: 100,
            onCommit: (v, _) => commits.add(v),
          ),
          800,
          600,
        );
        c.setCrop(rect(700, -50, 400, 20));
        expect(c.crop, rect(700, 0, 100, 100));
        expect(commits.last, c.crop);
        c.setCrop(rect(0, 0, 400, 200));
        expect((c.crop!.width, c.crop!.height), (200, 200));
        c.setCrop(rect(100, 100, 200, 200));
        expect(c.crop, rect(100, 100, 200, 200));
      },
    );

    test(
      'setCrop of the crop it has changes nothing, and a rounded crop stays inside the image',
      () {
        var changes = 0;
        final c = load(
          make(aspect: 16 / 9, onChange: (_) => changes++),
          4032,
          3024,
        );
        changes = 0;
        expect(c.setCrop(c.crop!), isFalse);
        expect(changes, 0);
        final wide = load(make(aspect: 2), 800, 600);
        wide.setCrop(rect(0, 600, 337, 200));
        expect(wide.crop!.y + wide.crop!.height, lessThanOrEqualTo(600));
        // Dart crops are whole pixels, so the upstream 200.5 is 201 here.
        final free = load(make(), 800, 600);
        free.setCrop(rect(1000, 0, 201, 100));
        expect(free.crop!.x + free.crop!.width, lessThanOrEqualTo(800));
      },
    );

    test(
      'shows no crop until the image loads, then crops four fifths of the largest box at the ratio',
      () {
        final changes = <ValueChange<CropValue, CropReason>>[];
        final commits = <(CropValue, CropReason)>[];
        final c = make(
          aspect: 1,
          onChange: changes.add,
          onCommit: (v, r) => commits.add((v, r)),
        );
        expect(c.status, CropLoadStatus.loading);
        expect(c.crop, isNull);
        load(c);
        final crop = rect(80, 30, 240, 240);
        expect(c.crop, crop);
        expect(changes, hasLength(1));
        expect(changes.single.reason, CropReason.imageLoad);
        expect(commits, [(crop, CropReason.imageLoad)]);
        expect(c.handleRange(CropHandle.move), (0, 80, 160));
        expect(c.valueText(CropHandle.move), '240 by 240 pixels, at 80, 30');
      },
    );

    test(
      'a frame starts with the largest crop, and a box never below its minimum',
      () {
        expect(load(make(frame: true, aspect: 1)).crop, rect(50, 0, 300, 300));
        final box = load(make(minWidth: 380)).crop!;
        expect((box.width, box.height), (380, 285));
      },
    );

    test(
      'arrows move the crop inside the image, ten times as far with Shift, and commit each press',
      () {
        var commits = 0;
        final c = load(
          make(
            initialCrop: rect(10, 10, 100, 100),
            onCommit: (_, _) => commits++,
          ),
        );
        c.key(CropHandle.move, 'ArrowRight');
        c.key(CropHandle.move, 'ArrowDown', shift: true);
        expect((c.crop!.x, c.crop!.y), (11, 20));
        c.key(CropHandle.move, 'ArrowLeft', shift: true);
        c.key(CropHandle.move, 'ArrowLeft', shift: true);
        expect((c.crop!.x, c.crop!.y), (0, 20));
        expect(commits, 4);
      },
    );

    test('arrows on a handle move its edges, and a ratio holds', () {
      final c = load(make(initialCrop: rect(100, 100, 100, 100)));
      c.key(CropHandle.se, 'ArrowRight', shift: true);
      expect(c.crop, rect(100, 100, 110, 100));
      c.key(CropHandle.e, 'ArrowUp');
      expect((c.crop!.width, c.crop!.height), (110, 100));
      final square = load(
        make(aspect: 1, initialCrop: rect(100, 100, 100, 100)),
      );
      square.key(CropHandle.nw, 'ArrowLeft', shift: true);
      expect(square.crop, rect(90, 90, 110, 110));
    });

    test('zoom shrinks the crop about its middle, from 1 to maxZoom', () {
      final c = load(make(aspect: 1, maxZoom: 3));
      expect(c.zoom, 1.25);
      c.setZoom(2);
      expect(c.crop, rect(125, 75, 150, 150));
      c.setZoom(8);
      expect((c.crop!.width, c.crop!.height), (100, 100));
      c.key(CropHandle.move, '-');
      expect(c.zoom, closeTo(2.4, .01));
      c.setZoom(.5);
      expect(c.zoom, 1);
    });

    test(
      'a quarter turn turns the crop with the image and swaps the flips',
      () {
        final c = load(make(initialCrop: rect(0, 0, 100, 50, flipX: true)));
        c.rotate();
        expect(c.crop, rect(250, 0, 50, 100, rotation: 90, flipY: true));
        c.key(CropHandle.move, 'R', shift: true);
        expect(c.crop, rect(0, 0, 100, 50, flipX: true));
      },
    );

    test("at a fixed ratio, a turn keeps the crop's zoom and shape", () {
      final c = load(make(aspect: 4 / 3), 400, 300);
      c.setZoom(2);
      c.rotate();
      final crop = c.crop!;
      expect(crop.rotation, 90);
      expect(crop.width / crop.height, closeTo(4 / 3, .05));
      expect(c.zoom, closeTo(2, .05));
      expect(crop.x + crop.width, lessThanOrEqualTo(300));
      final least = load(make(aspect: 4 / 3, minWidth: 100), 400, 300);
      least.setZoom(4);
      least.rotate();
      expect((least.crop!.width, least.crop!.height), (100, 75));
    });

    test('a flip mirrors the crop across the image', () {
      final c = load(make(initialCrop: rect(10, 20, 100, 50)));
      c.flip();
      expect((c.crop!.x, c.crop!.y, c.crop!.flipX), (290, 20, true));
      c.flip(horizontal: false);
      expect((c.crop!.x, c.crop!.y, c.crop!.flipY), (290, 230, true));
    });

    test('a controlled crop changes only when the owner passes it back', () {
      final changes = <ValueChange<CropValue, CropReason>>[];
      final commits = <CropValue>[];
      final c = make(
        controlled: true,
        initialCrop: rect(0, 0, 100, 100),
        onChange: changes.add,
        onCommit: (v, _) => commits.add(v),
      );
      c.sync(rect(0, 0, 100, 100));
      load(c);
      expect(changes, isEmpty);
      c.key(CropHandle.move, 'ArrowRight');
      expect(changes.last.value.x, 1);
      expect(commits.last.x, 1);
      expect(c.crop!.x, 0);
    });

    test('a controlled crop changed in place moves the cropper', () {
      final c = make(controlled: true);
      c.sync(rect(0, 0, 100, 100));
      load(c);
      c.sync(rect(40, 0, 100, 100));
      expect(c.crop!.x, 40);
    });

    test('a new image loads again and starts its own crop', () {
      final c = load(make(initialCrop: rect(10, 10, 50, 50)));
      c.startImage('other.png');
      expect(c.status, CropLoadStatus.loading);
      load(c, 200, 100, 'other.png');
      expect(c.crop, rect(20, 10, 160, 80));
    });

    test('nothing changes while disabled, and the buttons are disabled', () {
      final c = load(make(disabled: true));
      final before = c.crop;
      c.key(CropHandle.move, 'ArrowRight');
      expect(c.rotate(), isFalse);
      expect(c.crop, before);
    });

    test(
      'a box shows the whole image, and a frame shows the crop as large as it fits',
      () {
        // Dart exposes the layout as boxes normalized to the viewport, which
        // the renderers scale to their measured size.
        final box = load(make(initialCrop: rect(100, 0, 200, 200)), 400, 200);
        expect(box.viewportRatio, 2);
        expect(box.imageBox, (x: 0.0, y: 0.0, w: 1.0, h: 1.0));
        expect(box.selectionBox, (x: .25, y: 0.0, w: .5, h: 1.0));
        final frame = load(
          make(frame: true, aspect: 1, initialCrop: rect(100, 0, 200, 200)),
          400,
          200,
        );
        expect(frame.viewportRatio, 1);
        expect(frame.selectionBox, (x: 0.0, y: 0.0, w: 1.0, h: 1.0));
        expect(frame.imageBox, (x: -.5, y: 0.0, w: 2.0, h: 1.0));
      },
    );

    test('a new ratio fits the crop about its middle', () {
      final reasons = <CropReason>[];
      SdkImageCropperOptions options([double? aspectRatio]) =>
          SdkImageCropperOptions.declarative(
            id: 'c',
            src: 'photo.png',
            aspectRatio: aspectRatio,
            onCropChange: (change) => reasons.add(change.reason),
          );
      final instance = imageCropperPrimitive.create(options());
      addTearDown(instance.dispose);
      final image = instance.parts.image.resolve(null);
      image.start('photo.png');
      image.load('photo.png', 400, 300);
      final loaded = instance.api.controller;
      instance.updateOptions(options(1));
      // The image stays loaded: the controller keeps it and its crop.
      expect(instance.api.controller, same(loaded));
      expect(instance.context.state, rect(80, 30, 240, 240));
      expect(reasons.last, CropReason.aspectRatioChange);
      expect(loaded.aspect, 1);
    });

    test(
      "a default crop given after the instance is made still starts the first image's crop",
      () {
        final instance = imageCropperPrimitive.create(
          const SdkImageCropperOptions.declarative(id: 'c', src: 'photo.png'),
        );
        addTearDown(instance.dispose);
        instance.updateOptions(
          SdkImageCropperOptions.declarative(
            id: 'c',
            src: 'photo.png',
            defaultCrop: rect(10, 20, 100, 50),
          ),
        );
        final image = instance.parts.image.resolve(null);
        image.start('photo.png');
        image.load('photo.png', 400, 300);
        expect(instance.context.state, rect(10, 20, 100, 50));
      },
    );

    test('a drag or a pan stops where it is once the cropper is disabled', () {
      for (final frame in [false, true]) {
        var commits = 0;
        SdkImageCropperOptions options(bool disabled) =>
            SdkImageCropperOptions.declarative(
              id: 'c',
              src: 'photo.png',
              width: 400,
              height: 300,
              frame: frame,
              defaultCrop: rect(100, 100, 100, 100),
              disabled: disabled,
              onCropCommit: (_, _) => commits++,
            );
        final instance = imageCropperPrimitive.create(options(false));
        final move = instance.parts.handle.resolve(CropHandle.move);
        move.begin();
        move.drag(20, 0);
        final held = instance.context.state;
        expect(held!.x, isNot(100));
        instance.updateOptions(options(true));
        final again = instance.parts.handle.resolve(CropHandle.move);
        again.drag(70, 0);
        again.end();
        expect(instance.context.state, held);
        expect(commits, lessThanOrEqualTo(1));
        instance.dispose();
      }
    });

    // Dart's setCrop takes a typed CropValue, so these shapes can't reach it
    // from code; the untyped way in is the observed setCrop, which refuses
    // them (returns false rather than throwing a TypeError).
    test('setCrop throws for %j and keeps the crop', () {
      for (final value in <Object?>[
        {'x': 10, 'y': 10},
        <String, Object?>{},
        '10,10,100,100',
        [10, 10, 100, 100],
        5,
        {'x': 10, 'y': 10, 'width': double.nan, 'height': 100},
      ]) {
        var changes = 0;
        final c = load(make(onChange: (_) => changes++), 640, 420);
        final crop = c.crop;
        changes = 0;
        expect(c.writeAgentCrop(value), isFalse, reason: '$value');
        expect(identical(c.crop, crop), isTrue);
        expect(changes, 0);
      }
    });

    test(
      'Escape during a drag or a pan puts the crop back, and reports the last pointer event',
      () {
        for (final frame in [false, true]) {
          final changes = <ValueChange<CropValue, CropReason>>[];
          final c = make(
            frame: frame,
            initialCrop: rect(100, 100, 100, 100),
            onChange: changes.add,
          );
          load(c);
          final before = c.crop;
          c.begin();
          c.adjust(CropHandle.move, 20, 0, reason: CropReason.drag);
          expect(c.crop, isNot(before));
          c.cancelDrag();
          expect(c.crop, before);
          expect(changes.last.reason, CropReason.drag);
        }
      },
    );
  });
}
