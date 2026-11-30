import 'dart:convert';
import 'dart:io';

import 'package:ui_sdk_core/ui_sdk_core.dart';

Future<void> main() async {
  final cases = jsonDecode(await stdin.transform(utf8.decoder).join()) as List;
  var gestures = 0;
  for (final sample in cases.cast<Map>()) {
    final panels = <ResizablePanel>[];
    for (final panel in sample['panels'] as List) {
      PanelSize? size(String key) =>
          panel[key] == null ? null : PanelSize((panel[key] as num).toDouble());
      panels.add(
        ResizablePanel(
          '${panels.length}',
          min: size('minSize'),
          max: size('maxSize'),
          initial: size('defaultSize'),
          collapsed: size('collapsedSize'),
          collapsible: panel['collapsible'] == true,
        ),
      );
    }
    final handle = sample['handle'] as int;
    final locks = (sample['locks'] as List).cast<bool>();
    final c = ResizableController(
      panels,
      disabledHandles: [
        for (final (i, locked) in locks.indexed)
          if (locked) i,
      ],
    )..measure(100);
    void check(List<double> actual, List expected, String operation) {
      if (!actual.indexed.every(
        (item) => (item.$2 - expected[item.$1]).abs() < 1e-6,
      )) {
        throw StateError(
          '$operation on handle $handle of ${sample["panels"]}, locks $locks: expected $expected, got $actual',
        );
      }
    }

    check(c.layout, sample['layout'], 'initial layout');
    final bounds = c.bounds(handle);
    check(
      [bounds.min, bounds.max],
      [sample['bounds']['min'], sample['bounds']['max']],
      'bounds',
    );
    c.beginDrag(handle);
    for (final move in sample['moves'] as List) {
      c.drag((move[0] as num).toDouble());
      check(c.layout, move[1], 'drag by ${move[0]}');
      gestures++;
    }
    c.end();
  }
  stdout.writeln(
    'Matched ${cases.length} handle configurations and $gestures drag positions.',
  );
}
