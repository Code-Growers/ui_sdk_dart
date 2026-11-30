import 'dart:convert';
import 'dart:io';

import 'package:ui_sdk_core/ui_sdk_core.dart';

Future<void> main() async {
  final cases = jsonDecode(await stdin.transform(utf8.decoder).join()) as List;
  double number(Object? value) => (value as num).toDouble();
  AnchorBox box(Map value) => (
    x: number(value['x']),
    y: number(value['y']),
    width: number(value['width']),
    height: number(value['height']),
  );
  bool close(double actual, Object? expected) =>
      (actual - number(expected)).abs() < 1e-8;

  var mismatches = 0;
  for (final sample in cases.cast<Map>()) {
    final options = sample['options'] as Map, size = sample['size'] as Map;
    final actual = placePopupDetails(
      box(sample['anchor'] as Map),
      width: number(size['width']),
      height: number(size['height']),
      viewport: box(sample['viewport'] as Map),
      side: PopupSide.values.byName(options['side'] as String),
      align: PopupAlign.values.byName(options['align'] as String),
      gap: number(options['sideOffset']),
      alignOffset: number(options['alignOffset']),
      padding: number(options['collisionPadding']),
      rtl: options['rtl'] as bool,
      inside: options['inside'] as bool,
    );
    final expected = sample['expected'] as Map;
    final available = expected['available'] as Map;
    if (actual.side.name != expected['side'] ||
        !close(actual.x, expected['x']) ||
        !close(actual.y, expected['y']) ||
        !close(actual.availableWidth, available['width']) ||
        !close(actual.availableHeight, available['height']) ||
        actual.inside != expected['inside']) {
      if (mismatches++ < 5) stderr.writeln('$sample became $actual');
    }
  }
  stdout.writeln(
    '${cases.length} popup placements compared, $mismatches differences',
  );
  if (mismatches != 0) exitCode = 1;
}
