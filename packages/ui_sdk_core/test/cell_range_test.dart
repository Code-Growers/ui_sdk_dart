import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('cells copy as they are, or with formulas escaped', () {
    const rows = [
      ['=A1', '-5', '+1.5', '-a', ' @b', 'c=d', '=\t"x"'],
    ];
    expect(textToCells(cellsToText(rows)), rows);
    expect(textToCells(cellsToText(rows, escapeFormulas: true)), [
      ["'=A1", '-5', '+1.5', "'-a", "' @b", 'c=d', "'=\t\"x\""],
    ]);
  });
}
