import 'dart:convert';
import 'dart:io';
import 'package:ui_sdk_core/ui_sdk_core.dart';

Future<void> main() async {
  final cases = jsonDecode(await stdin.transform(utf8.decoder).join()) as List;
  var count = 0, failures = 0, outside = 0;
  for (final setup in cases) {
    final limits = setup['limits'];
    ImageCropperController create() => ImageCropperController(
      width: setup['width'],
      height: setup['height'],
      frame: setup['frame'],
      aspect: (limits['aspect'] as num?)?.toDouble(),
      maxZoom: (limits['maxZoom'] as num).toDouble(),
      minWidth: limits['minWidth'],
      minHeight: limits['minHeight'],
    );
    void check(CropValue v, Map expected, Map operation) {
      count++;
      final actual = {
        'x': v.x,
        'y': v.y,
        'width': v.width,
        'height': v.height,
        'rotation': v.rotation,
        'flipX': v.flipX,
        'flipY': v.flipY,
      };
      if (actual.entries.every((e) => expected[e.key] == e.value)) return;
      // Upstream's drag path rounds without clamping, so its crop can end a
      // pixel past the image; Dart clamps like upstream's setCrop does.
      final turned = (expected['rotation'] as num) % 180 != 0;
      final sw = turned ? setup['height'] : setup['width'];
      final sh = turned ? setup['width'] : setup['height'];
      final ex = expected['x'] as num, ey = expected['y'] as num;
      final ew = expected['width'] as num, eh = expected['height'] as num;
      final past = ex + ew > sw || ey + eh > sh;
      final inside = {
        ...expected,
        'x': ex + ew > sw ? sw - ew : ex,
        'y': ey + eh > sh ? sh - eh : ey,
      };
      if (past && actual.entries.every((e) => inside[e.key] == e.value)) {
        outside++;
        return;
      }
      if (++failures <= 8) {
        stderr.writeln(
          '${setup["width"]}x${setup["height"]} $limits frame=${setup["frame"]} $operation: got $actual',
        );
      }
    }

    check(create().value, setup['initial'], {'initial': setup['initial']});
    for (final op in setup['moves']) {
      final c = create();
      if (op['handle'] != null) {
        c.adjust(
          CropHandle.values.byName(op['handle']),
          (op['dx'] as num).toDouble(),
          (op['dy'] as num).toDouble(),
          keepRatio: op['keepRatio'],
        );
      } else if (op['zoom'] != null) {
        c.setZoom((op['zoom'] as num).toDouble());
      } else {
        c.rotate(clockwise: op['direction'] == 1);
      }
      check(c.value, op['expected'], op);
    }
  }
  print(
    '$count crop geometries compared, $failures differences'
    '${outside == 0 ? '' : ', $outside where upstream ends a pixel past the image and Dart keeps it inside'}',
  );
  if (failures != 0) exitCode = 1;
}
