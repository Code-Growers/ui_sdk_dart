import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('an image cropper drags, keys, zooms, rotates and flips', () {
    final commits = <CropReason>[];
    final instance = imageCropperPrimitive.create(
      SdkImageCropperOptions.declarative(
        id: 'avatar',
        src: 'a.png',
        width: 200,
        height: 100,
        onCropCommit: (_, reason) => commits.add(reason),
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    final start = instance.context.state!;
    expect(parts.root.resolve(null).status, CropLoadStatus.loaded);
    final se = parts.handle.resolve(CropHandle.se);
    expect(se.id, 'avatar-se');
    se.begin();
    expect(parts.handle.resolve(CropHandle.se).drag(-20, -10), isTrue);
    parts.handle.resolve(CropHandle.se).end();
    final dragged = instance.context.state!;
    expect(dragged.width, start.width - 20);
    expect(commits, [CropReason.drag]);

    expect(parts.handle.resolve(CropHandle.move).key('ArrowRight'), isTrue);
    expect(instance.context.state!.x, dragged.x + 1);

    expect(parts.rotate.resolve(null).press(), isTrue);
    expect(instance.context.state!.rotation, 90);
    expect(parts.flip.resolve('horizontal').press(), isTrue);
    expect(instance.context.state!.flipX, isTrue);

    final agent = imageCropperPrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(
      agent['setCrop']!([
        {'x': 0, 'y': 0, 'width': 50, 'height': 50},
      ]),
      isTrue,
    );
    expect(instance.context.state!.width, 50);
    expect(instance.context.state!.rotation, 0);
  });

  test('a cropper without dimensions waits for its image', () {
    final instance = imageCropperPrimitive.create(
      const SdkImageCropperOptions.declarative(id: 'c', src: 'b.png'),
    );
    addTearDown(instance.dispose);
    final image = instance.parts.image.resolve(null);
    image.start('b.png');
    expect(instance.context.state, isNull);
    image.load('b.png', 40, 20);
    expect(instance.context.state, isNotNull);
    expect(instance.parts.root.resolve(null).status, CropLoadStatus.loaded);
  });
}
