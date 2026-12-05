import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of the pinned upstream image-cropper-zoom-repeat.test.ts case. The
/// renderers feed a zoom slider's input to a continuous
/// [ImageCropperController.setZoom] and its change to `finishZoom`.
void main() {
  test('the zoom input read back at the precision it keeps changes no crop', () {
    var changes = 0;
    CropValue? committed;
    final c = ImageCropperController(
      frame: true,
      aspect: 2,
      maxZoom: 5,
      onChange: (_) => changes++,
      onCommit: (value, _) => committed = value,
    )..startImage('photo.png');
    c.loadImage('photo.png', 1280, 840);
    var repeated = 0;
    for (var step = 0; step < 40; step++) {
      final value = (c.zoom + 0.1).clamp(1.0, 5.0);
      c.setZoom(value, continuous: true);
      c.finishZoom();
      final before = changes;
      // Chrome and WebKit keep 15 significant digits of a range input's value.
      c.setZoom(double.parse(value.toStringAsPrecision(15)), continuous: true);
      repeated += changes - before;
    }
    c.finishZoom();
    expect(repeated, 0);
    expect(committed, c.crop);
  });
}
