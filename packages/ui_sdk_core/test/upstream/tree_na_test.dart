import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream tree.test.ts cases once listed as N/A.
void main() {
  test(
    'development builds warn when checkboxes and a selection are both on',
    () {
      final lines = <String>[];
      runZoned(
        () {
          TreeController([TreeItem('a', 'A')], checkable: true).dispose();
          TreeController(
            [TreeItem('a', 'A')],
            checkable: true,
            mode: TreeMode.none,
          ).dispose();
        },
        zoneSpecification: ZoneSpecification(
          print: (_, _, _, line) => lines.add(line),
        ),
      );
      expect(lines, [contains('checked and selected')]);
    },
  );
}
